import 'package:intl/intl.dart';

class MarketplaceProductModel {
  final String id;
  final String postId;
  final String sellerId;
  final String sellerName;
  final String? sellerAvatar;
  final String? sellerAddress;
  final String? categoryId;
  final String? categoryName;
  final String? itemId;
  final String? itemName;
  final String title;
  final String? brand;
  final String? model;
  final String description;
  final String? itemCondition;
  final String? imageUrl;
  final List<String> imageUrls;
  final double price;
  final double? originalPrice;
  final String status;
  final DateTime? publishedAt;
  final int? shippingWeight;
  final int? shippingLength;
  final int? shippingWidth;
  final int? shippingHeight;
  final bool isInspected;
  final String? inspectionStatus;
  final bool inspectionPassed;
  final String? inspectionMethod;
  final double? conditionScore;
  final String? conditionGrade;
  final String? tamperSealId;
  final DateTime? inspectedAt;

  MarketplaceProductModel({
    required this.id,
    required this.postId,
    required this.sellerId,
    required this.sellerName,
    this.sellerAvatar,
    this.sellerAddress,
    this.categoryId,
    this.categoryName,
    this.itemId,
    this.itemName,
    required this.title,
    this.brand,
    this.model,
    required this.description,
    this.itemCondition,
    this.imageUrl,
    this.imageUrls = const [],
    required this.price,
    this.originalPrice,
    required this.status,
    this.publishedAt,
    this.shippingWeight,
    this.shippingLength,
    this.shippingWidth,
    this.shippingHeight,
    this.isInspected = false,
    this.inspectionStatus,
    this.inspectionPassed = false,
    this.inspectionMethod,
    this.conditionScore,
    this.conditionGrade,
    this.tamperSealId,
    this.inspectedAt,
  });

  static int? _parseInt(dynamic raw) {
    if (raw is int) return raw;
    if (raw is num) return raw.round();
    if (raw is String) return int.tryParse(raw.trim());
    return null;
  }

  static double? _parseDouble(dynamic raw) {
    if (raw is num) return raw.toDouble();
    if (raw is String) return double.tryParse(raw.trim());
    return null;
  }

  static String? _cleanString(dynamic raw) {
    final s = raw?.toString().trim();
    return (s == null || s.isEmpty) ? null : s;
  }

  factory MarketplaceProductModel.fromJson(Map<String, dynamic> json) {
    List<String> images = [];
    if (json['imageUrls'] is List) {
      images = (json['imageUrls'] as List).map((e) => e.toString()).toList();
    }
    final rawImg = json['imageUrl']?.toString();
    if (rawImg != null && rawImg.isNotEmpty && !images.contains(rawImg)) {
      images.insert(0, rawImg);
    }

    DateTime? pubDate;
    if (json['publishedAt'] != null) {
      try {
        pubDate = DateTime.parse(json['publishedAt'].toString());
      } catch (_) {}
    }

    DateTime? inspectedDate;
    if (json['inspectedAt'] != null) {
      inspectedDate = DateTime.tryParse(json['inspectedAt'].toString())?.toLocal();
    }

    final inspectionStatus = _cleanString(json['inspectionStatus']);
    final inspectionPassed =
        json['inspectionPassed'] == true ||
        inspectionStatus?.toUpperCase() == 'PASSED';
    final isInspected = json['isInspected'] == true || inspectionPassed;

    return MarketplaceProductModel(
      id: (json['id'] ?? json['postId'] ?? '').toString(),
      postId: (json['postId'] ?? json['id'] ?? '').toString(),
      sellerId: (json['sellerId'] ?? '').toString(),
      sellerName: json['sellerName']?.toString() ?? '',
      sellerAvatar: _cleanString(json['sellerAvatar']),
      sellerAddress: _cleanString(json['sellerAddress']),
      categoryId: _cleanString(json['categoryId']),
      categoryName: _cleanString(json['categoryName']),
      itemId: _cleanString(json['itemId']),
      itemName: _cleanString(json['itemName']),
      title: json['title']?.toString() ?? '',
      brand: _cleanString(json['brand']),
      model: _cleanString(json['model']),
      description: json['description']?.toString() ?? '',
      itemCondition: _cleanString(json['itemCondition']),
      imageUrl: rawImg ?? (images.isNotEmpty ? images.first : null),
      imageUrls: images,
      price: _parseDouble(json['price']) ?? 0.0,
      originalPrice: _parseDouble(json['originalPrice']),
      status: json['status']?.toString() ?? 'ACTIVE',
      publishedAt: pubDate,
      shippingWeight: _parseInt(json['shippingWeight']),
      shippingLength: _parseInt(json['shippingLength']),
      shippingWidth: _parseInt(json['shippingWidth']),
      shippingHeight: _parseInt(json['shippingHeight']),
      isInspected: isInspected,
      inspectionStatus: inspectionStatus,
      inspectionPassed: inspectionPassed,
      inspectionMethod: _cleanString(json['inspectionMethod']),
      conditionScore: _parseDouble(json['conditionScore']),
      conditionGrade: _cleanString(json['conditionGrade']),
      tamperSealId: _cleanString(json['tamperSealId']),
      inspectedAt: inspectedDate,
    );
  }

  bool get isSold => status.toUpperCase() == 'SOLD';

  bool get isPaused => status.toUpperCase() == 'INACTIVE';

  bool get isReturning => status.toUpperCase() == 'RETURNING';

  bool get isPreInspected =>
      isInspected ||
      inspectionPassed ||
      (tamperSealId != null && tamperSealId!.isNotEmpty);

  DateTime? get reinspectionAvailableAt =>
      inspectedAt?.add(const Duration(days: 60));

  bool get isWithinInspectionCooldown {
    if (!isPreInspected) return false;
    if (inspectedAt == null) return true;
    return DateTime.now().isBefore(inspectedAt!.add(const Duration(days: 60)));
  }

  bool get canRequestReinspection =>
      !isPreInspected || (!isWithinInspectionCooldown && !isSold);

  String? get formattedInspectedDate => inspectedAt != null
      ? DateFormat('dd/MM/yyyy').format(inspectedAt!.toLocal())
      : null;

  String get inspectionMethodLabel {
    switch (inspectionMethod?.toUpperCase()) {
      case 'AT_HOME':
        return 'Kiểm định tại nhà';
      case 'AT_CENTER':
        return 'Kiểm định tại trung tâm';
      default:
        return 'Đã kiểm định kỹ thuật';
    }
  }

  bool get hasShippingPackage =>
      (shippingWeight != null && shippingWeight! > 0) ||
      (shippingLength != null &&
          shippingWidth != null &&
          shippingHeight != null &&
          shippingLength! > 0 &&
          shippingWidth! > 0 &&
          shippingHeight! > 0);

  String get formattedWeight {
    final w = shippingWeight;
    if (w == null || w <= 0) return '';
    if (w >= 1000) {
      final kg = w / 1000.0;
      return '${kg == kg.roundToDouble() ? kg.toInt() : kg.toStringAsFixed(1)} kg';
    }
    return '$w g';
  }

  String get formattedDimensions {
    if (shippingLength != null &&
        shippingWidth != null &&
        shippingHeight != null &&
        shippingLength! > 0 &&
        shippingWidth! > 0 &&
        shippingHeight! > 0) {
      return '$shippingLength x $shippingWidth x $shippingHeight cm';
    }
    return '';
  }

  String get primaryImage {
    if (imageUrl != null && imageUrl!.isNotEmpty) return imageUrl!;
    if (imageUrls.isNotEmpty) return imageUrls.first;
    return '';
  }

  String get formattedPrice {
    final formatter = NumberFormat.currency(
      locale: 'vi_VN',
      symbol: '₫',
      decimalDigits: 0,
    );
    return formatter.format(price);
  }

  String? get formattedOriginalPrice {
    if (originalPrice == null || originalPrice! <= price) return null;
    final formatter = NumberFormat.currency(
      locale: 'vi_VN',
      symbol: '₫',
      decimalDigits: 0,
    );
    return formatter.format(originalPrice);
  }

  String get conditionLabel {
    final cond = itemCondition?.toUpperCase().trim() ?? '';
    switch (cond) {
      case 'NEW':
      case 'BRAND_NEW':
        return 'Mới';
      case 'LIKE_NEW':
      case 'USED_LIKE_NEW':
        return 'Như mới';
      case 'EXCELLENT':
      case 'USED_EXCELLENT':
        return 'Còn rất tốt';
      case 'GOOD':
      case 'USED_GOOD':
        return 'Còn dùng tốt';
      case 'FAIR':
      case 'USED_FAIR':
        return 'Còn dùng ổn';
      case 'POOR':
      case 'USED_POOR':
        return 'Đã cũ';
      case 'USED':
      case 'HEAVILY_USED':
        return 'Đã qua sử dụng';
      default:
        if (cond.contains('LIKE_NEW')) return 'Như mới';
        if (cond.contains('EXCELLENT')) return 'Còn rất tốt';
        if (cond.contains('GOOD')) return 'Còn dùng tốt';
        if (cond.contains('FAIR')) return 'Còn dùng ổn';
        if (cond.contains('POOR')) return 'Đã cũ';
        if (cond.contains('NEW')) return 'Mới';
        return 'Đã qua sử dụng';
    }
  }
}

class MarketplacePageResult {
  final List<MarketplaceProductModel> items;
  final int page;
  final int totalPages;
  final int totalElements;
  final bool hasMore;

  const MarketplacePageResult({
    required this.items,
    required this.page,
    required this.totalPages,
    required this.totalElements,
    required this.hasMore,
  });
}

class MarketplaceFilterModel {
  final String? categoryId;
  final String? itemId;
  final String? keyword;
  final String? brand;
  final double? minPrice;
  final double? maxPrice;
  final String? condition;
  final String? location;
  final bool? inspected;
  final String sort;
  final int page;
  final int size;

  const MarketplaceFilterModel({
    this.categoryId,
    this.itemId,
    this.keyword,
    this.brand,
    this.minPrice,
    this.maxPrice,
    this.condition,
    this.location,
    this.inspected,
    this.sort = 'newest',
    this.page = 0,
    this.size = 20,
  });

  bool get hasActiveFilters =>
      (categoryId != null && categoryId!.isNotEmpty) ||
      (itemId != null && itemId!.isNotEmpty) ||
      (keyword != null && keyword!.trim().isNotEmpty) ||
      (brand != null && brand!.trim().isNotEmpty) ||
      minPrice != null ||
      maxPrice != null ||
      (condition != null && condition!.isNotEmpty) ||
      (location != null && location!.trim().isNotEmpty) ||
      inspected == true ||
      sort != 'newest';

  Map<String, dynamic> toSearchQueryParams() {
    final params = <String, dynamic>{
      'sort': sort,
      'page': page,
      'size': size,
    };
    if (keyword != null && keyword!.trim().isNotEmpty) {
      params['q'] = keyword!.trim();
    }
    if (categoryId != null && categoryId!.isNotEmpty) {
      params['categoryId'] = categoryId;
    }
    if (itemId != null && itemId!.isNotEmpty) {
      params['itemId'] = itemId;
    }
    if (brand != null && brand!.trim().isNotEmpty) {
      params['brand'] = brand!.trim();
    }
    if (condition != null && condition!.isNotEmpty) {
      params['condition'] = condition;
    }
    if (minPrice != null) {
      params['minPrice'] = minPrice!.round();
    }
    if (maxPrice != null) {
      params['maxPrice'] = maxPrice!.round();
    }
    if (location != null && location!.trim().isNotEmpty) {
      params['location'] = location!.trim();
    }
    if (inspected == true) {
      params['inspected'] = true;
    }
    return params;
  }

  MarketplaceFilterModel copyWith({
    String? categoryId,
    bool clearCategory = false,
    String? itemId,
    bool clearItem = false,
    String? keyword,
    bool clearKeyword = false,
    String? brand,
    bool clearBrand = false,
    double? minPrice,
    bool clearMinPrice = false,
    double? maxPrice,
    bool clearMaxPrice = false,
    String? condition,
    bool clearCondition = false,
    String? location,
    bool clearLocation = false,
    bool? inspected,
    bool clearInspected = false,
    String? sort,
    int? page,
    int? size,
  }) {
    return MarketplaceFilterModel(
      categoryId: clearCategory ? null : (categoryId ?? this.categoryId),
      itemId: clearItem ? null : (itemId ?? this.itemId),
      keyword: clearKeyword ? null : (keyword ?? this.keyword),
      brand: clearBrand ? null : (brand ?? this.brand),
      minPrice: clearMinPrice ? null : (minPrice ?? this.minPrice),
      maxPrice: clearMaxPrice ? null : (maxPrice ?? this.maxPrice),
      condition: clearCondition ? null : (condition ?? this.condition),
      location: clearLocation ? null : (location ?? this.location),
      inspected: clearInspected ? null : (inspected ?? this.inspected),
      sort: sort ?? this.sort,
      page: page ?? this.page,
      size: size ?? this.size,
    );
  }
}
