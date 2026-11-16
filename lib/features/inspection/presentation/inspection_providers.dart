import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/error_handler.dart';
import '../../auth/presentation/auth_providers.dart';
import '../../checkout/domain/checkout_models.dart';
import '../../shipments/data/shipment_repository.dart';
import '../../shipments/domain/shipment_models.dart';
import '../../wallet/presentation/wallet_providers.dart';
import '../data/inspection_repository.dart';
import '../domain/inspection_models.dart';

final inspectionRepositoryProvider = Provider<InspectionRepository>((ref) {
  final client = ref.watch(apiClientProvider);
  return InspectionRepository(client);
});

final inspectionCentersProvider =
    FutureProvider.autoDispose<List<InspectionCenterModel>>((ref) async {
  final repo = ref.watch(inspectionRepositoryProvider);
  return repo.getInspectionCenters();
});

typedef InspectionQuoteParams = ({
  String postId,
  DeliveryAddressModel address,
  InspectionOrderType? orderType,
  String? inspectionCenterId,
  String? negotiationId,
});

final inspectionQuoteProvider =
    FutureProvider.family<InspectionQuoteModel, InspectionQuoteParams>((ref, arg) async {
  final repo = ref.watch(inspectionRepositoryProvider);
  return repo.getQuote(
    postId: arg.postId,
    address: arg.address,
    orderType: arg.orderType,
    inspectionCenterId: arg.inspectionCenterId,
    negotiationId: arg.negotiationId,
  );
});

final myBuyerInspectionOrdersProvider =
    FutureProvider.autoDispose<List<InspectionOrderModel>>((ref) async {
  final repo = ref.watch(inspectionRepositoryProvider);
  return repo.getMyBuyerInspectionOrders();
});

final inspectionOrderShipmentsProvider =
    FutureProvider.family<List<ShipmentTrackingModel>, String>((ref, inspectionOrderId) async {
  final repo = ref.watch(shipmentRepositoryProvider);
  return repo.getInspectionShipments(inspectionOrderId);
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

  Future<bool> buyerRespondRequest(
    String orderId, {
    required String action,
    String? counterFeePayer,
    bool? buyerConsentZin,
    String? note,
  }) async {
    state = state.copyWith(isSubmitting: true, errorMessage: null);
    try {
      final repo = ref.read(inspectionRepositoryProvider);
      await repo.buyerRespondRequest(
        orderId,
        action: action,
        counterFeePayer: counterFeePayer,
        buyerConsentZin: buyerConsentZin,
        note: note,
      );
      ref.invalidate(myBuyerInspectionOrdersProvider);
      state = state.copyWith(isSubmitting: false);
      return true;
    } on AppException catch (e) {
      state = state.copyWith(isSubmitting: false, errorMessage: e.message);
      return false;
    } catch (e) {
      state = state.copyWith(
          isSubmitting: false,
          errorMessage: 'Lỗi phản hồi đề xuất chia phí: $e');
      return false;
    }
  }

  Future<bool> confirmFinalPurchase(
    String orderId, {
    String? requestId,
    String? shippingQuoteId,
    String paymentMethod = 'WALLET',
    DeliveryAddressModel? deliveryAddress,
  }) async {
    state = state.copyWith(isSubmitting: true, errorMessage: null);
    try {
      final repo = ref.read(inspectionRepositoryProvider);
      await repo.confirmFinalPurchase(
        orderId,
        requestId: requestId,
        shippingQuoteId: shippingQuoteId,
        paymentMethod: paymentMethod,
        deliveryAddress: deliveryAddress,
      );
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

  Future<bool> rejectPurchase(String orderId, {String? reason}) async {
    state = state.copyWith(isSubmitting: true, errorMessage: null);
    try {
      final repo = ref.read(inspectionRepositoryProvider);
      await repo.rejectPurchase(orderId, reason: reason);
      ref.invalidate(myBuyerInspectionOrdersProvider);
      state = state.copyWith(isSubmitting: false);
      return true;
    } on AppException catch (e) {
      state = state.copyWith(isSubmitting: false, errorMessage: e.message);
      return false;
    } catch (e) {
      state = state.copyWith(
          isSubmitting: false,
          errorMessage: 'Lỗi gửi yêu cầu từ chối mua: $e');
      return false;
    }
  }

  Future<bool> acceptCounterAppointment(String orderId) async {
    state = state.copyWith(isSubmitting: true, errorMessage: null);
    try {
      final repo = ref.read(inspectionRepositoryProvider);
      await repo.acceptCounterAppointment(orderId);
      ref.invalidate(myBuyerInspectionOrdersProvider);
      state = state.copyWith(isSubmitting: false);
      return true;
    } on AppException catch (e) {
      state = state.copyWith(isSubmitting: false, errorMessage: e.message);
      return false;
    } catch (e) {
      state = state.copyWith(
          isSubmitting: false,
          errorMessage: 'Lỗi chấp nhận lịch hẹn đề xuất: $e');
      return false;
    }
  }
}

final inspectionSubmissionNotifierProvider =
    NotifierProvider<InspectionSubmissionNotifier, InspectionSubmissionState>(
        InspectionSubmissionNotifier.new);
