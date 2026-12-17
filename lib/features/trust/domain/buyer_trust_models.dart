class BuyerTrustStatusModel {
  final String userId;
  final int trustScore;
  final String riskLevel;
  final bool fraudFlagged;
  final bool cooldownActive;
  final DateTime? cooldownUntil;
  final String? cooldownReason;
  final int violationsLast24h;
  final int activePendingBankTransferOrders;
  final int maxPendingBankTransferOrders;
  final int activeUnpaidInspectionRequests;
  final int maxUnpaidInspectionRequests;
  final int activeUnpaidAcceptedNegotiations;
  final int maxUnpaidAcceptedNegotiations;

  const BuyerTrustStatusModel({
    required this.userId,
    required this.trustScore,
    required this.riskLevel,
    required this.fraudFlagged,
    required this.cooldownActive,
    this.cooldownUntil,
    this.cooldownReason,
    required this.violationsLast24h,
    required this.activePendingBankTransferOrders,
    required this.maxPendingBankTransferOrders,
    required this.activeUnpaidInspectionRequests,
    required this.maxUnpaidInspectionRequests,
    required this.activeUnpaidAcceptedNegotiations,
    required this.maxUnpaidAcceptedNegotiations,
  });

  bool get isVietQrBlocked =>
      cooldownActive ||
      activePendingBankTransferOrders >= maxPendingBankTransferOrders;

  String get riskLevelLabel {
    switch (riskLevel.toUpperCase()) {
      case 'HIGH_RISK':
        return 'Rủi ro cao';
      case 'WATCH':
        return 'Cần theo dõi';
      default:
        return 'Bình thường';
    }
  }

  String get vietQrBlockReason {
    if (cooldownActive) {
      return 'Tài khoản đang trong thời gian hạn chế tạm thời. Vui lòng thanh toán bằng Ví SecondLife.';
    }
    if (activePendingBankTransferOrders >= maxPendingBankTransferOrders) {
      return 'Bạn đã đạt giới hạn $activePendingBankTransferOrders/$maxPendingBankTransferOrders đơn VietQR chờ thanh toán. Vui lòng thanh toán bằng Ví hoặc hoàn tất/hủy đơn cũ.';
    }
    return '';
  }

  factory BuyerTrustStatusModel.fromJson(Map<String, dynamic> json) {
    int readInt(String key, int fallback) {
      final raw = json[key];
      if (raw is num) return raw.toInt();
      if (raw is String) return int.tryParse(raw) ?? fallback;
      return fallback;
    }

    DateTime? parseDate(dynamic raw) {
      if (raw == null) return null;
      final str = raw.toString().trim();
      if (str.isEmpty) return null;
      return DateTime.tryParse(str);
    }

    return BuyerTrustStatusModel(
      userId: (json['userId'] ?? '').toString(),
      trustScore: readInt('trustScore', 100),
      riskLevel: (json['riskLevel'] ?? 'NORMAL').toString(),
      fraudFlagged: json['fraudFlagged'] == true,
      cooldownActive: json['cooldownActive'] == true,
      cooldownUntil: parseDate(json['cooldownUntil']),
      cooldownReason: json['cooldownReason']?.toString(),
      violationsLast24h: readInt('violationsLast24h', 0),
      activePendingBankTransferOrders:
          readInt('activePendingBankTransferOrders', 0),
      maxPendingBankTransferOrders: readInt('maxPendingBankTransferOrders', 2),
      activeUnpaidInspectionRequests:
          readInt('activeUnpaidInspectionRequests', 0),
      maxUnpaidInspectionRequests: readInt('maxUnpaidInspectionRequests', 3),
      activeUnpaidAcceptedNegotiations:
          readInt('activeUnpaidAcceptedNegotiations', 0),
      maxUnpaidAcceptedNegotiations:
          readInt('maxUnpaidAcceptedNegotiations', 3),
    );
  }
}
