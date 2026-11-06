import 'package:dio/dio.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/error_handler.dart';
import '../../checkout/domain/checkout_models.dart';
import '../domain/inspection_models.dart';

class InspectionRepository {
  final ApiClient _client;

  InspectionRepository(this._client);

  /// POST /api/v1/inspection/quote
  Future<InspectionQuoteModel> getQuote({
    required String postId,
    required DeliveryAddressModel address,
  }) async {
    try {
      final payload = {
        'postId': postId,
        'buyerLatitude': address.latitude,
        'buyerLongitude': address.longitude,
        'buyerAddress': {
          'name': address.name,
          'recipientName': address.name,
          'phone': address.phone,
          'phoneNumber': address.phone,
          'address': address.address,
          'detailAddress': address.address,
          'province': 'TP. Hồ Chí Minh',
          'district': 'Thủ Đức',
          'ward': 'Linh Trung',
          'latitude': address.latitude,
          'longitude': address.longitude,
        },
      };

      final response = await _client.post(
        '/api/v1/inspection/quote',
        data: payload,
      );

      final raw = response.data;
      final data = (raw is Map && raw.containsKey('data')) ? raw['data'] : raw;
      return InspectionQuoteModel.fromJson(data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw AppException.fromDioError(e);
    } catch (e) {
      throw AppException(message: 'Không thể tính báo giá kiểm định: $e');
    }
  }

  /// POST /api/v1/inspection/requests
  Future<InspectionOrderModel> requestInspection(InspectionBuyRequestModel request) async {
    try {
      final response = await _client.post(
        '/api/v1/inspection/requests',
        data: request.toJson(),
      );

      final raw = response.data;
      final data = (raw is Map && raw.containsKey('data')) ? raw['data'] : raw;
      return InspectionOrderModel.fromJson(data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw AppException.fromDioError(e);
    } catch (e) {
      throw AppException(message: 'Không thể gửi yêu cầu kiểm định: $e');
    }
  }

  /// GET /api/v1/inspection/my-buyer-orders
  Future<List<InspectionOrderModel>> getMyBuyerInspectionOrders({int page = 0, int size = 20}) async {
    try {
      final response = await _client.get('/api/v1/inspection/my-buyer-orders?page=$page&size=$size');
      final raw = response.data;
      final data = (raw is Map && raw.containsKey('data')) ? raw['data'] : raw;

      List list = [];
      if (data is Map && data.containsKey('content') && data['content'] is List) {
        list = data['content'] as List;
      } else if (data is Map && data.containsKey('items') && data['items'] is List) {
        list = data['items'] as List;
      } else if (data is List) {
        list = data;
      }

      return list.map((e) => InspectionOrderModel.fromJson(e as Map<String, dynamic>)).toList();
    } on DioException catch (e) {
      throw AppException.fromDioError(e);
    } catch (e) {
      throw AppException(message: 'Không thể tải danh sách đơn kiểm định: $e');
    }
  }

  /// GET /api/v1/inspection/orders/{orderId}
  Future<InspectionOrderModel> getInspectionOrderDetail(String orderId) async {
    try {
      final response = await _client.get('/api/v1/inspection/orders/$orderId');
      final raw = response.data;
      final data = (raw is Map && raw.containsKey('data')) ? raw['data'] : raw;
      return InspectionOrderModel.fromJson(data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw AppException.fromDioError(e);
    } catch (e) {
      throw AppException(message: 'Không thể tải chi tiết đơn kiểm định: $e');
    }
  }

  /// POST /api/v1/inspection/orders/{orderId}/pay-fee
  Future<InspectionOrderModel> payInspectionFee(String orderId) async {
    try {
      final response = await _client.post('/api/v1/inspection/orders/$orderId/pay-fee');
      final raw = response.data;
      final data = (raw is Map && raw.containsKey('data')) ? raw['data'] : raw;
      return InspectionOrderModel.fromJson(data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw AppException.fromDioError(e);
    } catch (e) {
      throw AppException(message: 'Không thể nộp phí ký quỹ kiểm định: $e');
    }
  }

  /// POST /api/v1/inspection/orders/{orderId}/confirm-purchase
  Future<InspectionOrderModel> confirmFinalPurchase(String orderId) async {
    try {
      final response = await _client.post('/api/v1/inspection/orders/$orderId/confirm-purchase');
      final raw = response.data;
      final data = (raw is Map && raw.containsKey('data')) ? raw['data'] : raw;
      return InspectionOrderModel.fromJson(data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw AppException.fromDioError(e);
    } catch (e) {
      throw AppException(message: 'Không thể hoàn tất thanh toán mua hàng: $e');
    }
  }
}
