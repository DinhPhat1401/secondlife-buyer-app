import 'package:dio/dio.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_endpoints.dart';
import '../../../core/network/error_handler.dart';
import '../domain/order_review_models.dart';

class OrderReviewRepository {
  final ApiClient _client;
  OrderReviewRepository(this._client);

  dynamic _unwrap(dynamic raw) {
    if (raw is Map<String, dynamic> && raw['data'] != null) {
      return raw['data'];
    }
    return raw;
  }

  Future<OrderReviewModel?> getOrderReview(String orderId) async {
    try {
      final response = await _client.get(ApiEndpoints.orderReview(orderId));
      final data = _unwrap(response.data);
      if (data is Map<String, dynamic> && data['id'] != null) {
        return OrderReviewModel.fromJson(data);
      }
      return null;
    } on DioException catch (e) {
      if (e.response?.statusCode == 404) return null;
      return null;
    } catch (_) {
      return null;
    }
  }

  Future<OrderReviewModel> createReview({
    required String orderId,
    required int rating,
    required String comment,
    List<String> tags = const [],
    List<String> photos = const [],
  }) async {
    try {
      final response = await _client.post(
        ApiEndpoints.orderReviews(orderId),
        data: {
          'rating': rating,
          'comment': comment.trim(),
          if (tags.isNotEmpty) 'tags': tags,
          if (photos.isNotEmpty) 'photos': photos,
        },
      );
      final data = _unwrap(response.data);
      return OrderReviewModel.fromJson(data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw AppException.fromDioError(e);
    }
  }

  Future<OrderReviewModel> updateReview({
    required String orderId,
    required int rating,
    required String comment,
    List<String> tags = const [],
    List<String> photos = const [],
  }) async {
    try {
      final response = await _client.put(
        ApiEndpoints.orderReviews(orderId),
        data: {
          'rating': rating,
          'comment': comment.trim(),
          'tags': tags,
          'photos': photos,
        },
      );
      final data = _unwrap(response.data);
      return OrderReviewModel.fromJson(data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw AppException.fromDioError(e);
    }
  }

  Future<void> deleteReview(String orderId) async {
    try {
      await _client.delete(ApiEndpoints.orderReviews(orderId));
    } on DioException catch (e) {
      throw AppException.fromDioError(e);
    }
  }

  Future<OrderReviewPageModel> getSellerReviewsPage(
    String sellerId, {
    int page = 0,
    int size = 20,
  }) async {
    try {
      final response = await _client.get(
        ApiEndpoints.sellerReviews(sellerId),
        queryParameters: {'page': page, 'size': size},
      );
      final data = _unwrap(response.data);
      if (data is Map<String, dynamic>) {
        final rawList = data['items'] ?? data['content'] ?? const <dynamic>[];
        final items = rawList is List
            ? rawList
                  .whereType<Map<String, dynamic>>()
                  .map(OrderReviewModel.fromJson)
                  .toList(growable: false)
            : const <OrderReviewModel>[];
        final currentPage =
            (data['page'] as num?)?.toInt() ??
            (data['number'] as num?)?.toInt() ??
            page;
        final pageSize = (data['size'] as num?)?.toInt() ?? size;
        final totalElements =
            (data['totalElements'] as num?)?.toInt() ?? items.length;
        final totalPages =
            (data['totalPages'] as num?)?.toInt() ??
            (pageSize > 0
                ? (totalElements / pageSize).ceil()
                : (items.isEmpty ? 0 : 1));
        return OrderReviewPageModel(
          items: items,
          page: currentPage,
          size: pageSize,
          totalElements: totalElements,
          totalPages: totalPages,
        );
      }
      if (data is List) {
        final items = data
            .whereType<Map<String, dynamic>>()
            .map(OrderReviewModel.fromJson)
            .toList(growable: false);
        return OrderReviewPageModel(
          items: items,
          page: page,
          size: size,
          totalElements: items.length,
          totalPages: items.length >= size ? page + 2 : page + 1,
        );
      }
      return OrderReviewPageModel(page: page, size: size);
    } catch (_) {
      return OrderReviewPageModel(page: page, size: size);
    }
  }

  Future<List<OrderReviewModel>> getSellerReviews(
    String sellerId, {
    int page = 0,
    int size = 20,
  }) async {
    final result = await getSellerReviewsPage(sellerId, page: page, size: size);
    return result.items;
  }

  Future<SellerReviewSummaryModel?> getSellerSummary(String sellerId) async {
    if (sellerId.trim().isEmpty) return null;
    try {
      final response = await _client.get(
        ApiEndpoints.sellerReviewsSummary(sellerId),
      );
      final data = _unwrap(response.data);
      if (data is Map<String, dynamic>) {
        return SellerReviewSummaryModel.fromJson(data);
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  Future<List<OrderReviewModel>> getPostReviews(
    String postId, {
    int page = 0,
    int size = 20,
  }) async {
    try {
      final response = await _client.get(
        ApiEndpoints.postReviews(postId),
        queryParameters: {'page': page, 'size': size},
      );
      final data = _unwrap(response.data);
      final rawList = data is Map<String, dynamic>
          ? (data['items'] ?? data['content'] ?? const <dynamic>[])
          : (data is List ? data : const <dynamic>[]);
      if (rawList is! List) return const [];
      return rawList
          .whereType<Map<String, dynamic>>()
          .map(OrderReviewModel.fromJson)
          .toList(growable: false);
    } catch (_) {
      return const [];
    }
  }

  Future<String> uploadReviewPhoto(String path) async {
    try {
      final fileName = path.split(RegExp(r'[/\\]')).last;
      final ext = fileName.split('.').last.toLowerCase();
      final subtype = ext == 'jpg' ? 'jpeg' : ext;
      final file = await MultipartFile.fromFile(
        path,
        filename: fileName,
        contentType: DioMediaType('image', subtype == 'png' || subtype == 'webp' ? subtype : 'jpeg'),
      );
      final response = await _client.post(
        ApiEndpoints.mediaUpload,
        data: FormData.fromMap({'file': file, 'folder': 'secondlife/reviews'}),
      );
      final data = _unwrap(response.data);
      if (data is String && data.isNotEmpty) return data;
      if (data is Map<String, dynamic>) {
        final url = data['url'] ?? data['secure_url'] ?? data['fileUrl'];
        if (url != null && url.toString().isNotEmpty) return url.toString();
      }
      throw AppException(message: 'Máy chủ không trả về URL ảnh.');
    } on DioException catch (e) {
      throw AppException.fromDioError(e);
    }
  }
}
