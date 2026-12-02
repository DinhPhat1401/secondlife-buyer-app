class NegotiationModel {
  final String id;
  final String postId;
  final String postTitle;
  final String? buyerId;
  final String buyerName;
  final String? sellerId;
  final String sellerName;
  final String? proposerId;
  final String? proposerRole;
  final String proposedByRole;
  final double offeredPrice;
  final double? originalPrice;
  final String status;
  final String? createdAt;
  final String? expiredAt;
  final String? productImageUrl;

  const NegotiationModel({
    required this.id,
    required this.postId,
    required this.postTitle,
    this.buyerId,
    this.buyerName = 'Người mua',
    this.sellerId,
    this.sellerName = 'Người bán',
    this.proposerId,
    this.proposerRole,
    this.proposedByRole = 'BUYER',
    required this.offeredPrice,
    this.originalPrice,
    required this.status,
    this.createdAt,
    this.expiredAt,
    this.productImageUrl,
  });

  bool get isPending => status.toUpperCase() == 'PENDING';
  bool get isAccepted => status.toUpperCase() == 'ACCEPTED';
  bool get isRejected => status.toUpperCase() == 'REJECTED';
  bool get isCancelled => status.toUpperCase() == 'CANCELLED';
  bool get isCompleted => status.toUpperCase() == 'COMPLETED';
  bool get isExpired => status.toUpperCase() == 'EXPIRED';

  bool get isSellerProposed =>
      proposedByRole.toUpperCase() == 'SELLER' ||
      proposerRole?.toLowerCase() == 'seller' ||
      id.startsWith('seller-offer-') ||
      id.startsWith('seller-sug-') ||
      (proposerId != null &&
          sellerId != null &&
          proposerId!.isNotEmpty &&
          sellerId!.isNotEmpty &&
          proposerId!.toLowerCase() == sellerId!.toLowerCase());

  DateTime? get expiredAtLocal {
    if (expiredAt == null || expiredAt!.trim().isEmpty) return null;
    return DateTime.tryParse(expiredAt!.trim())?.toLocal();
  }

  bool get isEffectivelyExpired =>
      isExpired ||
      (expiredAtLocal != null && DateTime.now().isAfter(expiredAtLocal!));

  static double? _parseDouble(dynamic raw) {
    if (raw is num) return raw.toDouble();
    if (raw is String) return double.tryParse(raw.trim());
    return null;
  }

  double? get discountPercentage {
    if (originalPrice != null && originalPrice! > 0) {
      final diff = originalPrice! - offeredPrice;
      if (diff > 0) {
        return (diff / originalPrice!) * 100;
      }
    }
    return null;
  }

  factory NegotiationModel.fromJson(Map<String, dynamic> json) {
    final rawProposedByRole = json['proposedByRole']?.toString().trim();
    return NegotiationModel(
      id: json['id']?.toString() ?? '',
      postId: json['postId']?.toString() ?? '',
      postTitle: json['postTitle']?.toString() ?? json['title']?.toString() ?? '',
      buyerId: json['buyerId']?.toString() ?? json['buyer']?['id']?.toString(),
      buyerName: json['buyerName']?.toString() ??
          json['buyer']?['fullName']?.toString() ??
          json['buyer']?['name']?.toString() ??
          '',
      sellerId: json['sellerId']?.toString() ?? json['seller']?['id']?.toString(),
      sellerName: json['sellerName']?.toString() ??
          json['seller']?['fullName']?.toString() ??
          json['seller']?['name']?.toString() ??
          '',
      proposerId: (json['proposerId'] ?? json['proposedBy'] ?? json['createdBy'])?.toString(),
      proposerRole: (json['proposerRole'] ?? json['senderRole'])?.toString(),
      proposedByRole: (rawProposedByRole != null && rawProposedByRole.isNotEmpty)
          ? rawProposedByRole.toUpperCase()
          : 'BUYER',
      offeredPrice: _parseDouble(json['offeredPrice']) ?? 0.0,
      originalPrice: _parseDouble(json['originalPrice'] ?? json['postPrice']),
      status: json['status']?.toString().toUpperCase() ?? 'PENDING',
      createdAt: json['createdAt']?.toString(),
      expiredAt: (json['expiredAt'] ?? json['expiresAt'])?.toString(),
      productImageUrl: json['productImageUrl']?.toString() ?? json['thumbnailUrl']?.toString(),
    );
  }

  NegotiationModel copyWith({
    String? id,
    String? postId,
    String? postTitle,
    String? buyerId,
    String? buyerName,
    String? sellerId,
    String? sellerName,
    String? proposerId,
    String? proposerRole,
    String? proposedByRole,
    double? offeredPrice,
    double? originalPrice,
    String? status,
    String? createdAt,
    String? expiredAt,
    String? productImageUrl,
  }) {
    return NegotiationModel(
      id: id ?? this.id,
      postId: postId ?? this.postId,
      postTitle: postTitle ?? this.postTitle,
      buyerId: buyerId ?? this.buyerId,
      buyerName: buyerName ?? this.buyerName,
      sellerId: sellerId ?? this.sellerId,
      sellerName: sellerName ?? this.sellerName,
      proposerId: proposerId ?? this.proposerId,
      proposerRole: proposerRole ?? this.proposerRole,
      proposedByRole: proposedByRole ?? this.proposedByRole,
      offeredPrice: offeredPrice ?? this.offeredPrice,
      originalPrice: originalPrice ?? this.originalPrice,
      status: status ?? this.status,
      createdAt: createdAt ?? this.createdAt,
      expiredAt: expiredAt ?? this.expiredAt,
      productImageUrl: productImageUrl ?? this.productImageUrl,
    );
  }
}
