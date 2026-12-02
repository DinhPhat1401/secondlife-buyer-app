import 'package:dio/dio.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_endpoints.dart';
import '../../../core/network/error_handler.dart';
import '../domain/order_models.dart';

class BuyerOrdersPageResult {
  final List<BuyerOrderModel> items;
  final int page;
  final bool hasMore;

  const BuyerOrdersPageResult({
    required this.items,
    required this.page,
    required this.hasMore,
  });
}

class BuyerOrderRepository {
  final ApiClient _client;

  BuyerOrderRepository(this._client);

  Future<BuyerOrdersPageResult> getBuyerOrdersPage({
    String query = '',
    int page = 0,
    int size = 20,
  }) async {
    try {
      // Prefer unified Order Feed API (supports search query q & orderReturn)
      final feedRes = await _client.get(
        ApiEndpoints.ordersFeed,
        queryParameters: {
          'perspective': 'buyer',
          'filter': 'all',
          'q': query.trim(),
          'page': page,
          'size': size,
        },
      );
      final raw = feedRes.data;
      final data = (raw is Map && raw.containsKey('data')) ? raw['data'] : raw;
      if (data is Map && data['items'] is List) {
        final items = (data['items'] as List)
            .whereType<Map<String, dynamic>>()
            .where((e) => e['order'] is Map<String, dynamic>)
            .map(BuyerOrderModel.fromFeedItem)
            .toList();
        final currentPage = (data['page'] is num)
            ? (data['page'] as num).toInt()
            : ((data['number'] is num) ? (data['number'] as num).toInt() : page);
        final totalPages = (data['totalPages'] is num)
            ? (data['totalPages'] as num).toInt()
            : null;
        final isLast = data['last'] is bool ? data['last'] as bool : null;
        final hasMore = isLast != null
            ? !isLast
            : (totalPages != null
                  ? (currentPage + 1) < totalPages
                  : items.length >= size);
        return BuyerOrdersPageResult(
          items: items,
          page: currentPage,
          hasMore: hasMore,
        );
      }
    } catch (_) {
      // Fallback to legacy /api/v1/orders/buyer endpoint below
    }

    try {
      final response = await _client.get(
        '/api/v1/orders/buyer?page=$page&size=$size',
      );
      final raw = response.data;
      final data = (raw is Map && raw.containsKey('data')) ? raw['data'] : raw;

      List list = [];
      bool? isLast;
      int? totalPages;
      int currentPage = page;
      if (data is Map) {
        if (data['content'] is List) {
          list = data['content'] as List;
        } else if (data['items'] is List) {
          list = data['items'] as List;
        }
        if (data['last'] is bool) isLast = data['last'] as bool;
        if (data['totalPages'] is num) {
          totalPages = (data['totalPages'] as num).toInt();
        }
        if (data['number'] is num) {
          currentPage = (data['number'] as num).toInt();
        }
      } else if (data is List) {
        list = data;
      }

      final items = list
          .map((item) => BuyerOrderModel.fromJson(item as Map<String, dynamic>))
          .toList();
      final hasMore = isLast != null
          ? !isLast
          : (totalPages != null
                ? (currentPage + 1) < totalPages
                : items.length >= size);
      return BuyerOrdersPageResult(
        items: items,
        page: currentPage,
        hasMore: hasMore,
      );
    } on DioException catch (e) {
      throw AppException.fromDioError(e);
    } catch (e) {
      throw AppException(message: 'Không thể tải danh sách đơn hàng: $e');
    }
  }

  Future<List<BuyerOrderModel>> getBuyerOrders({
    String query = '',
    int page = 0,
    int size = 20,
  }) async {
    final res = await getBuyerOrdersPage(query: query, page: page, size: size);
    return res.items;
  }

  Future<BuyerOrderModel> confirmDelivery(String orderId) async {
    final response = await _client.put('/api/v1/orders/$orderId/delivered');
    final raw = response.data;
    final data = (raw is Map && raw.containsKey('data')) ? raw['data'] : raw;
    return BuyerOrderModel.fromJson(data as Map<String, dynamic>);
  }

  Future<BuyerOrderModel> cancelOrder(
    String orderId, {
    String? reason,
    String reasonCode = 'BUYER_REQUESTED',
  }) async {
    final cleanReason = reason?.trim();
    final response = await _client.put(
      '/api/v1/orders/$orderId/cancel',
      data: (cleanReason != null && cleanReason.isNotEmpty)
          ? {'reasonCode': reasonCode, 'reason': cleanReason}
          : null,
    );
    final raw = response.data;
    final data = (raw is Map && raw.containsKey('data')) ? raw['data'] : raw;
    return BuyerOrderModel.fromJson(data as Map<String, dynamic>);
  }

  Future<bool> confirmFinalPurchase(String orderId) async {
    try {
      await _client.post('/api/v1/inspection/orders/$orderId/confirm-purchase');
      return true;
    } catch (_) {
      return false;
    }
  }
}
