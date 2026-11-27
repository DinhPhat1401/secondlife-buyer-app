enum WalletTransactionType {
  orderPayout('ORDER_PAYOUT', 'Nhận tiền bán hàng', true),
  withdrawal('WITHDRAWAL', 'Rút tiền về ngân hàng', false),
  commissionFee('COMMISSION_FEE', 'Phí hoa hồng dịch vụ', false),
  refund('REFUND', 'Hoàn tiền giao dịch', true),
  deposit('DEPOSIT', 'Nạp tiền vào ví', true),
  payment('PAYMENT', 'Thanh toán dịch vụ', false),
  adjustment('ADJUSTMENT', 'Điều chỉnh hệ thống', true);

  final String code;
  final String label;
  final bool isCredit; // true = +, false = -

  const WalletTransactionType(this.code, this.label, this.isCredit);

  static WalletTransactionType fromCode(String? code) {
    switch (code?.toUpperCase()) {
      case 'ORDER_PAYOUT':
        return WalletTransactionType.orderPayout;
      case 'WITHDRAWAL':
        return WalletTransactionType.withdrawal;
      case 'COMMISSION_FEE':
        return WalletTransactionType.commissionFee;
      case 'REFUND':
        return WalletTransactionType.refund;
      case 'DEPOSIT':
        return WalletTransactionType.deposit;
      case 'PAYMENT':
        return WalletTransactionType.payment;
      case 'ADJUSTMENT':
      default:
        return WalletTransactionType.adjustment;
    }
  }
}

enum WithdrawalStatus {
  pendingReview('PENDING', 'Chờ tiếp nhận'),
  processing('PROCESSING', 'Đang xử lý'),
  awaitingReview('TRANSFERRED_AWAITING_REVIEW', 'Đã chuyển khoản - chờ đối soát'),
  disputed('DISPUTED', 'Đang xem xét báo cáo'),
  disputeResolved('DISPUTE_RESOLVED', 'Đã xử lý báo cáo'),
  completed('COMPLETED', 'Hoàn tất'),
  transferFailed('TRANSFER_FAILED', 'Chuyển khoản lỗi'),
  cancelled('CANCELLED', 'Đã hủy'),
  approved('APPROVED', 'Đã chuyển tiền'),
  rejected('REJECTED', 'Bị từ chối'),
  ;

  final String code;
  final String label;

  const WithdrawalStatus(this.code, this.label);

  static WithdrawalStatus fromCode(String? code) {
    switch (code?.toUpperCase()) {
      case 'APPROVED':
        return WithdrawalStatus.approved;
      case 'PROCESSING': return WithdrawalStatus.processing;
      case 'TRANSFERRED_AWAITING_REVIEW': return WithdrawalStatus.awaitingReview;
      case 'DISPUTED': return WithdrawalStatus.disputed;
      case 'DISPUTE_RESOLVED': return WithdrawalStatus.disputeResolved;
      case 'COMPLETED': return WithdrawalStatus.completed;
      case 'TRANSFER_FAILED': return WithdrawalStatus.transferFailed;
      case 'REJECTED':
        return WithdrawalStatus.rejected;
      case 'CANCELLED':
        return WithdrawalStatus.cancelled;
      case 'PENDING':
      case 'PENDING_REVIEW':
      default:
        return WithdrawalStatus.pendingReview;
    }
  }
}

class SupportedBank {
  final String code;
  final String shortName;
  final String name;

  const SupportedBank({
    required this.code,
    required this.shortName,
    required this.name,
  });

  static const List<SupportedBank> list = [
    SupportedBank(code: '970415', shortName: 'VietinBank', name: 'ICB'),
    SupportedBank(code: '970436', shortName: 'Vietcombank', name: 'VCB'),
    SupportedBank(code: '970418', shortName: 'BIDV', name: 'BIDV'),
    SupportedBank(code: '970405', shortName: 'Agribank', name: 'VBA'),
    SupportedBank(code: '970448', shortName: 'OCB', name: 'OCB'),
    SupportedBank(code: '970422', shortName: 'MBBank', name: 'MB'),
    SupportedBank(code: '970407', shortName: 'Techcombank', name: 'TCB'),
    SupportedBank(code: '970416', shortName: 'ACB', name: 'ACB'),
    SupportedBank(code: '970432', shortName: 'VPBank', name: 'VPB'),
    SupportedBank(code: '970423', shortName: 'TPBank', name: 'TPB'),
    SupportedBank(code: '970403', shortName: 'Sacombank', name: 'STB'),
    SupportedBank(code: '970437', shortName: 'HDBank', name: 'HDB'),
    SupportedBank(code: '970454', shortName: 'VietCapitalBank', name: 'VCCB'),
    SupportedBank(code: '970429', shortName: 'SCB', name: 'SCB'),
    SupportedBank(code: '970441', shortName: 'VIB', name: 'VIB'),
    SupportedBank(code: '970443', shortName: 'SHB', name: 'SHB'),
    SupportedBank(code: '970431', shortName: 'Eximbank', name: 'EIB'),
    SupportedBank(code: '970426', shortName: 'MSB', name: 'MSB'),
    SupportedBank(code: '546034', shortName: 'CAKE', name: 'CAKE'),
    SupportedBank(code: '546035', shortName: 'Ubank', name: 'Ubank'),
    SupportedBank(code: '963388', shortName: 'Timo', name: 'TIMO'),
    SupportedBank(code: '970400', shortName: 'SaigonBank', name: 'SGICB'),
    SupportedBank(code: '970409', shortName: 'BacABank', name: 'BAB'),
    SupportedBank(code: '971133', shortName: 'PVcomBank Pay', name: 'PVDB'),
    SupportedBank(code: '971025', shortName: 'MoMo', name: 'momo'),
    SupportedBank(code: '970412', shortName: 'PVcomBank', name: 'PVCB'),
    SupportedBank(code: '970414', shortName: 'MBV', name: 'MBV'),
    SupportedBank(code: '970419', shortName: 'NCB', name: 'NCB'),
    SupportedBank(code: '970424', shortName: 'ShinhanBank', name: 'SHBVN'),
    SupportedBank(code: '970425', shortName: 'ABBANK', name: 'ABB'),
    SupportedBank(code: '970427', shortName: 'VietABank', name: 'VAB'),
    SupportedBank(code: '970428', shortName: 'NamABank', name: 'NAB'),
    SupportedBank(code: '970430', shortName: 'PGBank', name: 'PGB'),
    SupportedBank(code: '970433', shortName: 'VietBank', name: 'VIETBANK'),
    SupportedBank(code: '970438', shortName: 'BaoVietBank', name: 'BVB'),
    SupportedBank(code: '970440', shortName: 'SeABank', name: 'SEAB'),
    SupportedBank(code: '970446', shortName: 'COOPBANK', name: 'COOPBANK'),
    SupportedBank(code: '970449', shortName: 'LPBank', name: 'LPB'),
    SupportedBank(code: '970452', shortName: 'KienLongBank', name: 'KLB'),
    SupportedBank(code: '668888', shortName: 'KBank', name: 'KBank'),
    SupportedBank(code: '971101', shortName: 'ZaloPay', name: 'ZALOPAY'),
    SupportedBank(code: '971032', shortName: 'MVAS', name: 'MVAS'),
    SupportedBank(code: '970434', shortName: 'IndovinaBank', name: 'IVB'),
    SupportedBank(code: '422589', shortName: 'CIMB', name: 'CIMB'),
    SupportedBank(code: '970444', shortName: 'CBBank', name: 'CBB'),
    SupportedBank(code: '970457', shortName: 'Woori', name: 'WVN'),
    SupportedBank(code: '970462', shortName: 'KookminHN', name: 'KBHN'),
    SupportedBank(code: '970463', shortName: 'KookminHCM', name: 'KBHCM'),
    SupportedBank(code: 'MANUAL', shortName: 'Ngân hàng khác', name: 'Chuyển thủ công'),
  ];
}

class SellerWalletModel {
  final String id;
  final String userId;
  final double balance;
  final double pendingBalance;
  final double totalWithdrawn;
  final DateTime updatedAt;

  const SellerWalletModel({
    required this.id,
    required this.userId,
    required this.balance,
    this.pendingBalance = 0.0,
    this.totalWithdrawn = 0.0,
    required this.updatedAt,
  });

  factory SellerWalletModel.fromJson(Map<String, dynamic> json) {
    return SellerWalletModel(
      id: json['id']?.toString() ?? '',
      userId: json['userId']?.toString() ?? '',
      balance: (json['balance'] as num?)?.toDouble() ?? 0.0,
      pendingBalance: (json['reservedBalance'] as num?)?.toDouble() ?? (json['pendingBalance'] as num?)?.toDouble() ?? 0.0,
      totalWithdrawn: (json['totalWithdrawn'] as num?)?.toDouble() ?? 0.0,
      updatedAt: json['updatedAt'] != null
          ? DateTime.tryParse(json['updatedAt'].toString()) ?? DateTime.now()
          : DateTime.now(),
    );
  }
}

class WalletTransactionModel {
  final String id;
  final double amount;
  final WalletTransactionType type;
  final String description;
  final String? referenceId;
  final double? balanceAfter;
  final DateTime createdAt;

  const WalletTransactionModel({
    required this.id,
    required this.amount,
    required this.type,
    required this.description,
    this.referenceId,
    this.balanceAfter,
    required this.createdAt,
  });

  factory WalletTransactionModel.fromJson(Map<String, dynamic> json) {
    return WalletTransactionModel(
      id: json['id']?.toString() ?? '',
      amount: (json['amount'] as num?)?.toDouble() ?? 0.0,
      type: WalletTransactionType.fromCode(json['type']?.toString()),
      description: json['description'] ?? 'Biến động số dư',
      referenceId: json['referenceId']?.toString(),
      balanceAfter: (json['balanceAfter'] as num?)?.toDouble(),
      createdAt: json['createdAt'] != null
          ? DateTime.tryParse(json['createdAt'].toString()) ?? DateTime.now()
          : DateTime.now(),
    );
  }
}

class WalletWithdrawalModel {
  final String id;
  final double amount;
  final String bankCode;
  final String? bankName;
  final String accountNumber;
  final String accountHolderName;
  final WithdrawalStatus status;
  final String? adminNote;
  final DateTime createdAt;
  final DateTime? processedAt;
  final String? requestCode;
  final DateTime? disputeDeadline;
  final String? evidenceUrl;

  const WalletWithdrawalModel({
    required this.id,
    required this.amount,
    required this.bankCode,
    this.bankName,
    required this.accountNumber,
    required this.accountHolderName,
    required this.status,
    this.adminNote,
    required this.createdAt,
    this.processedAt,
    this.requestCode,
    this.disputeDeadline,
    this.evidenceUrl,
  });

  factory WalletWithdrawalModel.fromJson(Map<String, dynamic> json) {
    return WalletWithdrawalModel(
      id: json['id']?.toString() ?? '',
      amount: (json['amount'] as num?)?.toDouble() ?? 0.0,
      bankCode: json['bankCode']?.toString() ?? '',
      bankName: json['bankName']?.toString(),
      accountNumber: json['accountNumber']?.toString() ?? '',
      accountHolderName: json['accountHolderName']?.toString() ?? '',
      status: WithdrawalStatus.fromCode(json['status']?.toString()),
      adminNote: json['adminNote']?.toString(),
      createdAt: json['createdAt'] != null
          ? DateTime.tryParse(json['createdAt'].toString()) ?? DateTime.now()
          : DateTime.now(),
      processedAt: json['processedAt'] != null
          ? DateTime.tryParse(json['processedAt'].toString())
          : null,
      requestCode: json['requestCode']?.toString(),
      disputeDeadline: json['disputeDeadline'] != null ? DateTime.tryParse(json['disputeDeadline'].toString()) : null,
      evidenceUrl: json['evidenceUrl']?.toString(),
    );
  }
}
