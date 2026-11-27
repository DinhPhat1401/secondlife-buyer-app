import 'package:intl/intl.dart';

enum OrderStatus {
  pending('PENDING', 'Chờ xác nhận'),
  confirmed('CONFIRMED', 'Đã thanh toán Escrow'),
  pendingFinalPayment('PENDING_FINAL_PAYMENT', 'Chờ thanh toán tiền hàng (6h)'),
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
  final String? orderCode;
  final DateTime? refundedAt;

  const OrderReturnInfo({
    this.orderId,
    this.reportId,
    this.shipmentId,
    this.shipmentStatus,
    this.orderCode,
    this.refundedAt,
  });

  factory OrderReturnInfo.fromJson(Map<String, dynamic> json) {
    return OrderReturnInfo(
      orderId: json['orderId']?.toString(),
      reportId: json['reportId']?.toString(),
      shipmentId: json['shipmentId']?.toString(),
      shipmentStatus: json['shipmentStatus']?.toString(),
      orderCode: json['orderCode']?.toString(),
      refundedAt: json['refundedAt'] != null
          ? DateTime.tryParse(json['refundedAt'].toString())?.toLocal()
          : null,
    );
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
  final String? escrowStatus;
  final bool hasActiveDispute;
  final bool hasInspection;
  final String? shipmentId;
  final String? createdAt;
  final String? updatedAt;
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
    this.escrowStatus,
    this.hasActiveDispute = false,
    this.hasInspection = false,
    this.shipmentId,
    this.createdAt,
    this.updatedAt,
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
      addr = json['deliveryAddress'].toString();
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
      status: OrderStatus.fromString(json['status']?.toString() ?? json['orderStatus']?.toString()),
      escrowStatus: json['escrowStatus']?.toString(),
      hasActiveDispute: json['hasActiveDispute'] == true,
      hasInspection: json['hasInspection'] == true,
      shipmentId: json['shipmentId']?.toString(),
      createdAt: json['createdAt']?.toString(),
      updatedAt: json['updatedAt']?.toString(),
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

  bool get canConfirmDelivered => status == OrderStatus.shipping;
  bool get canCancel => status == OrderStatus.pending;
  bool get isPendingFinalPayment =>
      status == OrderStatus.pendingFinalPayment ||
      (hasInspection && inspectionStatus == 'PASSED' && finalPaymentPaidAt == null);

  bool get isExpiredOrForfeited =>
      status == OrderStatus.expired ||
      (status == OrderStatus.cancelled && finalPaymentDeadline != null && finalPaymentPaidAt == null);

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
