import 'package:dio/dio.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_endpoints.dart';
import '../../../core/network/error_handler.dart';
import '../domain/marketplace_models.dart';

class MarketplaceRepository {
  final ApiClient _apiClient;

  MarketplaceRepository(this._apiClient);

  MarketplacePageResult _parsePagedListings(
    dynamic data, {
    required int requestedPage,
    required int requestedSize,
  }) {
    List<dynamic> rawItems = const [];
    int page = requestedPage;
    int totalPages = 1;
    int totalElements = 0;
    bool? isLast;

    if (data is Map<String, dynamic>) {
      final payload = data['data'] ?? data;
      if (payload is Map<String, dynamic>) {
        if (payload['content'] is List) {
          rawItems = payload['content'] as List;
        } else if (payload['items'] is List) {
          rawItems = payload['items'] as List;
        }
        page = (payload['number'] is num)
            ? (payload['number'] as num).toInt()
            : ((payload['page'] is num)
                  ? (payload['page'] as num).toInt()
                  : requestedPage);
        totalPages = (payload['totalPages'] is num)
            ? (payload['totalPages'] as num).toInt()
            : 1;
        totalElements = (payload['totalElements'] is num)
            ? (payload['totalElements'] as num).toInt()
            : rawItems.length;
        if (payload['last'] is bool) {
          isLast = payload['last'] as bool;
        }
      } else if (payload is List) {
        rawItems = payload;
        totalElements = rawItems.length;
      }
    } else if (data is List) {
      rawItems = data;
      totalElements = rawItems.length;
    }

    final posts = rawItems
        .whereType<Map<String, dynamic>>()
        .map(MarketplaceProductModel.fromJson)
        .toList();

    final hasMore = isLast != null
        ? !isLast
        : (totalPages > 0
              ? (page + 1) < totalPages
              : posts.length >= requestedSize);

    return MarketplacePageResult(
      items: posts,
      page: page,
      totalPages: totalPages,
      totalElements: totalElements,
      hasMore: hasMore,
    );
  }

  Future<MarketplacePageResult> getMarketplacePostsPage({
    String? categoryId,
    String? itemId,
    int page = 0,
    int size = 20,
  }) async {
    try {
      final queryParams = <String, dynamic>{
        'page': page,
        'size': size,
      };
      if (categoryId != null && categoryId.isNotEmpty) {
        queryParams['categoryId'] = categoryId;
      }
      if (itemId != null && itemId.isNotEmpty) {
        queryParams['itemId'] = itemId;
      }

      final response = await _apiClient.get(
        ApiEndpoints.posts,
        queryParameters: queryParams,
      );

      return _parsePagedListings(
        response.data,
        requestedPage: page,
        requestedSize: size,
      );
    } on DioException catch (e) {
      throw AppException.fromDioError(e);
    } catch (e) {
      throw AppException(message: 'Không thể tải danh sách tin đăng: $e');
    }
  }

  Future<List<MarketplaceProductModel>> getMarketplacePosts({
    String? categoryId,
    String? itemId,
    int page = 0,
    int size = 20,
  }) async {
    final result = await getMarketplacePostsPage(
      categoryId: categoryId,
      itemId: itemId,
      page: page,
      size: size,
    );
    return result.items;
  }

  Future<MarketplacePageResult> searchMarketplacePosts(
    MarketplaceFilterModel filter,
  ) async {
    try {
      final response = await _apiClient.get(
        ApiEndpoints.postsSearch,
        queryParameters: filter.toSearchQueryParams(),
      );

      return _parsePagedListings(
        response.data,
        requestedPage: filter.page,
        requestedSize: filter.size,
      );
    } on DioException catch (e) {
      throw AppException.fromDioError(e);
    } catch (e) {
      throw AppException(message: 'Không thể tìm kiếm sản phẩm: $e');
    }
  }

  Future<MarketplaceProductModel> getPostDetail(String postId) async {
    try {
      final response = await _apiClient.get(ApiEndpoints.postDetail(postId));
      final data = response.data;
      Map<String, dynamic> itemMap = {};
      if (data is Map<String, dynamic>) {
        itemMap = (data['data'] is Map<String, dynamic>)
            ? (data['data'] as Map<String, dynamic>)
            : data;
      }
      return MarketplaceProductModel.fromJson(itemMap);
    } on DioException catch (e) {
      throw AppException.fromDioError(e);
    } catch (e) {
      throw AppException(message: 'Không thể tải chi tiết tin đăng: $e');
    }
  }
}
