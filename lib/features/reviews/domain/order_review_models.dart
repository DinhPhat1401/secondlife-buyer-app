class OrderReviewModel {
  final String id;
  final String orderId;
  final String buyerId;
  final String buyerName;
  final String? buyerAvatar;
  final String sellerId;
  final String sellerName;
  final String? postId;
  final String? productTitle;
  final String? productImage;
  final String? conditionGrade;
  final int rating;
  final String comment;
  final List<String> tags;
  final List<String> photos;
  final bool verifiedPurchase;
  final int editCount;
  final int maxEdits;
  final bool canEdit;
  final bool canDelete;
  final int? remainingEditSeconds;
  final DateTime? deadline;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const OrderReviewModel({
    required this.id,
    required this.orderId,
    required this.buyerId,
    required this.buyerName,
    this.buyerAvatar,
    required this.sellerId,
    required this.sellerName,
    this.postId,
    this.productTitle,
    this.productImage,
    this.conditionGrade,
    required this.rating,
    required this.comment,
    this.tags = const [],
    this.photos = const [],
    this.verifiedPurchase = true,
    this.editCount = 0,
    this.maxEdits = 1,
    this.canEdit = false,
    this.canDelete = false,
    this.remainingEditSeconds,
    this.deadline,
    this.createdAt,
    this.updatedAt,
  });

  factory OrderReviewModel.fromJson(Map<String, dynamic> json) {
    DateTime? parseDate(dynamic v) =>
        v == null ? null : DateTime.tryParse(v.toString())?.toLocal();

    return OrderReviewModel(
      id: json['id']?.toString() ?? '',
      orderId: json['orderId']?.toString() ?? '',
      buyerId: json['buyerId']?.toString() ?? '',
      buyerName: json['buyerName']?.toString() ?? 'Người mua',
      buyerAvatar: json['buyerAvatar']?.toString(),
      sellerId: json['sellerId']?.toString() ?? '',
      sellerName: json['sellerName']?.toString() ?? '',
      postId: json['postId']?.toString(),
      productTitle: json['productTitle']?.toString(),
      productImage: json['productImage']?.toString(),
      conditionGrade: json['conditionGrade']?.toString(),
      rating: (json['rating'] as num?)?.toInt() ?? 5,
      comment: json['comment']?.toString() ?? '',
      tags: (json['tags'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .where((e) => e.trim().isNotEmpty)
          .toList(growable: false),
      photos: (json['photos'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .where((e) => e.trim().isNotEmpty)
          .toList(growable: false),
      verifiedPurchase: json['verifiedPurchase'] != false,
      editCount: (json['editCount'] as num?)?.toInt() ?? 0,
      maxEdits: (json['maxEdits'] as num?)?.toInt() ?? 1,
      canEdit: json['canEdit'] == true,
      canDelete: json['canDelete'] == true,
      remainingEditSeconds: (json['remainingEditSeconds'] as num?)?.toInt(),
      deadline: parseDate(json['deadline']),
      createdAt: parseDate(json['createdAt']),
      updatedAt: parseDate(json['updatedAt']),
    );
  }
}

class SellerReviewSummaryModel {
  final String sellerId;
  final double averageRating;
  final int totalReviews;
  final Map<int, int> ratingCounts;

  const SellerReviewSummaryModel({
    required this.sellerId,
    required this.averageRating,
    required this.totalReviews,
    this.ratingCounts = const {},
  });

  factory SellerReviewSummaryModel.fromJson(Map<String, dynamic> json) {
    final counts = <int, int>{};
    final rawCounts = json['ratingCounts'];
    if (rawCounts is Map) {
      rawCounts.forEach((key, value) {
        final star = int.tryParse(key.toString());
        if (star != null) {
          counts[star] = (value as num?)?.toInt() ?? 0;
        }
      });
    }
    return SellerReviewSummaryModel(
      sellerId: json['sellerId']?.toString() ?? '',
      averageRating: (json['averageRating'] as num?)?.toDouble() ?? 0.0,
      totalReviews: (json['totalReviews'] as num?)?.toInt() ?? 0,
      ratingCounts: counts,
    );
  }
}

class OrderReviewPageModel {
  final List<OrderReviewModel> items;
  final int page;
  final int size;
  final int totalElements;
  final int totalPages;

  const OrderReviewPageModel({
    this.items = const [],
    this.page = 0,
    this.size = 20,
    this.totalElements = 0,
    this.totalPages = 0,
  });

  bool get hasMore => page + 1 < totalPages;
}
