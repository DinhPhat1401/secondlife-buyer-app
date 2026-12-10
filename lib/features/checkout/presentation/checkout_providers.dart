import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../auth/presentation/auth_providers.dart';
import '../../marketplace/presentation/marketplace_providers.dart';
import '../../orders/presentation/buyer_order_providers.dart';
import '../../wallet/presentation/wallet_providers.dart';
import '../data/checkout_repository.dart';
import '../domain/checkout_models.dart';
import '../domain/checkout_request_ids.dart';

final checkoutRepositoryProvider = Provider<CheckoutRepository>((ref) {
  final client = ref.watch(apiClientProvider);
  return CheckoutRepository(client);
});

class SelectedDeliveryAddressNotifier extends Notifier<DeliveryAddressModel> {
  int _restoreGeneration = 0;
  int _selectionRevision = 0;

  @override
  DeliveryAddressModel build() {
    final user = ref.watch(authNotifierProvider).user;
    final generation = ++_restoreGeneration;
    final revision = _selectionRevision;
    if (user != null && user.id.isNotEmpty) {
      Future.microtask(() => _restoreAddress(user.id, generation, revision));
    }
    return DeliveryAddressModel(
      name: user?.fullName ?? '',
      phone: user?.phone ?? '',
      latitude: 0,
      longitude: 0,
      address: '',
    );
  }

  Future<void> _restoreAddress(
    String userId,
    int generation,
    int revision,
  ) async {
    Map<String, dynamic>? rawAddress;
    final repository = ref.read(checkoutRepositoryProvider);
    try {
      final savedOnServer = await repository.getSavedDeliveryAddress();
      if (savedOnServer != null &&
          generation == _restoreGeneration &&
          revision == _selectionRevision &&
          !state.isValid) {
        state = savedOnServer;
        await ref
            .read(secureStorageProvider)
            .saveDeliveryAddress(
              userId: userId,
              address: savedOnServer.toJson(),
            );
        return;
      }
    } catch (_) {
      // Fall back to the local copy if the account address cannot be loaded.
    }
    try {
      rawAddress = await ref
          .read(secureStorageProvider)
          .getDeliveryAddress(userId);
    } catch (_) {
      return;
    }
    if (rawAddress == null ||
        generation != _restoreGeneration ||
        revision != _selectionRevision ||
        state.isValid) {
      return;
    }
    final savedAddress = DeliveryAddressModel.fromJson(rawAddress);
    if (savedAddress.isValid) state = savedAddress;
  }

  Future<void> setAddress(DeliveryAddressModel address) async {
    _selectionRevision++;
    final revision = _selectionRevision;
    state = address;
    final userId = ref.read(authNotifierProvider).user?.id;
    if (userId == null || userId.isEmpty) return;
    try {
      await ref
          .read(secureStorageProvider)
          .saveDeliveryAddress(userId: userId, address: address.toJson());
    } catch (_) {
      // Keep the selected address usable in this session if secure storage fails.
    }
    try {
      final savedOnServer = await ref
          .read(checkoutRepositoryProvider)
          .saveDeliveryAddress(address);
      if (_selectionRevision == revision) {
        state = savedOnServer;
        await ref
            .read(secureStorageProvider)
            .saveDeliveryAddress(
              userId: userId,
              address: savedOnServer.toJson(),
            );
      }
    } catch (_) {
      // The locally saved address remains available when the network is unavailable.
    }
  }

  /// Syncs the selected delivery address directly from server after address book CRUD.
  Future<void> syncFromServer({DeliveryAddressModel? preferred}) async {
    _selectionRevision++;
    final user = ref.read(authNotifierProvider).user;
    if (preferred != null && preferred.isValid) {
      state = preferred;
      if (user != null && user.id.isNotEmpty) {
        try {
          await ref
              .read(secureStorageProvider)
              .saveDeliveryAddress(userId: user.id, address: preferred.toJson());
        } catch (_) {}
      }
      return;
    }
    try {
      final savedOnServer = await ref
          .read(checkoutRepositoryProvider)
          .getSavedDeliveryAddress();
      if (!ref.mounted) return;
      if (savedOnServer != null && savedOnServer.isValid) {
        state = savedOnServer;
        if (user != null && user.id.isNotEmpty) {
          try {
            await ref
                .read(secureStorageProvider)
                .saveDeliveryAddress(
                  userId: user.id,
                  address: savedOnServer.toJson(),
                );
          } catch (_) {}
        }
      } else {
        state = DeliveryAddressModel(
          name: user?.fullName ?? '',
          phone: user?.phone ?? '',
          latitude: 0,
          longitude: 0,
          address: '',
        );
        if (user != null && user.id.isNotEmpty) {
          try {
            await ref
                .read(secureStorageProvider)
                .clearDeliveryAddress(user.id);
          } catch (_) {}
        }
      }
    } catch (_) {}
  }
}

final selectedDeliveryAddressProvider =
    NotifierProvider<SelectedDeliveryAddressNotifier, DeliveryAddressModel>(
      SelectedDeliveryAddressNotifier.new,
    );

final shippingQuoteProvider =
    FutureProvider.autoDispose.family<
      ShippingQuoteModel,
      ({String postId, String? negotiationId})
    >((ref, arg) async {
      final repo = ref.watch(checkoutRepositoryProvider);
      final address = ref.watch(selectedDeliveryAddressProvider);

      return repo.getShippingQuote(
        postId: arg.postId,
        address: address,
        negotiationId: arg.negotiationId,
      );
    });

class CheckoutState {
  final bool isSubmitting;
  final String? errorMessage;
  final String? successOrderId;

  const CheckoutState({
    this.isSubmitting = false,
    this.errorMessage,
    this.successOrderId,
  });

  CheckoutState copyWith({
    bool? isSubmitting,
    String? errorMessage,
    String? successOrderId,
  }) {
    return CheckoutState(
      isSubmitting: isSubmitting ?? this.isSubmitting,
      errorMessage: errorMessage,
      successOrderId: successOrderId ?? this.successOrderId,
    );
  }
}

final checkoutNotifierProvider =
    NotifierProvider.autoDispose<CheckoutNotifier, CheckoutState>(
      CheckoutNotifier.new,
    );

class CheckoutNotifier extends Notifier<CheckoutState> {
  final CheckoutRequestIds _requestIds = CheckoutRequestIds();

  @override
  CheckoutState build() {
    ref.onDispose(_requestIds.clear);
    return const CheckoutState();
  }

  void reset() {
    _requestIds.clear();
    state = const CheckoutState();
  }

  void clearError() {
    if (state.errorMessage != null) {
      state = state.copyWith(errorMessage: null);
    }
  }

  Future<String?> submitOrder({
    required String postId,
    required String shippingQuoteId,
    String? negotiationId,
    String paymentMethod = 'WALLET',
  }) async {
    state = state.copyWith(isSubmitting: true, errorMessage: null);
    try {
      final repo = ref.read(checkoutRepositoryProvider);
      final requestId = _requestIds.forOrder(
        postId: postId,
        shippingQuoteId: shippingQuoteId,
        negotiationId: negotiationId,
        paymentMethod: paymentMethod,
      );

      final request = CreateOrderRequestModel(
        postId: postId,
        shippingQuoteId: shippingQuoteId,
        requestId: requestId,
        negotiationId: negotiationId,
        paymentMethod: paymentMethod,
      );

      final result = await repo.createOrder(request);
      final orderId = (result['id'] ?? result['orderId'])?.toString().trim();
      if (orderId == null || orderId.isEmpty) {
        throw StateError('Máy chủ không trả về mã đơn hàng.');
      }

      // Refresh wallet balance after escrow payment deduction if wallet was used
      if (paymentMethod == 'WALLET') {
        ref.invalidate(sellerWalletNotifierProvider);
      }

      ref.invalidate(buyerOrdersNotifierProvider);
      ref.invalidate(postDetailProvider(postId));
      ref.invalidate(marketplacePostsProvider);
      _requestIds.clear();
      state = state.copyWith(isSubmitting: false, successOrderId: orderId);
      return orderId;
    } catch (e) {
      state = state.copyWith(isSubmitting: false, errorMessage: e.toString());
      return null;
    }
  }
}

final orderBankPaymentProvider =
    FutureProvider.autoDispose.family<OrderBankPaymentResponse, String>((
      ref,
      orderId,
    ) async {
      final repo = ref.watch(checkoutRepositoryProvider);
      return repo.getOrderBankPayment(orderId);
    });
