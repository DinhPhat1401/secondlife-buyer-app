import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/error_handler.dart';
import '../../auth/presentation/auth_providers.dart';
import '../../checkout/domain/checkout_models.dart';
import '../../wallet/presentation/wallet_providers.dart';
import '../data/inspection_repository.dart';
import '../domain/inspection_models.dart';

final inspectionRepositoryProvider = Provider<InspectionRepository>((ref) {
  final client = ref.watch(apiClientProvider);
  return InspectionRepository(client);
});

final inspectionQuoteProvider = FutureProvider.family<InspectionQuoteModel,
    ({String postId, DeliveryAddressModel address})>((ref, arg) async {
  final repo = ref.watch(inspectionRepositoryProvider);
  return repo.getQuote(postId: arg.postId, address: arg.address);
});

final myBuyerInspectionOrdersProvider =
    FutureProvider.autoDispose<List<InspectionOrderModel>>((ref) async {
  final repo = ref.watch(inspectionRepositoryProvider);
  return repo.getMyBuyerInspectionOrders();
});

class InspectionSubmissionState {
  final bool isSubmitting;
  final String? errorMessage;
  final InspectionOrderModel? createdOrder;

  const InspectionSubmissionState({
    this.isSubmitting = false,
    this.errorMessage,
    this.createdOrder,
  });

  InspectionSubmissionState copyWith({
    bool? isSubmitting,
    String? errorMessage,
    InspectionOrderModel? createdOrder,
  }) {
    return InspectionSubmissionState(
      isSubmitting: isSubmitting ?? this.isSubmitting,
      errorMessage: errorMessage,
      createdOrder: createdOrder ?? this.createdOrder,
    );
  }
}

class InspectionSubmissionNotifier
    extends Notifier<InspectionSubmissionState> {
  @override
  InspectionSubmissionState build() => const InspectionSubmissionState();

  Future<InspectionOrderModel?> submitInspection(
      InspectionBuyRequestModel request) async {
    state = state.copyWith(isSubmitting: true, errorMessage: null);
    try {
      final repo = ref.read(inspectionRepositoryProvider);
      final result = await repo.requestInspection(request);
      state = state.copyWith(isSubmitting: false, createdOrder: result);
      ref.invalidate(myBuyerInspectionOrdersProvider);
      return result;
    } on AppException catch (e) {
      state = state.copyWith(isSubmitting: false, errorMessage: e.message);
      return null;
    } catch (e) {
      state = state.copyWith(
          isSubmitting: false,
          errorMessage: 'Lỗi gửi yêu cầu kiểm định: $e');
      return null;
    }
  }

  Future<bool> payInspectionFee(String orderId) async {
    state = state.copyWith(isSubmitting: true, errorMessage: null);
    try {
      final repo = ref.read(inspectionRepositoryProvider);
      await repo.payInspectionFee(orderId);
      ref.invalidate(myBuyerInspectionOrdersProvider);
      ref.invalidate(sellerWalletNotifierProvider);
      state = state.copyWith(isSubmitting: false);
      return true;
    } on AppException catch (e) {
      state = state.copyWith(isSubmitting: false, errorMessage: e.message);
      return false;
    } catch (e) {
      state = state.copyWith(
          isSubmitting: false, errorMessage: 'Lỗi ký quỹ phí kiểm định: $e');
      return false;
    }
  }

  Future<bool> confirmFinalPurchase(String orderId) async {
    state = state.copyWith(isSubmitting: true, errorMessage: null);
    try {
      final repo = ref.read(inspectionRepositoryProvider);
      await repo.confirmFinalPurchase(orderId);
      ref.invalidate(myBuyerInspectionOrdersProvider);
      ref.invalidate(sellerWalletNotifierProvider);
      state = state.copyWith(isSubmitting: false);
      return true;
    } on AppException catch (e) {
      state = state.copyWith(isSubmitting: false, errorMessage: e.message);
      return false;
    } catch (e) {
      state = state.copyWith(
          isSubmitting: false,
          errorMessage: 'Lỗi hoàn tất thanh toán mua hàng: $e');
      return false;
    }
  }
}

final inspectionSubmissionNotifierProvider =
    NotifierProvider<InspectionSubmissionNotifier, InspectionSubmissionState>(
        InspectionSubmissionNotifier.new);
