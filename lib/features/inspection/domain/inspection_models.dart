import 'dart:convert';
import '../../checkout/domain/checkout_models.dart';

enum InspectionOrderType {
  atHome('AT_HOME', 'Kỹ thuật viên đến tận nhà'),
  atCenter('AT_CENTER', 'Kiểm định tại Trung tâm kiểm định SecondLife');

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

class InspectionProposalContextModel {
  final String postId;
  final int otherPendingProposalsCount;
  final int buyerActiveInspectionCount;
  final int maxActiveBuyerInspectionRequests;
  final bool buyerAlreadyProposedOnPost;
  final bool inspectionSupported;
  final String? itemName;

  const InspectionProposalContextModel({
    required this.postId,
    required this.otherPendingProposalsCount,
    required this.buyerActiveInspectionCount,
    required this.maxActiveBuyerInspectionRequests,
    required this.buyerAlreadyProposedOnPost,
    required this.inspectionSupported,
    this.itemName,
  });

  factory InspectionProposalContextModel.fromJson(Map<String, dynamic> json) {
    int readInt(String key, int fallback) {
      final raw = json[key];
      if (raw is num) return raw.toInt();
      if (raw is String) return int.tryParse(raw) ?? fallback;
      return fallback;
    }

    return InspectionProposalContextModel(
      postId: (json['postId'] ?? '').toString(),
      otherPendingProposalsCount: readInt('otherPendingProposalsCount', 0),
      buyerActiveInspectionCount: readInt('buyerActiveInspectionCount', 0),
      maxActiveBuyerInspectionRequests:
          readInt('maxActiveBuyerInspectionRequests', 0),
      buyerAlreadyProposedOnPost: json['buyerAlreadyProposedOnPost'] == true,
      inspectionSupported: json['inspectionSupported'] != false,
      itemName: json['itemName']?.toString(),
    );
  }
}

class InspectionCenterModel {
  final String id;
  final String name;
  final String? city;
  final String? address;
  final String? phone;
  final double? latitude;
  final double? longitude;
  final bool shippingAddressConfigured;

  const InspectionCenterModel({
    required this.id,
    required this.name,
    this.city,
    this.address,
    this.phone,
    this.latitude,
    this.longitude,
    this.shippingAddressConfigured = true,
  });

  String get displayName {
    final actualCity = city?.trim();
    if (actualCity == null || actualCity.isEmpty) return name;
    final locationSuffix = RegExp(
      r'\s*(?:thành phố\s+)?(?:hà nội|hồ chí minh|tp\.?\s*hcm|hcm|đà nẵng)\s*$',
      caseSensitive: false,
    );
    return name.replaceFirst(locationSuffix, '').trim();
  }

  factory InspectionCenterModel.fromJson(Map<String, dynamic> json) {
    final address = json['address']?.toString();
    final city = json['city']?.toString().trim();
    return InspectionCenterModel(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? 'Trung Tâm Kiểm Định SecondLife',
      city: city?.isNotEmpty == true ? city : _cityFromAddress(address),
      address: address,
      phone: json['phone']?.toString(),
      latitude: (json['latitude'] as num?)?.toDouble(),
      longitude: (json['longitude'] as num?)?.toDouble(),
      shippingAddressConfigured:
          json['shippingAddressConfigured'] as bool? ?? true,
    );
  }

  static String? _cityFromAddress(String? address) {
    if (address == null || address.trim().isEmpty) return null;
    final parts = address.split(',').map((part) => part.trim()).toList();
    final lastPart = parts.isEmpty ? '' : parts.last;
    if (lastPart.toLowerCase().contains('hà nội')) return 'Hà Nội';
    if (lastPart.toLowerCase().contains('hồ chí minh') ||
        lastPart.toLowerCase().contains('hcm')) {
      return 'Hồ Chí Minh';
    }
    if (lastPart.toLowerCase().contains('đà nẵng')) return 'Đà Nẵng';
    return lastPart.isEmpty ? null : lastPart;
  }
}

class ChecklistResultItemModel {
  final String id;
  final String title;
  final bool? isPassed;
  final String? note;

  const ChecklistResultItemModel({
    required this.id,
    required this.title,
    this.isPassed,
    this.note,
  });

  factory ChecklistResultItemModel.fromJson(Map<String, dynamic> json) {
    final passedVal = json['isPassed'] ?? json['passed'];
    return ChecklistResultItemModel(
      id: (json['id'] ?? json['itemId'] ?? '').toString(),
      title:
          (json['title'] ??
                  json['itemTitle'] ??
                  json['name'] ??
                  'Hạng mục kiểm định')
              .toString(),
      isPassed: passedVal is bool ? passedVal : null,
      note: (json['note'] ?? json['inspectorNote'])?.toString(),
    );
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

  // Optional IDs from config/shippingQuote
  final String? centerId;
  final String? expectedFeeProposalId;
  final String? expectedChecklistTemplateId;
  final String? inspectionShippingQuoteId;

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
    this.centerId,
    this.expectedFeeProposalId,
    this.expectedChecklistTemplateId,
    this.inspectionShippingQuoteId,
  });

  factory InspectionQuoteModel.fromJson(Map<String, dynamic> json) {
    List<InspectionTravelTierModel> tiers = [];
    if (json['appliedTiers'] is List) {
      tiers = (json['appliedTiers'] as List)
          .map(
            (e) =>
                InspectionTravelTierModel.fromJson(e as Map<String, dynamic>),
          )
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

    final rawBaseFee = json['baseInspectionFee'] ?? json['baseFee'];
    if (rawBaseFee is! num) {
      throw const FormatException(
        'Báo giá kiểm định không có phí cơ sở từ máy chủ.',
      );
    }
    final rawHomeTotal = json['atHomeTotalFee'];
    if (rawHomeTotal is! num) {
      throw const FormatException(
        'Báo giá kiểm định không có tổng phí tại nhà từ máy chủ.',
      );
    }
    final baseFee = rawBaseFee.toDouble();
    final distKm = (json['travelDistanceKm'] as num?)?.toDouble() ?? 0.0;
    final oneWay = (json['travelFeeOneWay'] as num?)?.toDouble() ?? 0.0;
    final roundTrip = (json['travelFeeRoundTrip'] as num?)?.toDouble() ?? 0.0;
    final homeTotal = rawHomeTotal.toDouble();

    final shipCenter = (json['shippingToCenterFee'] as num?)?.toDouble() ?? 0.0;
    final retReserve =
        (json['returnShippingReserveFee'] as num?)?.toDouble() ?? 0.0;
    final centerTotal = (json['atCenterTotalFee'] as num?)?.toDouble() ?? 0.0;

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

    String? centerIdVal;
    String? feePropId;
    String? checkTplId;
    String? shipQuoteId;

    if (json['inspectionConfiguration'] is Map) {
      final cfg = json['inspectionConfiguration'] as Map;
      centerIdVal = cfg['inspectionCenterId']?.toString();
      feePropId = cfg['feeProposalId']?.toString();
      checkTplId = cfg['checklistTemplateId']?.toString();
    }
    if (json['shippingQuote'] is Map) {
      final sq = json['shippingQuote'] as Map;
      shipQuoteId = sq['id']?.toString() ?? sq['quoteId']?.toString();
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
      centerId: centerIdVal,
      expectedFeeProposalId: feePropId,
      expectedChecklistTemplateId: checkTplId,
      inspectionShippingQuoteId: shipQuoteId,
    );
  }

  double getBuyerShare(
    InspectionOrderType orderType,
    InspectionFeePayer feePayer,
  ) {
    final map = orderType == InspectionOrderType.atHome
        ? atHomeSplitOptions
        : atCenterSplitOptions;
    if (feePayer == InspectionFeePayer.split5050) {
      return map['SPLIT_50_50'] ?? (getTotalFee(orderType) / 2);
    } else if (feePayer == InspectionFeePayer.buyerPays) {
      return map['BUYER_PAYS'] ?? getTotalFee(orderType);
    } else {
      return 0.0;
    }
  }

  double getSellerShare(
    InspectionOrderType orderType,
    InspectionFeePayer feePayer,
  ) {
    final map = orderType == InspectionOrderType.atHome
        ? atHomeSplitOptions
        : atCenterSplitOptions;
    if (feePayer == InspectionFeePayer.split5050) {
      return map['SPLIT_50_50'] ?? (getTotalFee(orderType) / 2);
    } else if (feePayer == InspectionFeePayer.sellerPays) {
      return map['SELLER_PAYS'] ?? getTotalFee(orderType);
    } else {
      return 0.0;
    }
  }

  double getTotalFee(InspectionOrderType orderType) {
    return orderType == InspectionOrderType.atHome
        ? atHomeTotalFee
        : atCenterTotalFee;
  }

  bool get isQuoteValidForAtHome => baseInspectionFee > 0 && atHomeTotalFee > 0;

  bool get isQuoteValidForAtCenter =>
      inspectionShippingQuoteId?.isNotEmpty == true &&
      shippingToCenterFee > 0 &&
      atCenterTotalFee > 0;
}

class InspectionBuyRequestModel {
  final String postId;
  final InspectionOrderType orderType;
  final InspectionFeePayer feePayer;
  final int? buyerFeePercent;
  final bool buyerConsentZin;
  final DeliveryAddressModel buyerDeliveryAddress;
  final String? note;
  final String? negotiationId;
  final String? inspectionCenterId;
  final String? expectedFeeProposalId;
  final String? expectedChecklistTemplateId;
  final String? inspectionShippingQuoteId;

  InspectionBuyRequestModel({
    required this.postId,
    required this.orderType,
    required this.feePayer,
    this.buyerFeePercent,
    required this.buyerConsentZin,
    required this.buyerDeliveryAddress,
    this.note,
    this.negotiationId,
    this.inspectionCenterId,
    this.expectedFeeProposalId,
    this.expectedChecklistTemplateId,
    this.inspectionShippingQuoteId,
  });

  InspectionBuyRequestModel copyWith({
    InspectionFeePayer? feePayer,
    int? buyerFeePercent,
  }) {
    return InspectionBuyRequestModel(
      postId: postId,
      orderType: orderType,
      feePayer: feePayer ?? this.feePayer,
      buyerFeePercent: buyerFeePercent ?? this.buyerFeePercent,
      buyerConsentZin: buyerConsentZin,
      buyerDeliveryAddress: buyerDeliveryAddress,
      note: note,
      negotiationId: negotiationId,
      inspectionCenterId: inspectionCenterId,
      expectedFeeProposalId: expectedFeeProposalId,
      expectedChecklistTemplateId: expectedChecklistTemplateId,
      inspectionShippingQuoteId: inspectionShippingQuoteId,
    );
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{
      'postId': postId,
      'orderType': orderType.code,
      'feePayer': feePayer.code,
      if (buyerFeePercent != null) 'buyerFeePercent': buyerFeePercent,
      'buyerConsentZin': buyerConsentZin,
      'buyerLatitude': buyerDeliveryAddress.latitude,
      'buyerLongitude': buyerDeliveryAddress.longitude,
      'buyerDeliveryAddress': {
        'name': buyerDeliveryAddress.name,
        'phone': buyerDeliveryAddress.phone,
        'address': buyerDeliveryAddress.address,
        'latitude': buyerDeliveryAddress.latitude,
        'longitude': buyerDeliveryAddress.longitude,
      },
    };

    if (note != null && note!.trim().isNotEmpty) {
      map['note'] = note!.trim();
    }
    if (negotiationId != null && negotiationId!.isNotEmpty) {
      map['negotiationId'] = negotiationId;
    }
    if (orderType == InspectionOrderType.atCenter &&
        inspectionCenterId != null &&
        inspectionCenterId!.isNotEmpty) {
      map['inspectionCenterId'] = inspectionCenterId;
    }
    if (expectedFeeProposalId != null && expectedFeeProposalId!.isNotEmpty) {
      map['expectedFeeProposalId'] = expectedFeeProposalId;
    }
    if (expectedChecklistTemplateId != null &&
        expectedChecklistTemplateId!.isNotEmpty) {
      map['expectedChecklistTemplateId'] = expectedChecklistTemplateId;
    }
    if (inspectionShippingQuoteId != null &&
        inspectionShippingQuoteId!.isNotEmpty) {
      map['inspectionShippingQuoteId'] = inspectionShippingQuoteId;
    }

    return map;
  }
}

class InspectionProposalDraft {
  final InspectionBuyRequestModel request;
  final InspectionQuoteModel quote;
  final String? centerName;

  const InspectionProposalDraft({
    required this.request,
    required this.quote,
    this.centerName,
  });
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
  final String? buyerPhone;
  final String? buyerAddress;

  final String sellerId;
  final String sellerName;
  final String? sellerEmail;
  final String? sellerPhone;
  final String? sellerAddress;

  final String? inspectorId;
  final String? inspectorName;

  final InspectionOrderType orderType;
  final InspectionFeePayer feePayer;
  final int? buyerFeePercent;
  final int? previousBuyerFeePercent;
  final String? inspectionScope;
  final String status;
  final String? customerStatus;
  final String? note;

  final double inspectionFee;
  final double travelDistanceKm;
  final double travelFee;
  final double shippingFee;
  final double returnShippingReserveFee;
  final double? returnTopUpCollected;

  final double buyerFeeShare;
  final double sellerFeeShare;
  final double buyerCommitmentDeposit;
  final double initialDepositPaid;

  final DateTime? paymentDeadline;
  final DateTime? buyerPaidAt;
  final DateTime? sellerPaidAt;
  final DateTime? feeSettledAt;

  final DateTime? appointmentScheduledAt;
  final String? appointmentShift;
  final String? appointmentStatus;
  final String? appointmentNote;
  final DateTime? counterScheduledAt;
  final String? counterShift;
  final String? counterNote;
  final String? appointmentRejectionReason;
  final DateTime? homeCheckedInAt;

  final String? checklistResultJson;
  final List<ChecklistResultItemModel> checklistResults;
  final String? videoProofUrl;
  final String? unboxingVideoUrl;
  final List<String> evidencePhotoUrls;

  final bool buyerConsentZin;
  final bool sellerConsentZin;

  final DateTime? finalPaymentDeadline;
  final DateTime? finalPaymentPaidAt;
  final double? finalItemPrice;
  final double? finalShippingFee;
  final DeliveryAddressModel? buyerDeliveryAddress;

  final int? conditionScore;
  final String? conditionGrade;
  final String? tamperSealId;
  final String? barcode;

  final DateTime? appealDeadline;
  final String? appealStatus;
  final String? appealReason;

  final String? inspectionCenterId;
  final String? inspectionCenterName;
  final String? inspectionCenterAddress;
  final String? inspectionCenterPhone;

  final String? linkedOrderId;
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
    this.buyerPhone,
    this.buyerAddress,
    required this.sellerId,
    required this.sellerName,
    this.sellerEmail,
    this.sellerPhone,
    this.sellerAddress,
    this.inspectorId,
    this.inspectorName,
    required this.orderType,
    required this.feePayer,
    this.buyerFeePercent,
    this.previousBuyerFeePercent,
    this.inspectionScope,
    required this.status,
    this.customerStatus,
    this.note,
    this.inspectionFee = 0.0,
    this.travelDistanceKm = 0.0,
    this.travelFee = 0.0,
    this.shippingFee = 0.0,
    this.returnShippingReserveFee = 0.0,
    this.returnTopUpCollected,
    this.buyerFeeShare = 0.0,
    this.sellerFeeShare = 0.0,
    this.buyerCommitmentDeposit = 0.0,
    this.initialDepositPaid = 0.0,
    this.paymentDeadline,
    this.buyerPaidAt,
    this.sellerPaidAt,
    this.feeSettledAt,
    this.appointmentScheduledAt,
    this.appointmentShift,
    this.appointmentStatus,
    this.appointmentNote,
    this.counterScheduledAt,
    this.counterShift,
    this.counterNote,
    this.appointmentRejectionReason,
    this.homeCheckedInAt,
    this.checklistResultJson,
    this.checklistResults = const [],
    this.videoProofUrl,
    this.unboxingVideoUrl,
    this.evidencePhotoUrls = const [],
    this.buyerConsentZin = false,
    this.sellerConsentZin = false,
    this.finalPaymentDeadline,
    this.finalPaymentPaidAt,
    this.finalItemPrice,
    this.finalShippingFee,
    this.buyerDeliveryAddress,
    this.conditionScore,
    this.conditionGrade,
    this.tamperSealId,
    this.barcode,
    this.appealDeadline,
    this.appealStatus,
    this.appealReason,
    this.inspectionCenterId,
    this.inspectionCenterName,
    this.inspectionCenterAddress,
    this.inspectionCenterPhone,
    this.linkedOrderId,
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

    final imgs =
        (json['postImageUrls'] as List<dynamic>?)
            ?.map((e) => e.toString())
            .toList() ??
        [];

    List<String> photos = [];
    if (json['evidencePhotoUrls'] is List) {
      photos = (json['evidencePhotoUrls'] as List)
          .map((e) => e.toString())
          .toList();
    }
    final noteStr = json['note']?.toString();
    if (photos.isEmpty && noteStr != null && noteStr.contains('[Photos: [')) {
      final match = RegExp(r'\[Photos: \[(.*?)\]\]').firstMatch(noteStr);
      if (match != null && match.group(1) != null) {
        photos = match
            .group(1)!
            .split(',')
            .map((s) => s.trim())
            .where((s) => s.isNotEmpty)
            .toList();
      }
    }

    List<ChecklistResultItemModel> parsedChecklist = [];
    final rawChecklist = json['checklistResultJson'];
    if (rawChecklist != null) {
      try {
        final decoded = rawChecklist is String
            ? jsonDecode(rawChecklist)
            : rawChecklist;
        if (decoded is List) {
          parsedChecklist = decoded
              .whereType<Map<String, dynamic>>()
              .map(ChecklistResultItemModel.fromJson)
              .toList();
        }
      } catch (_) {}
    }

    return InspectionOrderModel(
      id: json['id']?.toString() ?? '',
      postId: json['postId']?.toString() ?? '',
      postTitle: json['postTitle']?.toString() ?? '',
      postImageUrls: imgs,
      postPrice: (json['postPrice'] as num?)?.toDouble() ?? 0.0,
      buyerId: json['buyerId']?.toString() ?? '',
      buyerName: json['buyerName']?.toString() ?? '',
      buyerEmail: json['buyerEmail']?.toString(),
      buyerPhone: json['buyerPhone']?.toString(),
      buyerAddress: json['buyerAddress']?.toString(),
      sellerId: json['sellerId']?.toString() ?? '',
      sellerName: json['sellerName']?.toString() ?? '',
      sellerEmail: json['sellerEmail']?.toString(),
      sellerPhone: json['sellerPhone']?.toString(),
      sellerAddress: json['sellerAddress']?.toString(),
      inspectorId: json['inspectorId']?.toString(),
      inspectorName: json['inspectorName']?.toString(),
      orderType: InspectionOrderType.fromCode(json['orderType']?.toString()),
      feePayer: InspectionFeePayer.fromCode(json['feePayer']?.toString()),
      buyerFeePercent: (json['buyerFeePercent'] as num?)?.toInt(),
      previousBuyerFeePercent: (json['previousBuyerFeePercent'] as num?)
          ?.toInt(),
      inspectionScope: json['inspectionScope']?.toString(),
      status: json['status']?.toString() ?? 'WAITING_SELLER_APPROVAL',
      customerStatus: json['customerStatus']?.toString(),
      note: noteStr,
      inspectionFee: (json['inspectionFee'] as num?)?.toDouble() ?? 0.0,
      travelDistanceKm: (json['travelDistanceKm'] as num?)?.toDouble() ?? 0.0,
      travelFee: (json['travelFee'] as num?)?.toDouble() ?? 0.0,
      shippingFee: (json['shippingFee'] as num?)?.toDouble() ?? 0.0,
      returnShippingReserveFee:
          (json['returnShippingReserveFee'] as num?)?.toDouble() ?? 0.0,
      returnTopUpCollected: (json['returnTopUpCollected'] as num?)?.toDouble(),
      buyerFeeShare: (json['buyerFeeShare'] as num?)?.toDouble() ?? 0.0,
      sellerFeeShare: (json['sellerFeeShare'] as num?)?.toDouble() ?? 0.0,
      buyerCommitmentDeposit:
          (json['buyerCommitmentDeposit'] as num?)?.toDouble() ?? 0.0,
      initialDepositPaid:
          (json['initialDepositPaid'] as num?)?.toDouble() ?? 0.0,
      paymentDeadline: parseDate(json['paymentDeadline']),
      buyerPaidAt: parseDate(json['buyerPaidAt']),
      sellerPaidAt: parseDate(json['sellerPaidAt']),
      feeSettledAt: parseDate(json['feeSettledAt']),
      appointmentScheduledAt: parseDate(json['appointmentScheduledAt']),
      appointmentShift: json['appointmentShift']?.toString(),
      appointmentStatus: json['appointmentStatus']?.toString(),
      appointmentNote: json['appointmentNote']?.toString(),
      counterScheduledAt: parseDate(json['counterScheduledAt']),
      counterShift: json['counterShift']?.toString(),
      counterNote: json['counterNote']?.toString(),
      appointmentRejectionReason: json['appointmentRejectionReason']
          ?.toString(),
      homeCheckedInAt: parseDate(json['homeCheckedInAt']),
      checklistResultJson: json['checklistResultJson']?.toString(),
      checklistResults: parsedChecklist,
      videoProofUrl: json['videoProofUrl']?.toString(),
      unboxingVideoUrl: json['unboxingVideoUrl']?.toString(),
      evidencePhotoUrls: photos,
      buyerConsentZin: json['buyerConsentZin'] == true,
      sellerConsentZin: json['sellerConsentZin'] == true,
      finalPaymentDeadline: parseDate(json['finalPaymentDeadline']),
      finalPaymentPaidAt: parseDate(json['finalPaymentPaidAt']),
      finalItemPrice: (json['finalItemPrice'] as num?)?.toDouble(),
      finalShippingFee: (json['finalShippingFee'] as num?)?.toDouble(),
      buyerDeliveryAddress: json['buyerDeliveryAddress'] is Map<String, dynamic>
          ? DeliveryAddressModel.fromJson(
              json['buyerDeliveryAddress'] as Map<String, dynamic>,
            )
          : null,
      conditionScore: json['conditionScore'] is int
          ? json['conditionScore']
          : null,
      conditionGrade: json['conditionGrade']?.toString(),
      tamperSealId: json['tamperSealId']?.toString(),
      barcode: json['barcode']?.toString(),
      appealDeadline: parseDate(json['appealDeadline']),
      appealStatus: json['appealStatus']?.toString(),
      appealReason: json['appealReason']?.toString(),
      inspectionCenterId: json['inspectionCenterId']?.toString(),
      inspectionCenterName: json['inspectionCenterName']?.toString(),
      inspectionCenterAddress: json['inspectionCenterAddress']?.toString(),
      inspectionCenterPhone: json['inspectionCenterPhone']?.toString(),
      linkedOrderId: json['linkedOrderId']?.toString(),
      createdAt: parseDate(json['createdAt']) ?? DateTime.now(),
    );
  }

  bool get isWaitingFeePayment => status == 'WAITING_FEE_PAYMENT';
  bool get isWaitingSellerApproval => status == 'WAITING_SELLER_APPROVAL';
  bool get isWaitingBuyerApproval => status == 'WAITING_BUYER_APPROVAL';
  bool get isPassed => status == 'PASSED';
  bool get isFailed => status == 'FAILED';
  bool get isInspecting => status == 'INSPECTING';
  bool get isScheduled =>
      status == 'SCHEDULED' || status == 'CONFIRMED_PENDING_DISPATCH';
  bool get isCompleted => status == 'COMPLETED';
  bool get isCancelled => status == 'CANCELLED' || status == 'PAYMENT_EXPIRED';

  bool get isAtHome => orderType == InspectionOrderType.atHome;
  bool get isAtCenter => orderType == InspectionOrderType.atCenter;
  bool get isPreListing => inspectionScope?.toUpperCase() == 'PRE_LISTING';

  String get feeSplitLabel {
    if (buyerFeePercent != null) {
      final sellerPct = 100 - buyerFeePercent!;
      return 'Người mua $buyerFeePercent% / Người bán $sellerPct%';
    }
    return feePayer.label;
  }

  bool get buyerNeedsToPayFee => isWaitingFeePayment && buyerPaidAt == null;
  bool get buyerNeedsFinalPayment => isPassed && finalPaymentPaidAt == null;

  bool get isBuyerRejectedOrExpired {
    final cs = (customerStatus ?? '').toUpperCase();
    if (cs.contains('REJECT') || cs.contains('EXPIRED')) return true;
    if (isPassed &&
        finalPaymentPaidAt == null &&
        finalPaymentDeadline != null &&
        finalPaymentDeadline!.isBefore(DateTime.now())) {
      return true;
    }
    return false;
  }

  bool get shouldCheckReturnFee =>
      isAtCenter &&
      id.isNotEmpty &&
      (isFailed ||
          isCancelled ||
          isBuyerRejectedOrExpired ||
          feeSettledAt != null);

  String get statusLabel {
    switch (status.trim().toUpperCase()) {
      case 'WAITING_SELLER_APPROVAL':
        return 'Chờ Người Bán Duyệt';
      case 'WAITING_BUYER_APPROVAL':
        return 'Chờ Bạn Phản Hồi Đề Xuất';
      case 'WAITING_FEE_PAYMENT':
        return 'Chờ Ký Quỹ Phí (12h)';
      case 'CONFIRMED_PENDING_DISPATCH':
        return isAtHome
            ? 'Chờ Điều Phối Kỹ Thuật Viên'
            : 'Chờ Giao Trung Tâm Kiểm Định';
      case 'SCHEDULED':
        return isAtHome
            ? 'Đã Lên Lịch Hẹn Kỹ Thuật Viên'
            : 'Trung Tâm Kiểm Định Đã Tiếp Nhận';
      case 'SHIPPING_TO_CENTER':
        return 'Đang Chuyển Về Trung Tâm Kiểm Định';
      case 'RECEIVED_AT_CENTER':
      case 'ARRIVED_AT_CENTER':
        return 'Trung Tâm Kiểm Định Đã Nhận Hàng';
      case 'DISPATCHING':
      case 'ASSIGNED':
        return 'Đã Phân Công Kỹ Thuật Viên';
      case 'INSPECTING':
        return 'Đang Kiểm Định Máy';
      case 'PASSED':
        return 'Kiểm Định ĐẠT CHUẨN';
      case 'PENDING_FINAL_PAYMENT':
      case 'AWAITING_FINAL_PAYMENT':
        return 'Chờ Thanh Toán Cuối';
      case 'FAILED':
        return 'Kiểm Định KHÔNG ĐẠT';
      case 'APPEALED':
      case 'UNDER_APPEAL':
        return 'Đang Khiếu Nại Kết Quả';
      case 'DELIVERING_TO_BUYER':
        return 'Đang Giao Tới Bạn';
      case 'RETURNING_TO_SELLER':
        return 'Đang Hoàn Về Người Bán';
      case 'RETURNED_TO_SELLER':
      case 'RETURNED':
        return 'Đã Hoàn Về Người Bán';
      case 'RETURN_SHIPPING_PAYMENT_PENDING':
        return 'Chờ Thanh Toán Cước Hoàn';
      case 'BUYER_REJECTED':
      case 'REJECTED_BY_BUYER':
        return 'Bạn Đã Từ Chối Mua';
      case 'SELLER_REJECTED':
      case 'REJECTED_BY_SELLER':
        return 'Người Bán Từ Chối';
      case 'COMPLETED':
        return 'Hoàn Tất Đơn';
      case 'REFUNDED':
        return 'Đã Hoàn Tiền';
      case 'EXPIRED':
      case 'FINAL_PAYMENT_EXPIRED':
      case 'PAYMENT_EXPIRED':
        return 'Hết Hạn Thanh Toán';
      case 'CANCELLED':
      case 'CANCELED':
        return 'Đơn Đã Hủy';
      case 'PENDING':
        return 'Chờ Xử Lý';
      default:
        return 'Đang Xử Lý Kiểm Định';
    }
  }
}

class InspectionReturnFeeShareModel {
  final int percent;
  final double collected;
  final double outstanding;

  const InspectionReturnFeeShareModel({
    required this.percent,
    required this.collected,
    required this.outstanding,
  });

  factory InspectionReturnFeeShareModel.fromJson(Map<String, dynamic> json) {
    return InspectionReturnFeeShareModel(
      percent: (json['percent'] as num?)?.toInt() ?? 0,
      collected: (json['collected'] as num?)?.toDouble() ?? 0.0,
      outstanding: (json['outstanding'] as num?)?.toDouble() ?? 0.0,
    );
  }
}

class InspectionReturnFeeModel {
  final double? reserveFee;
  final double? quotedFee;
  final double? actualFee;
  final double? returnTopUpCollected;
  final InspectionReturnFeeShareModel buyer;
  final InspectionReturnFeeShareModel seller;

  const InspectionReturnFeeModel({
    this.reserveFee,
    this.quotedFee,
    this.actualFee,
    this.returnTopUpCollected,
    required this.buyer,
    required this.seller,
  });

  bool get hasAnyAdjustment =>
      quotedFee != null ||
      actualFee != null ||
      (returnTopUpCollected != null && returnTopUpCollected! > 0) ||
      buyer.collected > 0 ||
      buyer.outstanding > 0 ||
      seller.collected > 0 ||
      seller.outstanding > 0;

  static InspectionReturnFeeModel? tryFromJson(dynamic raw) {
    if (raw is! Map) return null;
    final map = Map<String, dynamic>.from(raw);
    final payload = map['data'] is Map
        ? Map<String, dynamic>.from(map['data'] as Map)
        : map;
    final buyerRaw = payload['buyer'];
    final sellerRaw = payload['seller'];
    if (buyerRaw is! Map || sellerRaw is! Map) return null;
    return InspectionReturnFeeModel(
      reserveFee: (payload['reserveFee'] as num?)?.toDouble(),
      quotedFee: (payload['quotedFee'] as num?)?.toDouble(),
      actualFee: (payload['actualFee'] as num?)?.toDouble(),
      returnTopUpCollected:
          (payload['returnTopUpCollected'] as num?)?.toDouble(),
      buyer: InspectionReturnFeeShareModel.fromJson(
        Map<String, dynamic>.from(buyerRaw),
      ),
      seller: InspectionReturnFeeShareModel.fromJson(
        Map<String, dynamic>.from(sellerRaw),
      ),
    );
  }
}
