import 'dart:convert';
import 'package:intl/intl.dart';

enum OrderStatus {
  pending('PENDING', 'Chờ thanh toán'),
  confirmed('CONFIRMED', 'Đã thanh toán Escrow'),
  pendingFinalPayment('PENDING_FINAL_PAYMENT', 'Chờ trả tiền sau kiểm định'),
  shipping('SHIPPING', 'Đang vận chuyển'),
  delivered('DELIVERED', 'Đã nhận hàng'),
  cancelled('CANCELLED', 'Đã hủy'),
  expired('EXPIRED', 'Hết hạn (Bồi thường cọc)'),
  unknown('UNKNOWN', 'Đang xử lý');

  final String code;
  final String label;

  const OrderStatus(this.code, this.label);

  static OrderStatus fromString(String? val) {
    if (val == null || val.trim().isEmpty) return OrderStatus.pending;
    final normalized = val.trim().toUpperCase();
    switch (normalized) {
      case 'PENDING':
      case 'PAYMENT_PENDING':
      case 'AWAITING_PAYMENT':
      case 'WAITING_PAYMENT':
      case 'PENDING_PAYMENT':
      case 'CREATED':
      case 'ORDER_CREATED':
      case 'NEW':
        return OrderStatus.pending;

      case 'CONFIRMED':
      case 'ESCROWED':
      case 'ESCROW_HOLDING':
      case 'PAID':
      case 'PAYMENT_SUCCESS':
      case 'PROCESSING':
      case 'PREPARING':
      case 'READY_TO_SHIP':
      case 'SELLER_CONFIRMED':
      case 'WAITING_SELLER':
      case 'WAITING_CONFIRMATION':
      case 'AWAITING_CONFIRMATION':
      case 'AWAITING_SHIPMENT':
        return OrderStatus.confirmed;

      case 'PENDING_FINAL_PAYMENT':
      case 'INSPECTION_PASSED':
      case 'WAITING_FINAL_PAYMENT':
        return OrderStatus.pendingFinalPayment;

      case 'SHIPPING':
      case 'SHIPPED':
      case 'DELIVERING':
      case 'DELIVERING_TO_BUYER':
      case 'IN_TRANSIT':
        return OrderStatus.shipping;

      case 'DELIVERED':
      case 'COMPLETED':
      case 'SUCCESS':
      case 'RECEIVED':
      case 'FINISH':
      case 'FINISHED':
        return OrderStatus.delivered;

      case 'EXPIRED':
      case 'TIMEOUT':
        return OrderStatus.expired;

      case 'CANCELLED':
      case 'CANCELED':
      case 'FAILED':
      case 'REJECTED':
        return OrderStatus.cancelled;

      default:
        if (normalized.contains('PEND') || normalized.contains('WAIT') || normalized.contains('CREATE')) {
          return OrderStatus.pending;
        }
        if (normalized.contains('CONFIRM') || normalized.contains('PAID') || normalized.contains('ESCROW') || normalized.contains('PROCESS')) {
          return OrderStatus.confirmed;
        }
        if (normalized.contains('SHIP') || normalized.contains('TRANSIT')) {
          return OrderStatus.shipping;
        }
        if (normalized.contains('DELIVER') || normalized.contains('COMPLETE')) {
          return OrderStatus.delivered;
        }
        if (normalized.contains('CANCEL') || normalized.contains('FAIL')) {
          return OrderStatus.cancelled;
        }
        return OrderStatus.confirmed;
    }
  }
}

class OrderReturnInfo {
  final String? orderId;
  final String? reportId;
  final String? shipmentId;
  final String? shipmentStatus;
  final String? providerStatus;
  final bool? canRebook;
  final String? orderCode;
  final DateTime? refundedAt;

  const OrderReturnInfo({
    this.orderId,
    this.reportId,
    this.shipmentId,
    this.shipmentStatus,
    this.providerStatus,
    this.canRebook,
    this.orderCode,
    this.refundedAt,
  });

  factory OrderReturnInfo.fromJson(Map<String, dynamic> json) {
    return OrderReturnInfo(
      orderId: json['orderId']?.toString(),
      reportId: json['reportId']?.toString(),
      shipmentId: json['shipmentId']?.toString(),
      shipmentStatus: json['shipmentStatus']?.toString(),
      providerStatus: json['providerStatus']?.toString(),
      canRebook: json['canRebook'] is bool ? json['canRebook'] as bool : null,
      orderCode: json['orderCode']?.toString(),
      refundedAt: json['refundedAt'] != null
          ? DateTime.tryParse(json['refundedAt'].toString())?.toLocal()
          : null,
    );
  }

  bool get needsReturnShipmentBooking {
    if (refundedAt != null) return false;
    final normStatus = shipmentStatus?.trim().toUpperCase() ?? '';
    final normProvider = providerStatus?.trim().toUpperCase() ?? '';
    if (shipmentId == null || shipmentId!.trim().isEmpty) return true;
    if (normStatus == 'CANCELLED' || normStatus == 'CANCELED') return true;
    if (canRebook == true) return true;
    if (normStatus == 'FAILED' &&
        (normProvider == 'REJECTED' || normProvider == 'EXPIRED') &&
        canRebook != false) {
      return true;
    }
    return false;
  }

  bool get canRebookReturn => needsReturnShipmentBooking;

  bool get hasExistingShipment =>
      shipmentId != null && shipmentId!.trim().isNotEmpty;

  String get returnShipmentStatusLabel {
    final normStatus = shipmentStatus?.trim().toUpperCase() ?? '';
    final normProvider = providerStatus?.trim().toUpperCase() ?? '';
    if (normStatus == 'FAILED') {
      if (canRebookReturn && normProvider == 'EXPIRED') {
        return 'Vận đơn hoàn hết hạn tìm tài xế · Chờ tạo lại';
      }
      if (canRebookReturn && normProvider == 'REJECTED') {
        return 'Lalamove từ chối vận đơn hoàn · Chờ tạo lại';
      }
      return 'Vận đơn hoàn cần đối soát';
    }
    if (normStatus == 'CANCELLED' || normStatus == 'CANCELED') {
      return 'Vận đơn hoàn đã hủy · Chờ tạo lại';
    }
    if (normStatus == 'DELIVERED' || normStatus == 'COMPLETED') {
      return 'Đã hoàn hàng về người bán';
    }
    if (normStatus == 'PICKED' ||
        normStatus == 'PICKED_UP' ||
        normStatus == 'SHIPPED' ||
        normStatus == 'IN_TRANSIT' ||
        normStatus == 'DELIVERING') {
      return 'Đang hoàn hàng về người bán';
    }
    if (normStatus == 'ASSIGNED' || normStatus == 'ON_GOING') {
      return 'Tài xế đang đến lấy hàng hoàn';
    }
    if (normStatus == 'PENDING' ||
        normStatus == 'CREATING' ||
        normStatus == 'ASSIGNING_DRIVER' ||
        normStatus == 'READY_TO_PICK') {
      return 'Đang tìm tài xế hoàn hàng';
    }
    return 'Đang xử lý vận đơn hoàn';
  }
}

class BuyerOrderModel {
  final String id;
  final String? orderNumber;
  final String? postId;
  final String postTitle;
  final String? postThumbnail;
  final String sellerId;
  final String sellerName;
  final String? sellerPhone;
  final String deliveryAddress;
  final double itemPrice;
  final double shippingFee;
  final double totalAmount;
  final OrderStatus status;
  final String rawStatus;
  final String? paymentMethod;
  final String? escrowStatus;
  final bool hasActiveDispute;
  final bool hasInspection;
  final String? inspectionOrderType;
  final String? linkedInspectionId;
  final String? shipmentId;
  final String? createdAt;
  final String? updatedAt;
  final DateTime? paidAt;
  final DateTime? sellerConfirmedAt;
  final DateTime? sellerReadyAt;
  final DateTime? confirmationDeadline;
  final DateTime? handoverDeadline;
  final DateTime? carrierPickedUpAt;
  final DateTime? shippingDeliveredAt;
  final DateTime? finalPaymentDeadline; // [MỚI] Hạn chót 6 giờ thanh toán sau khi kiểm định Đạt
  final DateTime? finalPaymentPaidAt;
  final String? inspectionStatus; // PASSED, FAILED
  final String? tamperSealId;
  final String? videoProofUrl;
  final double inspectionFeeBuyerShare;
  final OrderReturnInfo? orderReturn;

  const BuyerOrderModel({
    required this.id,
    this.orderNumber,
    this.postId,
    required this.postTitle,
    this.postThumbnail,
    required this.sellerId,
    required this.sellerName,
    this.sellerPhone,
    required this.deliveryAddress,
    required this.itemPrice,
    this.shippingFee = 0.0,
    required this.totalAmount,
    required this.status,
    this.rawStatus = '',
    this.paymentMethod,
    this.escrowStatus,
    this.hasActiveDispute = false,
    this.hasInspection = false,
    this.inspectionOrderType,
    this.linkedInspectionId,
    this.shipmentId,
    this.createdAt,
    this.updatedAt,
    this.paidAt,
    this.sellerConfirmedAt,
    this.sellerReadyAt,
    this.confirmationDeadline,
    this.handoverDeadline,
    this.carrierPickedUpAt,
    this.shippingDeliveredAt,
    this.finalPaymentDeadline,
    this.finalPaymentPaidAt,
    this.inspectionStatus,
    this.tamperSealId,
    this.videoProofUrl,
    this.inspectionFeeBuyerShare = 0.0,
    this.orderReturn,
  });

  factory BuyerOrderModel.fromJson(Map<String, dynamic> json) {
    final itemPrice = (json['finalPrice'] as num?)?.toDouble() ??
        (json['itemPrice'] as num?)?.toDouble() ??
        (json['price'] as num?)?.toDouble() ??
        0.0;
    final shippingFee = (json['shippingFee'] as num?)?.toDouble() ?? 0.0;
    final total = (json['totalAmount'] as num?)?.toDouble() ??
        (json['totalPaid'] as num?)?.toDouble() ??
        (itemPrice + shippingFee);

    String addr = '';
    if (json['deliveryAddress'] is Map) {
      final m = json['deliveryAddress'] as Map;
      addr = (m['address'] ?? m['fullAddress'] ?? m['detailAddress'] ?? '').toString();
    } else if (json['deliveryAddress'] != null) {
      final raw = json['deliveryAddress'].toString().trim();
      if (raw.startsWith('{') || raw.startsWith('[')) {
        try {
          final decoded = jsonDecode(raw);
          if (decoded is Map) {
            addr = (decoded['address'] ?? decoded['fullAddress'] ?? decoded['detailAddress'] ?? '').toString();
          }
        } on FormatException {
          addr = '';
        }
      } else {
        addr = raw;
      }
    }

    DateTime? deadline;
    if (json['finalPaymentDeadline'] != null) {
      deadline = DateTime.tryParse(json['finalPaymentDeadline'].toString());
    }

    DateTime? paidTime;
    if (json['finalPaymentPaidAt'] != null) {
      paidTime = DateTime.tryParse(json['finalPaymentPaidAt'].toString());
    }

    final feeShare = (json['buyerInspectionFeeShare'] as num?)?.toDouble() ??
        (json['inspectionFeeBuyerShare'] as num?)?.toDouble() ??
        0.0;

    final rawStatusStr =
        (json['status']?.toString() ?? json['orderStatus']?.toString() ?? '')
            .trim();
    DateTime? parseTs(String key) => json[key] != null
        ? DateTime.tryParse(json[key].toString())
        : null;

    return BuyerOrderModel(
      id: json['id']?.toString() ?? '',
      orderNumber: json['orderNumber']?.toString(),
      postId: json['postId']?.toString(),
      postTitle: (json['postTitle'] ?? json['productTitle'] ?? json['title'] ?? '').toString(),
      postThumbnail: (json['postThumbnail'] ?? json['postImageUrl'] ?? json['thumbnail'] ?? json['imageUrl'])?.toString(),
      sellerId: json['sellerId']?.toString() ?? '',
      sellerName: json['sellerName']?.toString() ?? '',
      sellerPhone: json['sellerPhone']?.toString(),
      deliveryAddress: addr,
      itemPrice: itemPrice,
      shippingFee: shippingFee,
      totalAmount: total,
      status: OrderStatus.fromString(rawStatusStr),
      rawStatus: rawStatusStr,
      paymentMethod: json['paymentMethod']?.toString(),
      escrowStatus: json['escrowStatus']?.toString(),
      hasActiveDispute: json['hasActiveDispute'] == true,
      hasInspection: json['hasInspection'] == true,
      inspectionOrderType: json['inspectionOrderType']?.toString(),
      linkedInspectionId: json['linkedInspectionId']?.toString(),
      shipmentId: json['shipmentId']?.toString(),
      createdAt: json['createdAt']?.toString(),
      updatedAt: json['updatedAt']?.toString(),
      paidAt: parseTs('paidAt'),
      sellerConfirmedAt: parseTs('sellerConfirmedAt'),
      sellerReadyAt: parseTs('sellerReadyAt'),
      confirmationDeadline: parseTs('confirmationDeadline'),
      handoverDeadline: parseTs('handoverDeadline'),
      carrierPickedUpAt: parseTs('carrierPickedUpAt'),
      shippingDeliveredAt: parseTs('shippingDeliveredAt'),
      finalPaymentDeadline: deadline,
      finalPaymentPaidAt: paidTime,
      inspectionStatus: json['inspectionStatus']?.toString(),
      tamperSealId: json['tamperSealId']?.toString(),
      videoProofUrl: json['videoProofUrl']?.toString(),
      inspectionFeeBuyerShare: feeShare,
      orderReturn: json['orderReturn'] is Map<String, dynamic>
          ? OrderReturnInfo.fromJson(json['orderReturn'] as Map<String, dynamic>)
          : null,
    );
  }

  factory BuyerOrderModel.fromFeedItem(Map<String, dynamic> feedItem) {
    final orderJson = Map<String, dynamic>.from(
      (feedItem['order'] as Map<String, dynamic>?) ?? const {},
    );
    if (feedItem['sellerName'] != null) {
      orderJson['sellerName'] = feedItem['sellerName'];
    }
    if (feedItem['postImageUrl'] != null) {
      orderJson['postImageUrl'] = feedItem['postImageUrl'];
    }
    orderJson['hasActiveDispute'] = feedItem['hasActiveDispute'] ?? orderJson['hasActiveDispute'];
    if (feedItem['orderReturn'] != null) {
      orderJson['orderReturn'] = feedItem['orderReturn'];
    }
    final inspection = feedItem['inspection'];
    if (inspection is Map<String, dynamic>) {
      orderJson['hasInspection'] = true;
      orderJson['inspectionStatus'] = inspection['status'];
      orderJson['inspectionOrderType'] ??= inspection['orderType'];
      orderJson['linkedInspectionId'] ??= inspection['id'];
      orderJson['finalPaymentDeadline'] ??= inspection['finalPaymentDeadline'];
      orderJson['finalPaymentPaidAt'] ??= inspection['finalPaymentPaidAt'];
      orderJson['tamperSealId'] ??= inspection['tamperSealId'];
      orderJson['videoProofUrl'] ??= inspection['videoProofUrl'];
      orderJson['buyerInspectionFeeShare'] ??= inspection['buyerFeeShare'];
    }
    return BuyerOrderModel.fromJson(orderJson);
  }

  String get productTitle => postTitle;
  String? get primaryImage => postThumbnail;

  bool get isAtCenterInspection =>
      inspectionOrderType?.toUpperCase() == 'AT_CENTER';

  bool get isAwaitingSellerConfirm =>
      status == OrderStatus.confirmed && sellerConfirmedAt == null;

  bool get isSellerConfirmedPreparing =>
      status == OrderStatus.confirmed &&
      sellerConfirmedAt != null &&
      sellerReadyAt == null;

  bool get isReadyForCarrierPickup =>
      status == OrderStatus.confirmed && sellerReadyAt != null;

  bool get isCompletedReleased =>
      rawStatus.toUpperCase() == 'COMPLETED' ||
      escrowStatus?.toUpperCase() == 'RELEASED';

  bool get isAwaitingBuyerReceipt =>
      !hasActiveDispute &&
      rawStatus.toUpperCase() == 'DELIVERED' &&
      !isCompletedReleased &&
      (escrowStatus == null || escrowStatus!.toUpperCase() == 'HELD');

  bool get canConfirmDelivered => isAwaitingBuyerReceipt;

  DateTime? get escrowAutoReleaseAt =>
      shippingDeliveredAt?.toLocal().add(const Duration(hours: 48));

  bool get canCancel =>
      status == OrderStatus.pending ||
      (status == OrderStatus.confirmed &&
          !hasInspection &&
          carrierPickedUpAt == null &&
          shipmentId == null &&
          (escrowStatus == null || escrowStatus!.toUpperCase() == 'HELD'));

  bool get canCreateReturnShipment {
    final ret = orderReturn;
    if (ret == null || ret.reportId == null || ret.reportId!.trim().isEmpty) {
      return false;
    }
    return ret.needsReturnShipmentBooking;
  }

  String get displayStatusLabel {
    if (orderReturn != null) {
      if (orderReturn!.refundedAt != null) {
        return 'Đã hoàn hàng & hoàn tiền';
      }
      return 'Được duyệt hoàn hàng';
    }
    if (hasActiveDispute) return 'Đang khiếu nại';
    if (rawStatus.toUpperCase() == 'DELIVERED' && !isCompletedReleased) {
      return 'Đã giao • Chờ xác nhận';
    }
    if (isCompletedReleased) return 'Hoàn tất';
    if (isReadyForCarrierPickup) return 'Đã đóng gói • Chờ lấy hàng';
    if (isSellerConfirmedPreparing) {
      return isAtCenterInspection
          ? 'Chờ trung tâm kiểm định điều phối giao'
          : 'Người bán đang đóng gói';
    }
    if (isAwaitingSellerConfirm) return 'Chờ người bán xác nhận';
    return status.label;
  }
  bool get isPendingFinalPayment =>
      status == OrderStatus.pendingFinalPayment ||
      (hasInspection && inspectionStatus == 'PASSED' && finalPaymentPaidAt == null);

  bool get isExpiredOrForfeited =>
      status == OrderStatus.expired ||
      (status == OrderStatus.cancelled && finalPaymentDeadline != null && finalPaymentPaidAt == null);

  /// Mirrors Web FE `canOpenOrderDispute` (`orderDispute.ts`):
  /// Only allow opening a new dispute when DELIVERED while Escrow is still HELD/FROZEN
  /// (within 48h of delivery), never on already COMPLETED/RELEASED orders.
  bool get canOpenDispute {
    if (isCompletedReleased) return false;
    if (rawStatus.toUpperCase() != 'DELIVERED') return false;
    final escrow = (escrowStatus ?? '').toUpperCase();
    if (escrow.isNotEmpty && escrow != 'HELD' && escrow != 'FROZEN') {
      return false;
    }
    if (shippingDeliveredAt != null) {
      final elapsed = DateTime.now().difference(shippingDeliveredAt!);
      if (elapsed > const Duration(hours: 48)) return false;
    }
    return true;
  }

  String get formattedCreatedDate {
    final raw = (createdAt ?? '').trim();
    if (raw.isEmpty) return '';
    final parsed = DateTime.tryParse(raw);
    if (parsed == null) return '';
    return DateFormat('dd/MM/yyyy').format(parsed.toLocal());
  }

  String get formattedTotal {
    final f = NumberFormat.currency(locale: 'vi_VN', symbol: '₫', decimalDigits: 0);
    return f.format(totalAmount);
  }

  String get formattedItemPrice {
    final f = NumberFormat.currency(locale: 'vi_VN', symbol: '₫', decimalDigits: 0);
    return f.format(itemPrice);
  }

  String get formattedShippingFee {
    final f = NumberFormat.currency(locale: 'vi_VN', symbol: '₫', decimalDigits: 0);
    return f.format(shippingFee);
  }
}
