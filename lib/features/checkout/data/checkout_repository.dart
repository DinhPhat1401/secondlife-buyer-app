import 'package:dio/dio.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_endpoints.dart';
import '../../../core/network/error_handler.dart';
import '../domain/checkout_models.dart';

class CheckoutRepository {
  final ApiClient _client;

  CheckoutRepository(this._client);

  Future<String> reverseGeocode(double lat, double lng) async {
    try {
      final response = await _client.dio.post(
        ApiEndpoints.reverseGeocode,
        data: {'latitude': lat, 'longitude': lng},
        options: Options(receiveTimeout: const Duration(seconds: 12)),
      );
      final raw = response.data;
      final data = (raw is Map && raw.containsKey('data')) ? raw['data'] : raw;
      final address = data is Map ? data['address']?.toString().trim() : null;
      if (address != null && address.isNotEmpty) {
        return address;
      }
      throw AppException(message: 'Không thể xác định địa chỉ cho vị trí này.');
    } on DioException catch (e) {
      throw AppException.fromDio(e);
    }
  }

  Future<GeocodedAddressModel> geocodeAddress(String query) async {
    final normalized = query.trim();
    if (normalized.length < 4 || normalized.length > 500) {
      throw AppException(
        message: 'Nhập địa chỉ từ 4 đến 500 ký tự để tìm vị trí.',
      );
    }
    try {
      final response = await _client.dio.get(
        ApiEndpoints.geocodeAddress,
        queryParameters: {'address': normalized},
        options: Options(receiveTimeout: const Duration(seconds: 12)),
      );
      final raw = response.data;
      final data = raw is Map ? (raw['data'] ?? raw) : null;
      if (data is! Map ||
          data['latitude'] is! num ||
          data['longitude'] is! num) {
        final message = raw is Map ? raw['message']?.toString() : null;
        throw AppException(
          message: message?.isNotEmpty == true
              ? message!
              : 'Không tìm thấy tọa độ cho địa chỉ này. Hãy nhập chi tiết hơn.',
        );
      }
      final address = data['address']?.toString().trim() ?? '';
      if (address.isEmpty) {
        throw AppException(message: 'Máy chủ không trả về địa chỉ hợp lệ.');
      }
      return GeocodedAddressModel(
        address: address,
        latitude: (data['latitude'] as num).toDouble(),
        longitude: (data['longitude'] as num).toDouble(),
      );
    } on DioException catch (e) {
      throw AppException.fromDio(e);
    }
  }

  Future<List<({String id, DeliveryAddressModel address, bool isDefault})>>
  getDeliveryAddresses() async {
    final response = await _client.dio.get(ApiEndpoints.buyerDeliveryAddresses);
    final raw = response.data;
    final data = raw is Map ? raw['data'] : raw;
    if (data is! List) {
      throw AppException(message: 'Không thể đọc danh bạ địa chỉ.');
    }
    return data.whereType<Map>().map((row) {
      return (
        id: row['id']?.toString() ?? '',
        address: _fromAddressBook(row),
        isDefault: row['isDefault'] == true,
      );
    }).where((entry) => entry.id.isNotEmpty && entry.address.isValid).toList();
  }

  DeliveryAddressModel _fromAddressBook(Map row) =>
      DeliveryAddressModel.fromJson({
        ...Map<String, dynamic>.from(row),
        'address': row['streetAddress'],
      });

  Future<DeliveryAddressModel?> getSavedDeliveryAddress() async {
    try {
      final addresses = await getDeliveryAddresses();
      final preferred = addresses.where((row) => row.isDefault).firstOrNull;
      return preferred?.address ?? addresses.firstOrNull?.address;
    } on DioException catch (e) {
      if (e.response?.statusCode != 404) throw AppException.fromDio(e);
    }
    try {
      final response = await _client.dio.get(
        ApiEndpoints.shippingDeliveryAddress,
      );
      final raw = response.data;
      final data = raw is Map ? (raw['data'] ?? raw) : null;
      if (data is! Map || data.isEmpty) return null;
      final address = DeliveryAddressModel.fromJson(
        Map<String, dynamic>.from(data),
      );
      return address.isValid ? address : null;
    } on DioException catch (e) {
      throw AppException.fromDio(e);
    }
  }

  Future<DeliveryAddressModel> saveDeliveryAddress(
    DeliveryAddressModel address,
  ) async {
    try {
      final addresses = await getDeliveryAddresses();
      final existing = addresses.where((entry) {
        final saved = entry.address;
        return saved.name == address.name && saved.phone == address.phone &&
            saved.address == address.address && saved.latitude == address.latitude &&
            saved.longitude == address.longitude;
      }).firstOrNull;
      if (existing?.isDefault == true) return existing!.address;

      final base = ApiEndpoints.buyerDeliveryAddresses;
      final response = existing == null
          ? await _client.dio.post(base, data: {
              'name': address.name,
              'phone': address.phone,
              'streetAddress': address.address,
              'latitude': address.latitude,
              'longitude': address.longitude,
              'isDefault': true,
            })
          : await _client.dio.put('$base/${Uri.encodeComponent(existing.id)}/default');
      final raw = response.data;
      final data = raw is Map ? (raw['data'] ?? raw) : null;
      if (data is! Map) {
        throw AppException(message: 'Máy chủ không trả về địa chỉ đã lưu.');
      }
      return _fromAddressBook(data);
    } on DioException catch (e) {
      if (e.response?.statusCode != 404) throw AppException.fromDio(e);
    }
    try {
      final response = await _client.dio.put(
        ApiEndpoints.shippingDeliveryAddress,
        data: address.toJson(),
      );
      final raw = response.data;
      final data = raw is Map ? (raw['data'] ?? raw) : null;
      if (data is! Map) {
        throw AppException(message: 'Máy chủ không trả về địa chỉ đã lưu.');
      }
      return DeliveryAddressModel.fromJson(Map<String, dynamic>.from(data));
    } on DioException catch (e) {
      throw AppException.fromDio(e);
    }
  }

  Future<ShippingQuoteModel> getShippingQuote({
    required String postId,
    required DeliveryAddressModel address,
    String? negotiationId,
    String? serviceType,
  }) async {
    if (!address.isValid) {
      throw AppException(
        message: 'Hãy chọn địa chỉ nhận hàng chính xác trước khi tính phí.',
      );
    }
    try {
      final payload = <String, dynamic>{
        'postId': postId,
        'deliveryAddress': address.toJson(),
      };
      if (negotiationId != null && negotiationId.isNotEmpty) {
        payload['negotiationId'] = negotiationId;
      }
      if (serviceType != null && serviceType.isNotEmpty) {
        payload['serviceType'] = serviceType;
      }

      final response = await _client.post(
        ApiEndpoints.shippingQuotes,
        data: payload,
      );

      final raw = response.data;
      final data = (raw is Map && raw.containsKey('data')) ? raw['data'] : raw;
      return ShippingQuoteModel.fromJson(data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw AppException.fromDioError(e);
    } catch (e) {
      throw AppException(
        message: 'Không thể tính phí vận chuyển từ hệ thống: $e',
      );
    }
  }

  Future<Map<String, dynamic>> createOrder(
    CreateOrderRequestModel request,
  ) async {
    final response = await _client.post(
      '/api/v1/orders',
      data: request.toJson(),
    );
    final raw = response.data;
    final data = (raw is Map && raw.containsKey('data')) ? raw['data'] : raw;
    if (data is! Map) {
      throw AppException(message: 'Máy chủ không trả về thông tin đơn hàng.');
    }
    final result = Map<String, dynamic>.from(data);
    final orderId = (result['id'] ?? result['orderId'])?.toString().trim();
    if (orderId == null || orderId.isEmpty) {
      throw AppException(message: 'Máy chủ không trả về mã đơn hàng.');
    }
    return result;
  }

  Future<OrderBankPaymentResponse> getOrderBankPayment(String orderId) async {
    final response = await _client.get(ApiEndpoints.orderPayment(orderId));
    final raw = response.data;
    final data = (raw is Map && raw.containsKey('data')) ? raw['data'] : raw;
    return OrderBankPaymentResponse.fromJson(data as Map<String, dynamic>);
  }
}
