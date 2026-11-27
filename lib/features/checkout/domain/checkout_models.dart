import 'package:intl/intl.dart';

class GeocodedAddressModel {
  final String address;
  final double latitude;
  final double longitude;

  const GeocodedAddressModel({
    required this.address,
    required this.latitude,
    required this.longitude,
  });
}

class DeliveryAddressModel {
  final String name;
  final String phone;
  final double latitude;
  final double longitude;
  final String address;

  DeliveryAddressModel({
    required this.name,
    required this.phone,
    required this.latitude,
    required this.longitude,
    required this.address,
  });

  static bool isValidPhone(String phone) {
    final cleaned = phone.trim().replaceAll(RegExp(r'[\s\-\.\(\)]'), '');
    if (cleaned.isEmpty) return false;
    return RegExp(r'^(\+84|84|0)[0-9]{8,10}$').hasMatch(cleaned) ||
        RegExp(r'^[0-9]{9,12}$').hasMatch(cleaned);
  }

  bool get isValid =>
      name.trim().isNotEmpty &&
      isValidPhone(phone) &&
      address.trim().isNotEmpty &&
      latitude.isFinite &&
      longitude.isFinite &&
      latitude >= -90 &&
      latitude <= 90 &&
      longitude >= -180 &&
      longitude <= 180 &&
      (latitude != 0 || longitude != 0);

  Map<String, dynamic> toJson() => {
    'name': name,
    'phone': phone,
    'latitude': latitude,
    'longitude': longitude,
    'address': address,
  };

  factory DeliveryAddressModel.fromJson(Map<String, dynamic> json) {
    return DeliveryAddressModel(
      name: json['name']?.toString() ?? '',
      phone: json['phone']?.toString() ?? '',
      latitude: (json['latitude'] is num)
          ? (json['latitude'] as num).toDouble()
          : 0.0,
      longitude: (json['longitude'] is num)
          ? (json['longitude'] as num).toDouble()
          : 0.0,
      address: json['address']?.toString() ?? '',
    );
  }
}

class ShippingQuoteModel {
  final String quoteId;
  final String? leg;
  final double shippingFee;
  final double productPrice;
  final double totalPayable;
  final double? insuranceValue;
  final DateTime? expiresAt;
  final String? serviceType;
  final String? provider;
  final DateTime? expectedDeliveryTime;

  ShippingQuoteModel({
    required this.quoteId,
    this.leg,
    required this.shippingFee,
    required this.productPrice,
    required this.totalPayable,
    this.insuranceValue,
    this.expiresAt,
    this.serviceType,
    this.provider,
    this.expectedDeliveryTime,
  });

  factory ShippingQuoteModel.fromJson(Map<String, dynamic> json) {
    DateTime? expAt;
    if (json['expiresAt'] != null) {
      try {
        expAt = DateTime.parse(json['expiresAt'].toString());
      } catch (_) {}
    }

    DateTime? deliveryTime;
    if (json['expectedDeliveryTime'] != null) {
      try {
        deliveryTime = DateTime.parse(json['expectedDeliveryTime'].toString());
      } catch (_) {}
    }

    return ShippingQuoteModel(
      quoteId: (json['quoteId'] ?? '').toString(),
      leg: json['leg']?.toString(),
      shippingFee: (json['shippingFee'] is num)
          ? (json['shippingFee'] as num).toDouble()
          : 0.0,
      productPrice: (json['productPrice'] is num)
          ? (json['productPrice'] as num).toDouble()
          : 0.0,
      totalPayable: (json['totalPayable'] is num)
          ? (json['totalPayable'] as num).toDouble()
          : 0.0,
      insuranceValue: (json['insuranceValue'] is num)
          ? (json['insuranceValue'] as num).toDouble()
          : null,
      expiresAt: expAt,
      serviceType: json['serviceType']?.toString(),
      provider: json['provider']?.toString() ?? 'Lalamove',
      expectedDeliveryTime: deliveryTime,
    );
  }

  String get formattedShippingFee {
    final f = NumberFormat.currency(
      locale: 'vi_VN',
      symbol: '₫',
      decimalDigits: 0,
    );
    return f.format(shippingFee);
  }

  String get formattedProductPrice {
    final f = NumberFormat.currency(
      locale: 'vi_VN',
      symbol: '₫',
      decimalDigits: 0,
    );
    return f.format(productPrice);
  }

  String get formattedTotalPayable {
    final f = NumberFormat.currency(
      locale: 'vi_VN',
      symbol: '₫',
      decimalDigits: 0,
    );
    return f.format(totalPayable);
  }
}

class CreateOrderRequestModel {
  final String postId;
  final String shippingQuoteId;
  final String requestId;
  final String? negotiationId;
  final String paymentMethod; // WALLET hoặc BANK_TRANSFER

  CreateOrderRequestModel({
    required this.postId,
    required this.shippingQuoteId,
    required this.requestId,
    this.negotiationId,
    this.paymentMethod = 'WALLET',
  });

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{
      'postId': postId,
      'shippingQuoteId': shippingQuoteId,
      'requestId': requestId,
      'paymentMethod': paymentMethod,
    };
    if (negotiationId != null && negotiationId!.isNotEmpty) {
      map['negotiationId'] = negotiationId;
    }
    return map;
  }
}

class OrderBankPaymentResponse {
  final String orderId;
  final String status;
  final String? orderStatus;
  final String? escrowStatus;
  final double totalAmount;
  final double receivedAmount;
  final double remainingAmount;
  final double walletCreditedAmount;
  final String transferContent;
  final String bankAccountName;
  final String bankAccountNumber;
  final String bankName;
  final DateTime expiresAt;
  final DateTime? paidAt;

  OrderBankPaymentResponse({
    required this.orderId,
    required this.status,
    this.orderStatus,
    this.escrowStatus,
    required this.totalAmount,
    this.receivedAmount = 0.0,
    required this.remainingAmount,
    this.walletCreditedAmount = 0.0,
    required this.transferContent,
    required this.bankAccountName,
    required this.bankAccountNumber,
    required this.bankName,
    required this.expiresAt,
    this.paidAt,
  });

  factory OrderBankPaymentResponse.fromJson(Map<String, dynamic> json) {
    double parseNum(dynamic val) {
      if (val is num) return val.toDouble();
      if (val is String) return double.tryParse(val) ?? 0.0;
      return 0.0;
    }

    final total = parseNum(json['totalAmount']);
    final received = parseNum(json['receivedAmount']);
    final hasRemaining =
        json.containsKey('remainingAmount') && json['remainingAmount'] != null;
    final rawRemaining = hasRemaining
        ? parseNum(json['remainingAmount'])
        : (total - received);
    final remaining = rawRemaining < 0 ? 0.0 : rawRemaining;
    final walletCredited = parseNum(json['walletCreditedAmount']);

    DateTime expAt;
    if (json['expiresAt'] != null) {
      expAt =
          DateTime.tryParse(json['expiresAt'].toString())?.toLocal() ??
          DateTime.now().add(const Duration(minutes: 15));
    } else {
      expAt = DateTime.now().add(const Duration(minutes: 15));
    }

    DateTime? pAt;
    if (json['paidAt'] != null) {
      pAt = DateTime.tryParse(json['paidAt'].toString())?.toLocal();
    }

    return OrderBankPaymentResponse(
      orderId: (json['orderId'] ?? '').toString(),
      status: (json['status'] ?? 'PENDING').toString(),
      orderStatus: json['orderStatus']?.toString(),
      escrowStatus: json['escrowStatus']?.toString(),
      totalAmount: total,
      receivedAmount: received,
      remainingAmount: remaining,
      walletCreditedAmount: walletCredited,
      transferContent: (json['transferContent'] ?? '').toString(),
      bankAccountName: (json['bankAccountName'] ?? 'CONG TY SECONDLIFE')
          .toString(),
      bankAccountNumber: (json['bankAccountNumber'] ?? '').toString(),
      bankName: (json['bankName'] ?? 'MBBank').toString(),
      expiresAt: expAt,
      paidAt: pAt,
    );
  }

  /// Đường dẫn mã VietQR tự động theo cấu hình SePay
  String get sepayQrUrl {
    final amountInt = (remainingAmount > 0 ? remainingAmount : totalAmount)
        .toInt();
    final acc = Uri.encodeComponent(bankAccountNumber.trim());
    final bank = Uri.encodeComponent(bankName.trim());
    final des = Uri.encodeComponent(transferContent.trim());
    return 'https://qr.sepay.vn/img?acc=$acc&bank=$bank&amount=$amountInt&des=$des';
  }

  String get qrCodeUrl => sepayQrUrl;

  bool get isPaid =>
      status.toUpperCase() == 'PAID' ||
      status.toUpperCase() == 'ESCROWED' ||
      escrowStatus?.toUpperCase() == 'HELD' ||
      orderStatus?.toUpperCase() == 'CONFIRMED' ||
      paidAt != null;

  bool get isExpired => DateTime.now().isAfter(expiresAt) && !isPaid;

  bool get hasWalletFallback => walletCreditedAmount > 0;
}
