import 'dart:async';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../auth/presentation/auth_providers.dart';
import '../data/marketplace_repository.dart';
import '../domain/marketplace_models.dart';

final marketplaceRepositoryProvider = Provider<MarketplaceRepository>((ref) {
  final apiClient = ref.watch(apiClientProvider);
  return MarketplaceRepository(apiClient);
});

class MarketplaceFilterNotifier extends Notifier<MarketplaceFilterModel> {
  @override
  MarketplaceFilterModel build() => const MarketplaceFilterModel();

  void updateFilter(MarketplaceFilterModel Function(MarketplaceFilterModel) fn) {
    state = fn(state);
  }
}

final marketplaceFilterProvider =
    NotifierProvider<MarketplaceFilterNotifier, MarketplaceFilterModel>(
      MarketplaceFilterNotifier.new,
    );

void _refreshWhileVisible(Ref ref) {
  final timer = Timer.periodic(const Duration(seconds: 45), (_) {
    if (WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed) {
      ref.invalidateSelf();
    }
  });
  ref.onDispose(timer.cancel);
}

final marketplacePostsProvider =
    FutureProvider.autoDispose<List<MarketplaceProductModel>>((ref) async {
      _refreshWhileVisible(ref);
      final repository = ref.watch(marketplaceRepositoryProvider);
      final filter = ref.watch(marketplaceFilterProvider);
      return repository.getMarketplacePosts(
        categoryId: filter.categoryId,
        itemId: filter.itemId,
        page: filter.page,
        size: filter.size,
      );
    });

class MarketplaceSearchState {
  final MarketplaceFilterModel filter;
  final List<MarketplaceProductModel> items;
  final int page;
  final int totalPages;
  final int totalElements;
  final bool hasMore;
  final bool isLoading;
  final bool isLoadingMore;
  final String? errorMessage;

  const MarketplaceSearchState({
    this.filter = const MarketplaceFilterModel(),
    this.items = const [],
    this.page = 0,
    this.totalPages = 0,
    this.totalElements = 0,
    this.hasMore = false,
    this.isLoading = false,
    this.isLoadingMore = false,
    this.errorMessage,
  });

  MarketplaceSearchState copyWith({
    MarketplaceFilterModel? filter,
    List<MarketplaceProductModel>? items,
    int? page,
    int? totalPages,
    int? totalElements,
    bool? hasMore,
    bool? isLoading,
    bool? isLoadingMore,
    String? errorMessage,
    bool clearError = false,
  }) {
    return MarketplaceSearchState(
      filter: filter ?? this.filter,
      items: items ?? this.items,
      page: page ?? this.page,
      totalPages: totalPages ?? this.totalPages,
      totalElements: totalElements ?? this.totalElements,
      hasMore: hasMore ?? this.hasMore,
      isLoading: isLoading ?? this.isLoading,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class MarketplaceSearchNotifier extends Notifier<MarketplaceSearchState> {
  int _requestId = 0;

  @override
  MarketplaceSearchState build() {
    ref.onDispose(() => _requestId++);
    Future.microtask(() => search(resetPage: true));
    return const MarketplaceSearchState(isLoading: true);
  }

  MarketplaceRepository get _repository =>
      ref.read(marketplaceRepositoryProvider);

  Future<void> updateFilter(
    MarketplaceFilterModel Function(MarketplaceFilterModel) fn,
  ) async {
    final nextFilter = fn(state.filter).copyWith(page: 0);
    state = state.copyWith(filter: nextFilter);
    await search(resetPage: true);
  }

  Future<void> resetFilters() async {
    state = state.copyWith(filter: const MarketplaceFilterModel());
    await search(resetPage: true);
  }

  Future<void> search({bool resetPage = true}) async {
    final generation = ++_requestId;
    final targetFilter = resetPage ? state.filter.copyWith(page: 0) : state.filter;
    state = state.copyWith(
      filter: targetFilter,
      isLoading: true,
      isLoadingMore: false,
      clearError: true,
    );
    try {
      final result = await _repository.searchMarketplacePosts(targetFilter);
      if (!ref.mounted || generation != _requestId) return;
      state = state.copyWith(
        items: result.items,
        page: result.page,
        totalPages: result.totalPages,
        totalElements: result.totalElements,
        hasMore: result.hasMore,
        isLoading: false,
        isLoadingMore: false,
        clearError: true,
      );
    } catch (e) {
      if (!ref.mounted || generation != _requestId) return;
      state = state.copyWith(
        isLoading: false,
        isLoadingMore: false,
        errorMessage: 'Không thể tìm kiếm sản phẩm. Vui lòng thử lại.',
      );
    }
  }

  Future<void> loadMore() async {
    if (state.isLoading || state.isLoadingMore || !state.hasMore) return;
    final generation = _requestId;
    final nextPage = state.page + 1;
    state = state.copyWith(isLoadingMore: true, clearError: true);
    try {
      final result = await _repository.searchMarketplacePosts(
        state.filter.copyWith(page: nextPage),
      );
      if (!ref.mounted || generation != _requestId) return;
      final existingIds = state.items.map((e) => e.id).toSet();
      final merged = [
        ...state.items,
        ...result.items.where((item) => !existingIds.contains(item.id)),
      ];
      state = state.copyWith(
        items: merged,
        page: result.page,
        totalPages: result.totalPages,
        totalElements: result.totalElements,
        hasMore: result.hasMore,
        isLoadingMore: false,
      );
    } catch (_) {
      if (!ref.mounted || generation != _requestId) return;
      state = state.copyWith(isLoadingMore: false);
    }
  }
}

final marketplaceSearchNotifierProvider =
    NotifierProvider<MarketplaceSearchNotifier, MarketplaceSearchState>(
      MarketplaceSearchNotifier.new,
    );

final postDetailProvider = FutureProvider.autoDispose
    .family<MarketplaceProductModel, String>((ref, postId) async {
      _refreshWhileVisible(ref);
      final repository = ref.watch(marketplaceRepositoryProvider);
      return repository.getPostDetail(postId);
    });
