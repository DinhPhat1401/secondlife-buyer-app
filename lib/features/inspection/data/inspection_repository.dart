import 'package:dio/dio.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_endpoints.dart';
import '../../../core/network/error_handler.dart';
import '../../checkout/domain/checkout_models.dart';
import '../domain/inspection_models.dart';

class InspectionRepository {
  final ApiClient _client;

  InspectionRepository(this._client);

  List<Map<String, dynamic>> _extractList(dynamic raw) {
    if (raw == null) return [];
    if (raw is List) {
      return raw.whereType<Map<String, dynamic>>().toList();
    }
    if (raw is Map<String, dynamic>) {
      final inner =
          raw['data'] ?? raw['items'] ?? raw['content'] ?? raw['centers'];
      if (inner is List) {
        return inner.whereType<Map<String, dynamic>>().toList();
      }
    }
    return [];
  }

  /// GET /api/v1/inspection/centers
  Future<List<InspectionCenterModel>> getInspectionCenters({
    required String postId,
  }) async {
    try {
      final response = await _client.get<dynamic>(
        ApiEndpoints.inspectionCenters,
        queryParameters: {'postId': postId},
      );
      final list = _extractList(response.data);
      return list
          .map(InspectionCenterModel.fromJson)
          .where((center) => center.shippingAddressConfigured)
          .toList();
    } on DioException catch (e) {
      throw AppException.fromDioError(e);
    } catch (e) {
      throw AppException(
        message: 'Không thể tải danh sách trung tâm kiểm định: $e',
      );
    }
  }

  /// GET /api/v1/inspection/posts/{postId}/proposal-context
  Future<InspectionProposalContextModel> getProposalContext(
    String postId,
  ) async {
    try {
      final response = await _client.get<dynamic>(
        ApiEndpoints.inspectionProposalContext(postId),
      );
      final raw = response.data;
      final map = (raw is Map<String, dynamic> && raw['data'] is Map)
          ? Map<String, dynamic>.from(raw['data'] as Map)
          : (raw is Map
              ? Map<String, dynamic>.from(raw)
              : <String, dynamic>{});
      return InspectionProposalContextModel.fromJson(map);
    } on DioException catch (e) {
      throw AppException.fromDioError(e);
    } catch (e) {
      throw AppException(
        message: 'Không thể kiểm tra ngữ cảnh kiểm định: $e',
      );
    }
  }

  /// POST /api/v1/inspection/quote
  Future<InspectionQuoteModel> getQuote({
    required String postId,
    required DeliveryAddressModel address,
    InspectionOrderType? orderType,
    String? inspectionCenterId,
    String? negotiationId,
  }) async {
    if (!address.isValid) {
      throw AppException(
        message:
            'Hãy chọn địa chỉ nhận hàng chính xác trước khi báo giá kiểm định.',
      );
    }
    try {
      final payload = <String, dynamic>{
        'postId': postId,
        'buyerLatitude': address.latitude,
        'buyerLongitude': address.longitude,
        'buyerAddress': {
          'name': address.name,
          'phone': address.phone,
          'address': address.address,
          'latitude': address.latitude,
          'longitude': address.longitude,
        },
      };

      if (orderType != null) {
        payload['orderType'] = orderType.code;
      }
      if (inspectionCenterId != null && inspectionCenterId.isNotEmpty) {
        payload['inspectionCenterId'] = inspectionCenterId;
      }
      if (negotiationId != null && negotiationId.isNotEmpty) {
        payload['negotiationId'] = negotiationId;
      }

      final response = await _client.post(
        ApiEndpoints.inspectionQuote,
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
  Future<InspectionOrderModel> requestInspection(
    InspectionBuyRequestModel request,
  ) async {
    try {
      final response = await _client.post(
        ApiEndpoints.inspectionRequests,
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

  /// POST /api/v1/inspection/requests/{orderId}/buyer-respond
  Future<InspectionOrderModel> buyerRespondRequest(
    String orderId, {
    required String action, // ACCEPT, REJECT, COUNTER
    String? counterFeePayer,
    int? counterBuyerFeePercent,
    bool? buyerConsentZin,
    String? note,
  }) async {
    try {
      final payload = <String, dynamic>{'action': action};
      if (counterFeePayer != null && counterFeePayer.isNotEmpty) {
        payload['counterFeePayer'] = counterFeePayer;
      }
      if (counterBuyerFeePercent != null) {
        payload['counterBuyerFeePercent'] = counterBuyerFeePercent;
      }
      if (buyerConsentZin != null) {
        payload['buyerConsentZin'] = buyerConsentZin;
        payload['buyerConsentZinLoss'] = buyerConsentZin;
      }
      if (note != null && note.isNotEmpty) {
        payload['note'] = note;
      }

      final response = await _client.post(
        ApiEndpoints.inspectionBuyerRespond(orderId),
        data: payload,
      );

      final raw = response.data;
      final data = (raw is Map && raw.containsKey('data')) ? raw['data'] : raw;
      return InspectionOrderModel.fromJson(data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw AppException.fromDioError(e);
    } catch (e) {
      throw AppException(message: 'Không thể phản hồi yêu cầu kiểm định: $e');
    }
  }

  /// GET /api/v1/inspection/my-buyer-orders
  Future<List<InspectionOrderModel>> getMyBuyerInspectionOrders({
    int page = 0,
    int size = 20,
  }) async {
    try {
      final response = await _client.get(
        '${ApiEndpoints.inspectionMyBuyerOrders}?page=$page&size=$size',
      );
      final raw = response.data;
      final data = (raw is Map && raw.containsKey('data')) ? raw['data'] : raw;

      List list = [];
      if (data is Map &&
          data.containsKey('content') &&
          data['content'] is List) {
        list = data['content'] as List;
      } else if (data is Map &&
          data.containsKey('items') &&
          data['items'] is List) {
        list = data['items'] as List;
      } else if (data is List) {
        list = data;
      }

      return list
          .map((e) => InspectionOrderModel.fromJson(e as Map<String, dynamic>))
          .toList();
    } on DioException catch (e) {
      throw AppException.fromDioError(e);
    } catch (e) {
      throw AppException(message: 'Không thể tải danh sách đơn kiểm định: $e');
    }
  }

  /// GET /api/v1/inspection/orders/{orderId}
  Future<InspectionOrderModel> getInspectionOrderDetail(String orderId) async {
    try {
      final response = await _client.get(ApiEndpoints.inspectionOrder(orderId));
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
      final response = await _client.post(
        ApiEndpoints.inspectionPayFee(orderId),
      );
      final raw = response.data;
      final data = (raw is Map && raw.containsKey('data')) ? raw['data'] : raw;
      return InspectionOrderModel.fromJson(data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw AppException.fromDioError(e);
    } catch (e) {
      throw AppException(message: 'Không thể nộp phí ký quỹ kiểm định: $e');
    }
  }

  Future<void> updatePurchaseDeliveryAddress(
    String orderId,
    DeliveryAddressModel address,
  ) async {
    try {
      await _client.dio.put(
        '/api/v1/inspection/orders/$orderId/delivery-address',
        data: address.toJson(),
      );
    } on DioException catch (e) {
      throw AppException.fromDioError(e);
    }
  }

  /// POST /api/v1/inspection/orders/{orderId}/confirm-purchase
  Future<InspectionOrderModel> confirmFinalPurchase(
    String orderId, {
    String? requestId,
    String? shippingQuoteId,
    String paymentMethod = 'WALLET',
    DeliveryAddressModel? deliveryAddress,
  }) async {
    try {
      final payload = <String, dynamic>{'paymentMethod': paymentMethod};
      if (requestId != null && requestId.isNotEmpty) {
        payload['requestId'] = requestId;
      }
      if (shippingQuoteId != null && shippingQuoteId.isNotEmpty) {
        payload['shippingQuoteId'] = shippingQuoteId;
      }
      if (deliveryAddress != null) {
        payload['deliveryAddress'] = deliveryAddress.toJson();
      }

      final response = await _client.post(
        ApiEndpoints.inspectionConfirmPurchase(orderId),
        data: payload,
      );
      final raw = response.data;
      final data = (raw is Map && raw.containsKey('data')) ? raw['data'] : raw;
      return InspectionOrderModel.fromJson(data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw AppException.fromDioError(e);
    } catch (e) {
      throw AppException(message: 'Không thể hoàn tất thanh toán mua hàng: $e');
    }
  }

  /// POST /api/v1/inspection/orders/{orderId}/reject-purchase
  Future<InspectionOrderModel> rejectPurchase(
    String orderId, {
    String? reason,
  }) async {
    try {
      final payload = {
        'reason': reason ?? 'Người mua từ chối mua tiếp sau kiểm định',
      };
      final response = await _client.post(
        ApiEndpoints.inspectionRejectPurchase(orderId),
        data: payload,
      );
      final raw = response.data;
      final data = (raw is Map && raw.containsKey('data')) ? raw['data'] : raw;
      return InspectionOrderModel.fromJson(data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw AppException.fromDioError(e);
    } catch (e) {
      throw AppException(message: 'Không thể gửi quyết định từ chối mua: $e');
    }
  }

  /// GET /api/v1/inspection/orders/{orderId}/return-fee
  Future<InspectionReturnFeeModel?> getInspectionReturnFee(
    String orderId,
  ) async {
    try {
      final response = await _client.get<dynamic>(
        ApiEndpoints.inspectionReturnFee(orderId),
      );
      return InspectionReturnFeeModel.tryFromJson(response.data);
    } catch (_) {
      return null;
    }
  }

  /// POST /api/v1/inspection/orders/{orderId}/return-fee/pay
  Future<InspectionReturnFeeModel> payInspectionReturnFee(
    String orderId, {
    required double maxAmount,
  }) async {
    try {
      final response = await _client.post<dynamic>(
        ApiEndpoints.inspectionPayReturnFee(orderId),
        data: {'maxAmount': maxAmount},
      );
      final parsed = InspectionReturnFeeModel.tryFromJson(response.data);
      if (parsed == null) {
        throw AppException(
          message: 'Dữ liệu đối soát cước hoàn không hợp lệ.',
        );
      }
      return parsed;
    } on DioException catch (e) {
      throw AppException.fromDioError(e);
    } on AppException {
      rethrow;
    } catch (e) {
      throw AppException(
        message:
            'Không thể nộp cước hoàn từ ví lúc này. Vui lòng kiểm tra lại số dư ví.',
      );
    }
  }
}
