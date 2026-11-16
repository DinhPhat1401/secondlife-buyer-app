class OrderBankPaymentModel {
  final String orderId;
  final String status;
  final String orderStatus;
  final String escrowStatus;
  final double totalAmount;
  final double receivedAmount;
  final double remainingAmount;
  final double walletCreditedAmount;
  final String transferContent;
  final String bankAccountName;
  final String bankAccountNumber;
  final String bankName;
  final DateTime? expiresAt;
  final DateTime? paidAt;

  const OrderBankPaymentModel({
    required this.orderId,
    required this.status,
    this.orderStatus = '',
    this.escrowStatus = '',
    this.totalAmount = 0.0,
    this.receivedAmount = 0.0,
    this.remainingAmount = 0.0,
    this.walletCreditedAmount = 0.0,
    this.transferContent = '',
    this.bankAccountName = '',
    this.bankAccountNumber = '',
    this.bankName = 'MB',
    this.expiresAt,
    this.paidAt,
  });

  factory OrderBankPaymentModel.fromJson(Map<String, dynamic> json) {
    return OrderBankPaymentModel(
      orderId: json['orderId']?.toString() ?? '',
      status: json['status']?.toString() ?? 'PENDING',
      orderStatus: json['orderStatus']?.toString() ?? '',
      escrowStatus: json['escrowStatus']?.toString() ?? '',
      totalAmount: json['totalAmount'] != null ? (json['totalAmount'] as num).toDouble() : 0.0,
      receivedAmount: json['receivedAmount'] != null ? (json['receivedAmount'] as num).toDouble() : 0.0,
      remainingAmount: json['remainingAmount'] != null ? (json['remainingAmount'] as num).toDouble() : 0.0,
      walletCreditedAmount: json['walletCreditedAmount'] != null ? (json['walletCreditedAmount'] as num).toDouble() : 0.0,
      transferContent: json['transferContent']?.toString() ?? '',
      bankAccountName: json['bankAccountName']?.toString() ?? '',
      bankAccountNumber: json['bankAccountNumber']?.toString() ?? '',
      bankName: json['bankName']?.toString() ?? 'MB',
      expiresAt: json['expiresAt'] != null ? DateTime.tryParse(json['expiresAt'].toString()) : null,
      paidAt: json['paidAt'] != null ? DateTime.tryParse(json['paidAt'].toString()) : null,
    );
  }

  bool get isPaid => status == 'PAID' || remainingAmount <= 0;

  String get qrCodeUrl {
    final cleanBank = bankName.replaceAll(RegExp(r'\s+'), '');
    final cleanAccount = bankAccountNumber.trim();
    final amountInt = remainingAmount > 0 ? remainingAmount.toInt() : totalAmount.toInt();
    final content = Uri.encodeComponent(transferContent);
    final accountName = Uri.encodeComponent(bankAccountName);
    return 'https://img.vietqr.io/image/$cleanBank-$cleanAccount-compact2.png?amount=$amountInt&addInfo=$content&accountName=$accountName';
  }
}
