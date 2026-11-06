import '../../checkout/domain/checkout_models.dart';

enum InspectionOrderType {
  atHome('AT_HOME', 'Kỹ thuật viên đến tận nhà'),
  atCenter('AT_CENTER', 'Kiểm định tại Hub SecondLife');

  final String code;
  final String label;
  const InspectionOrderType(this.code, this.label);

  static InspectionOrderType fromCode(String? code) {
    if (code == 'AT_CENTER') return InspectionOrderType.atCenter;
    return InspectionOrderType.atHome;
  }
}

enum InspectionFeePayer {
  split5050('SPLIT_50_50', 'Chia đôi 50/50 (Khuyên dùng)'),
  buyerPays('BUYER_PAYS', 'Tôi trả 100% (Người mua)'),
  sellerPays('SELLER_PAYS', 'Người bán trả 100% (Cần duyệt)');

  final String code;
  final String label;
  const InspectionFeePayer(this.code, this.label);

  static InspectionFeePayer fromCode(String? code) {
    if (code == 'BUYER_PAYS') return InspectionFeePayer.buyerPays;
    if (code == 'SELLER_PAYS') return InspectionFeePayer.sellerPays;
    return InspectionFeePayer.split5050;
  }
}

class InspectionTravelTierModel {
  final int tierNumber;
  final String name;
  final double fromKm;
  final double? toKm;
  final double pricePerKm;

  InspectionTravelTierModel({
    required this.tierNumber,
    required this.name,
    required this.fromKm,
    this.toKm,
    required this.pricePerKm,
  });

  factory InspectionTravelTierModel.fromJson(Map<String, dynamic> json) {
    return InspectionTravelTierModel(
      tierNumber: json['tierNumber'] is int ? json['tierNumber'] : 0,
      name: json['name']?.toString() ?? '',
      fromKm: (json['fromKm'] as num?)?.toDouble() ?? 0.0,
      toKm: (json['toKm'] as num?)?.toDouble(),
      pricePerKm: (json['pricePerKm'] as num?)?.toDouble() ?? 0.0,
    );
  }
}

class InspectionQuoteModel {
  final String postId;
  final String postTitle;
  final double postPrice;
  final double baseInspectionFee;

  // AT_HOME
  final double travelDistanceKm;
  final double travelFeeOneWay;
  final double travelFeeRoundTrip;
  final double atHomeTotalFee;
  final List<InspectionTravelTierModel> appliedTiers;
  final Map<String, double> atHomeSplitOptions;

  // AT_CENTER
  final double shippingToCenterFee;
  final double returnShippingReserveFee;
  final double atCenterTotalFee;
  final Map<String, double> atCenterSplitOptions;

  InspectionQuoteModel({
    required this.postId,
    required this.postTitle,
    required this.postPrice,
    required this.baseInspectionFee,
    required this.travelDistanceKm,
    required this.travelFeeOneWay,
    required this.travelFeeRoundTrip,
    required this.atHomeTotalFee,
    required this.appliedTiers,
    required this.atHomeSplitOptions,
    required this.shippingToCenterFee,
    required this.returnShippingReserveFee,
    required this.atCenterTotalFee,
    required this.atCenterSplitOptions,
  });

  factory InspectionQuoteModel.fromJson(Map<String, dynamic> json) {
    List<InspectionTravelTierModel> tiers = [];
    if (json['appliedTiers'] is List) {
      tiers = (json['appliedTiers'] as List)
          .map((e) => InspectionTravelTierModel.fromJson(e as Map<String, dynamic>))
          .toList();
    }

    Map<String, double> homeSplits = {};
    if (json['atHomeSplitOptions'] is Map) {
      (json['atHomeSplitOptions'] as Map).forEach((k, v) {
        homeSplits[k.toString()] = (v as num?)?.toDouble() ?? 0.0;
      });
    }

    Map<String, double> centerSplits = {};
    if (json['atCenterSplitOptions'] is Map) {
      (json['atCenterSplitOptions'] as Map).forEach((k, v) {
        centerSplits[k.toString()] = (v as num?)?.toDouble() ?? 0.0;
      });
    }

    final baseFee = (json['baseInspectionFee'] ?? json['baseFee'] as num?)?.toDouble() ?? 100000.0;
    final distKm = (json['travelDistanceKm'] as num?)?.toDouble() ?? 0.0;
    final oneWay = (json['travelFeeOneWay'] as num?)?.toDouble() ?? 0.0;
    final roundTrip = (json['travelFeeRoundTrip'] as num?)?.toDouble() ?? (oneWay * 2);
    final homeTotal = (json['atHomeTotalFee'] as num?)?.toDouble() ?? (baseFee + roundTrip);

    final shipCenter = (json['shippingToCenterFee'] as num?)?.toDouble() ?? 30000.0;
    final retReserve = (json['returnShippingReserveFee'] as num?)?.toDouble() ?? 30000.0;
    final centerTotal = (json['atCenterTotalFee'] as num?)?.toDouble() ?? (baseFee + shipCenter + retReserve);

    if (homeSplits.isEmpty) {
      homeSplits['SPLIT_50_50'] = homeTotal / 2;
      homeSplits['BUYER_PAYS'] = homeTotal;
      homeSplits['SELLER_PAYS'] = 0.0;
    }

    if (centerSplits.isEmpty) {
      centerSplits['SPLIT_50_50'] = centerTotal / 2;
      centerSplits['BUYER_PAYS'] = centerTotal;
      centerSplits['SELLER_PAYS'] = 0.0;
    }

    return InspectionQuoteModel(
      postId: json['postId']?.toString() ?? '',
      postTitle: json['postTitle']?.toString() ?? '',
      postPrice: (json['postPrice'] as num?)?.toDouble() ?? 0.0,
      baseInspectionFee: baseFee,
      travelDistanceKm: distKm,
      travelFeeOneWay: oneWay,
      travelFeeRoundTrip: roundTrip,
      atHomeTotalFee: homeTotal,
      appliedTiers: tiers,
      atHomeSplitOptions: homeSplits,
      shippingToCenterFee: shipCenter,
      returnShippingReserveFee: retReserve,
      atCenterTotalFee: centerTotal,
      atCenterSplitOptions: centerSplits,
    );
  }

  factory InspectionQuoteModel.fallback({
    required String postId,
    required double postPrice,
  }) {
    const baseFee = 100000.0;
    const homeTotal = 150000.0;
    const centerTotal = 160000.0;
    return InspectionQuoteModel(
      postId: postId,
      postTitle: 'Sản phẩm kiểm định',
      postPrice: postPrice,
      baseInspectionFee: baseFee,
      travelDistanceKm: 4.5,
      travelFeeOneWay: 25000.0,
      travelFeeRoundTrip: 50000.0,
      atHomeTotalFee: homeTotal,
      appliedTiers: [],
      atHomeSplitOptions: {
        'SPLIT_50_50': homeTotal / 2,
        'BUYER_PAYS': homeTotal,
        'SELLER_PAYS': 0.0,
      },
      shippingToCenterFee: 30000.0,
      returnShippingReserveFee: 30000.0,
      atCenterTotalFee: centerTotal,
      atCenterSplitOptions: {
        'SPLIT_50_50': centerTotal / 2,
        'BUYER_PAYS': centerTotal,
        'SELLER_PAYS': 0.0,
      },
    );
  }

  double getBuyerShare(InspectionOrderType orderType, InspectionFeePayer feePayer) {
    final map = orderType == InspectionOrderType.atHome ? atHomeSplitOptions : atCenterSplitOptions;
    if (feePayer == InspectionFeePayer.split5050) {
      return map['SPLIT_50_50'] ?? (getTotalFee(orderType) / 2);
    } else if (feePayer == InspectionFeePayer.buyerPays) {
      return map['BUYER_PAYS'] ?? getTotalFee(orderType);
    } else {
      return 0.0;
    }
  }

  double getTotalFee(InspectionOrderType orderType) {
    return orderType == InspectionOrderType.atHome ? atHomeTotalFee : atCenterTotalFee;
  }
}

class InspectionBuyRequestModel {
  final String postId;
  final InspectionOrderType orderType;
  final InspectionFeePayer feePayer;
  final bool buyerConsentZin;
  final DeliveryAddressModel buyerDeliveryAddress;
  final String? note;

  InspectionBuyRequestModel({
    required this.postId,
    required this.orderType,
    required this.feePayer,
    required this.buyerConsentZin,
    required this.buyerDeliveryAddress,
    this.note,
  });

  Map<String, dynamic> toJson() {
    return {
      'postId': postId,
      'orderType': orderType.code,
      'feePayer': feePayer.code,
      'buyerConsentZin': buyerConsentZin,
      'buyerConsentZinLoss': buyerConsentZin,
      'buyerLatitude': buyerDeliveryAddress.latitude,
      'buyerLongitude': buyerDeliveryAddress.longitude,
      'buyerDeliveryAddress': {
        'name': buyerDeliveryAddress.name,
        'recipientName': buyerDeliveryAddress.name,
        'phone': buyerDeliveryAddress.phone,
        'phoneNumber': buyerDeliveryAddress.phone,
        'address': buyerDeliveryAddress.address,
        'detailAddress': buyerDeliveryAddress.address,
        'province': 'TP. Hồ Chí Minh',
        'district': 'Thủ Đức',
        'ward': 'Linh Trung',
        'latitude': buyerDeliveryAddress.latitude,
        'longitude': buyerDeliveryAddress.longitude,
      },
      'buyerAddress': {
        'name': buyerDeliveryAddress.name,
        'recipientName': buyerDeliveryAddress.name,
        'phone': buyerDeliveryAddress.phone,
        'phoneNumber': buyerDeliveryAddress.phone,
        'address': buyerDeliveryAddress.address,
        'detailAddress': buyerDeliveryAddress.address,
        'province': 'TP. Hồ Chí Minh',
        'district': 'Thủ Đức',
        'ward': 'Linh Trung',
        'latitude': buyerDeliveryAddress.latitude,
        'longitude': buyerDeliveryAddress.longitude,
      },
      'note': note ?? '',
    };
  }
}

class InspectionOrderModel {
  final String id;
  final String postId;
  final String postTitle;
  final List<String> postImageUrls;
  final double postPrice;

  final String buyerId;
  final String buyerName;
  final String? buyerEmail;

  final String sellerId;
  final String sellerName;
  final String? sellerEmail;

  final String? inspectorId;
  final String? inspectorName;

  final InspectionOrderType orderType;
  final InspectionFeePayer feePayer;
  final String status;
  final String? note;

  final double inspectionFee;
  final double travelDistanceKm;
  final double travelFee;
  final double shippingFee;
  final double returnShippingReserveFee;

  final double buyerFeeShare;
  final double sellerFeeShare;

  final DateTime? paymentDeadline;
  final DateTime? buyerPaidAt;
  final DateTime? sellerPaidAt;

  final DateTime? appointmentScheduledAt;

  final String? checklistResultJson;
  final String? videoProofUrl;
  final String? unboxingVideoUrl;

  final bool buyerConsentZin;
  final bool sellerConsentZin;

  final DateTime? finalPaymentDeadline;
  final DateTime? finalPaymentPaidAt;
  final double? finalItemPrice;
  final double? finalShippingFee;

  final int? conditionScore;
  final String? conditionGrade;
  final String? tamperSealId;
  final String? barcode;

  final DateTime createdAt;

  InspectionOrderModel({
    required this.id,
    required this.postId,
    required this.postTitle,
    this.postImageUrls = const [],
    required this.postPrice,
    required this.buyerId,
    required this.buyerName,
    this.buyerEmail,
    required this.sellerId,
    required this.sellerName,
    this.sellerEmail,
    this.inspectorId,
    this.inspectorName,
    required this.orderType,
    required this.feePayer,
    required this.status,
    this.note,
    this.inspectionFee = 0.0,
    this.travelDistanceKm = 0.0,
    this.travelFee = 0.0,
    this.shippingFee = 0.0,
    this.returnShippingReserveFee = 0.0,
    this.buyerFeeShare = 0.0,
    this.sellerFeeShare = 0.0,
    this.paymentDeadline,
    this.buyerPaidAt,
    this.sellerPaidAt,
    this.appointmentScheduledAt,
    this.checklistResultJson,
    this.videoProofUrl,
    this.unboxingVideoUrl,
    this.buyerConsentZin = false,
    this.sellerConsentZin = false,
    this.finalPaymentDeadline,
    this.finalPaymentPaidAt,
    this.finalItemPrice,
    this.finalShippingFee,
    this.conditionScore,
    this.conditionGrade,
    this.tamperSealId,
    this.barcode,
    required this.createdAt,
  });

  factory InspectionOrderModel.fromJson(Map<String, dynamic> json) {
    DateTime? parseDate(dynamic v) {
      if (v == null) return null;
      try {
        return DateTime.parse(v.toString()).toLocal();
      } catch (_) {
        return null;
      }
    }

    final imgs = (json['postImageUrls'] as List<dynamic>?)
            ?.map((e) => e.toString())
            .toList() ??
        [];

    return InspectionOrderModel(
      id: json['id']?.toString() ?? '',
      postId: json['postId']?.toString() ?? '',
      postTitle: json['postTitle']?.toString() ?? 'Sản phẩm kiểm định',
      postImageUrls: imgs,
      postPrice: (json['postPrice'] as num?)?.toDouble() ?? 0.0,
      buyerId: json['buyerId']?.toString() ?? '',
      buyerName: json['buyerName']?.toString() ?? 'Người mua SecondLife',
      buyerEmail: json['buyerEmail']?.toString(),
      sellerId: json['sellerId']?.toString() ?? '',
      sellerName: json['sellerName']?.toString() ?? 'Người bán SecondLife',
      sellerEmail: json['sellerEmail']?.toString(),
      inspectorId: json['inspectorId']?.toString(),
      inspectorName: json['inspectorName']?.toString(),
      orderType: InspectionOrderType.fromCode(json['orderType']?.toString()),
      feePayer: InspectionFeePayer.fromCode(json['feePayer']?.toString()),
      status: json['status']?.toString() ?? 'WAITING_SELLER_APPROVAL',
      note: json['note']?.toString(),
      inspectionFee: (json['inspectionFee'] as num?)?.toDouble() ?? 0.0,
      travelDistanceKm: (json['travelDistanceKm'] as num?)?.toDouble() ?? 0.0,
      travelFee: (json['travelFee'] as num?)?.toDouble() ?? 0.0,
      shippingFee: (json['shippingFee'] as num?)?.toDouble() ?? 0.0,
      returnShippingReserveFee: (json['returnShippingReserveFee'] as num?)?.toDouble() ?? 0.0,
      buyerFeeShare: (json['buyerFeeShare'] as num?)?.toDouble() ?? 0.0,
      sellerFeeShare: (json['sellerFeeShare'] as num?)?.toDouble() ?? 0.0,
      paymentDeadline: parseDate(json['paymentDeadline']),
      buyerPaidAt: parseDate(json['buyerPaidAt']),
      sellerPaidAt: parseDate(json['sellerPaidAt']),
      appointmentScheduledAt: parseDate(json['appointmentScheduledAt']),
      checklistResultJson: json['checklistResultJson']?.toString(),
      videoProofUrl: json['videoProofUrl']?.toString(),
      unboxingVideoUrl: json['unboxingVideoUrl']?.toString(),
      buyerConsentZin: json['buyerConsentZin'] == true,
      sellerConsentZin: json['sellerConsentZin'] == true,
      finalPaymentDeadline: parseDate(json['finalPaymentDeadline']),
      finalPaymentPaidAt: parseDate(json['finalPaymentPaidAt']),
      finalItemPrice: (json['finalItemPrice'] as num?)?.toDouble(),
      finalShippingFee: (json['finalShippingFee'] as num?)?.toDouble(),
      conditionScore: json['conditionScore'] is int ? json['conditionScore'] : null,
      conditionGrade: json['conditionGrade']?.toString(),
      tamperSealId: json['tamperSealId']?.toString(),
      barcode: json['barcode']?.toString(),
      createdAt: parseDate(json['createdAt']) ?? DateTime.now(),
    );
  }

  bool get isWaitingFeePayment => status == 'WAITING_FEE_PAYMENT';
  bool get isWaitingSellerApproval => status == 'WAITING_SELLER_APPROVAL';
  bool get isPassed => status == 'PASSED';
  bool get isFailed => status == 'FAILED';
  bool get isInspecting => status == 'INSPECTING';
  bool get isScheduled => status == 'SCHEDULED' || status == 'CONFIRMED_PENDING_DISPATCH';
  bool get isCompleted => status == 'COMPLETED';

  bool get buyerNeedsToPayFee => isWaitingFeePayment && buyerPaidAt == null;
  bool get buyerNeedsFinalPayment => isPassed && finalPaymentPaidAt == null;

  String get statusLabel {
    switch (status) {
      case 'WAITING_SELLER_APPROVAL':
        return 'Chờ Người Bán Duyệt';
      case 'WAITING_FEE_PAYMENT':
        return 'Chờ Ký Quỹ Phí (6h)';
      case 'CONFIRMED_PENDING_DISPATCH':
        return 'Chờ Điều Phối KTV';
      case 'SCHEDULED':
        return 'Đã Lên Lịch Hẹn KTV';
      case 'SHIPPING_TO_CENTER':
        return 'Đang Chuyển Về Hub';
      case 'INSPECTING':
        return 'Đang Kiểm Định Máy';
      case 'PASSED':
        return 'Kiểm Định ĐẠT CHUẨN';
      case 'FAILED':
        return 'Kiểm Định KHÔNG ĐẠT';
      case 'DELIVERING_TO_BUYER':
        return 'Đang Giao Tới Bạn';
      case 'COMPLETED':
        return 'Hoàn Tất Đơn';
      case 'PAYMENT_EXPIRED':
      case 'CANCELLED':
        return 'Đơn Đã Hủy';
      default:
        return status;
    }
  }
}
