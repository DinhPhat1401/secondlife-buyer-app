import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import '../../auth/presentation/auth_providers.dart';
import '../../shipments/data/shipment_repository.dart';
import '../../shipments/domain/shipment_models.dart';
import '../data/buyer_order_repository.dart';
import '../domain/order_models.dart';

final buyerOrderRepositoryProvider = Provider<BuyerOrderRepository>((ref) {
  final client = ref.watch(apiClientProvider);
  return BuyerOrderRepository(client);
});

class BuyerOrdersState {
  final bool isLoading;
  final bool isLoadingMore;
  final int page;
  final bool hasMore;
  final String? errorMessage;
  final List<BuyerOrderModel> orders;
  final OrderStatus? filterStatus;
  final String searchQuery;

  const BuyerOrdersState({
    this.isLoading = false,
    this.isLoadingMore = false,
    this.page = 0,
    this.hasMore = false,
    this.errorMessage,
    this.orders = const [],
    this.filterStatus,
    this.searchQuery = '',
  });

  BuyerOrdersState copyWith({
    bool? isLoading,
    bool? isLoadingMore,
    int? page,
    bool? hasMore,
    String? errorMessage,
    List<BuyerOrderModel>? orders,
    OrderStatus? filterStatus,
    String? searchQuery,
    bool clearFilter = false,
  }) {
    return BuyerOrdersState(
      isLoading: isLoading ?? this.isLoading,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      page: page ?? this.page,
      hasMore: hasMore ?? this.hasMore,
      errorMessage: errorMessage,
      orders: orders ?? this.orders,
      filterStatus: clearFilter ? null : (filterStatus ?? this.filterStatus),
      searchQuery: searchQuery ?? this.searchQuery,
    );
  }

  List<BuyerOrderModel> get filteredOrders {
    Iterable<BuyerOrderModel> result = orders;
    if (filterStatus != null) {
      if (filterStatus == OrderStatus.cancelled) {
        result = result.where(
          (o) =>
              o.status == OrderStatus.cancelled ||
              o.status == OrderStatus.expired,
        );
      } else {
        result = result.where((o) => o.status == filterStatus);
      }
    }
    final q = searchQuery.trim().toLowerCase();
    if (q.isNotEmpty) {
      result = result.where(
        (o) =>
            o.postTitle.toLowerCase().contains(q) ||
            o.id.toLowerCase().contains(q) ||
            o.sellerName.toLowerCase().contains(q),
      );
    }
    return result.toList();
  }
}

final buyerOrdersNotifierProvider =
    NotifierProvider<BuyerOrdersNotifier, BuyerOrdersState>(
      BuyerOrdersNotifier.new,
    );

class BuyerOrdersNotifier extends Notifier<BuyerOrdersState> {
  @override
  BuyerOrdersState build() {
    ref.onDispose(() => _readGeneration++);
    final userId = ref.watch(authNotifierProvider.select((s) => s.user?.id));
    if (userId != null && userId.isNotEmpty) {
      Future.microtask(() => fetchOrders());
      return const BuyerOrdersState(isLoading: true);
    }
    return const BuyerOrdersState();
  }

  BuyerOrderRepository get _repo => ref.read(buyerOrderRepositoryProvider);

  int _readGeneration = 0;

  Future<void> fetchOrders({String? query}) async {
    final generation = ++_readGeneration;
    final activeQuery = query ?? state.searchQuery;
    state = state.copyWith(
      isLoading: true,
      isLoadingMore: false,
      errorMessage: null,
      searchQuery: activeQuery,
    );
    try {
      final res = await _repo.getBuyerOrdersPage(query: activeQuery, page: 0);
      if (!ref.mounted || generation != _readGeneration) return;
      state = state.copyWith(
        isLoading: false,
        orders: res.items,
        page: res.page,
        hasMore: res.hasMore,
      );
    } catch (e) {
      if (!ref.mounted || generation != _readGeneration) return;
      state = state.copyWith(isLoading: false, errorMessage: e.toString());
    }
  }

  Future<void> loadMore() async {
    if (state.isLoading || state.isLoadingMore || !state.hasMore) return;
    final generation = _readGeneration;
    final nextPage = state.page + 1;
    state = state.copyWith(isLoadingMore: true, errorMessage: null);
    try {
      final res = await _repo.getBuyerOrdersPage(
        query: state.searchQuery,
        page: nextPage,
      );
      if (!ref.mounted || generation != _readGeneration) return;
      final existingIds = state.orders.map((o) => o.id).toSet();
      final merged = [
        ...state.orders,
        ...res.items.where((o) => !existingIds.contains(o.id)),
      ];
      state = state.copyWith(
        isLoadingMore: false,
        orders: merged,
        page: res.page,
        hasMore: res.hasMore && res.items.isNotEmpty,
      );
    } catch (e) {
      if (!ref.mounted || generation != _readGeneration) return;
      state = state.copyWith(isLoadingMore: false, errorMessage: e.toString());
    }
  }

  void setSearchQuery(String query) {
    state = state.copyWith(searchQuery: query);
  }

  void setFilter(OrderStatus? status) {
    if (status == null) {
      state = state.copyWith(clearFilter: true);
    } else {
      state = state.copyWith(filterStatus: status);
    }
  }

  Future<bool> confirmDelivery(String orderId) async {
    try {
      final updated = await _repo.confirmDelivery(orderId);
      final updatedList = state.orders
          .map((o) => o.id == orderId ? updated : o)
          .toList();
      state = state.copyWith(orders: updatedList);
      return true;
    } catch (e) {
      state = state.copyWith(errorMessage: e.toString());
      return false;
    }
  }

  Future<bool> cancelOrder(
    String orderId, {
    String? reason,
    String reasonCode = 'BUYER_REQUESTED',
  }) async {
    try {
      final updated = await _repo.cancelOrder(
        orderId,
        reason: reason,
        reasonCode: reasonCode,
      );
      final updatedList = state.orders
          .map((o) => o.id == orderId ? updated : o)
          .toList();
      state = state.copyWith(orders: updatedList);
      return true;
    } catch (e) {
      state = state.copyWith(errorMessage: e.toString());
      return false;
    }
  }

  Future<bool> confirmFinalPurchase(String orderId) async {
    final ok = await _repo.confirmFinalPurchase(orderId);
    if (ok) {
      await fetchOrders();
    }
    return ok;
  }

  Future<ShipmentTrackingModel?> createReturnShipment(
    String orderId, {
    required String reportId,
    String? requestId,
  }) async {
    try {
      final effectiveRequestId =
          (requestId != null && requestId.trim().isNotEmpty)
              ? requestId.trim()
              : const Uuid().v4();
      final shipment = await ref
          .read(shipmentRepositoryProvider)
          .createOrderShipment(
            orderId,
            requestId: effectiveRequestId,
            leg: 'BUYER_TO_SELLER',
            reportId: reportId,
          );
      ref.invalidate(orderShipmentsProvider(orderId));
      await fetchOrders();
      return shipment;
    } catch (e) {
      state = state.copyWith(errorMessage: e.toString());
      return null;
    }
  }
}
