const String kOfficialBankWarningText =
    'Vui lòng kiểm tra kỹ tên ngân hàng, số tài khoản và tên chủ tài khoản trước khi xác nhận. SecondLife sẽ thực hiện chuyển khoản theo thông tin bạn cung cấp. Nếu thông tin không chính xác, tiền có thể được chuyển nhầm hoặc khó thu hồi. Bạn chịu trách nhiệm về tính chính xác của thông tin đã xác nhận theo các điều khoản và quy định áp dụng.';

const String kWithdrawalProcessingNotice =
    'Yêu cầu rút tiền của bạn sẽ được nhân viên kiểm tra và xử lý dự kiến trong vòng 1–3 ngày làm việc.';

const String kWithdrawalSubmittedNotice =
    'Yêu cầu rút tiền của bạn đã được gửi thành công và đang chờ nhân viên tiếp nhận.';

const Map<String, String> kWithdrawalDisputeTypes = {
  'NOT_RECEIVED': 'Chưa nhận được tiền',
  'SHORT_AMOUNT': 'Nhận thiếu tiền',
  'WRONG_AMOUNT': 'Nhận sai số tiền',
  'WRONG_ACCOUNT': 'Tiền được chuyển vào tài khoản khác',
  'INCORRECT_TRANSACTION_INFO': 'Thông tin giao dịch không chính xác',
  'INVALID_EVIDENCE': 'Minh chứng chuyển khoản không hợp lệ',
  'OTHER': 'Vấn đề khác',
};

const Map<String, String> kWithdrawalResolutionOutcomes = {
  'RESOLVED_VALID_TRANSFER': 'Chuyển khoản hợp lệ (Giữ nguyên giao dịch)',
  'RESOLVED_RETRY_TRANSFER': 'Chuyển khoản lại (Đang xử lý lại giao dịch)',
  'RESOLVED_REFUND_TO_WALLET': 'Hoàn tiền về số dư khả dụng của ví',
};

enum WalletTransactionType {
  orderPayout('ORDER_PAYOUT', 'Nhận tiền bán hàng', true),
  withdrawal('WITHDRAWAL', 'Rút tiền về ngân hàng', false),
  commissionFee('COMMISSION_FEE', 'Phí hoa hồng dịch vụ', false),
  returnShippingFee('RETURN_SHIPPING_FEE', 'Phí vận chuyển hoàn hàng', false),
  shippingReimburse('SHIPPING_REIMBURSE', 'Hoàn cước vận chuyển', true),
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
      case 'EARNING':
        return WalletTransactionType.orderPayout;
      case 'WITHDRAWAL':
      case 'WITHDRAW':
        return WalletTransactionType.withdrawal;
      case 'COMMISSION_FEE':
        return WalletTransactionType.commissionFee;
      case 'RETURN_SHIPPING_FEE':
        return WalletTransactionType.returnShippingFee;
      case 'SHIPPING_REIMBURSE':
        return WalletTransactionType.shippingReimburse;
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
  awaitingReview('TRANSFERRED_AWAITING_REVIEW', 'Đã chuyển khoản - Chờ đối soát'),
  disputed('DISPUTED', 'Có báo cáo lỗi'),
  disputeProcessing('DISPUTE_PROCESSING', 'Đang xử lý khiếu nại'),
  disputeResolved('DISPUTE_RESOLVED', 'Đã xử lý khiếu nại'),
  completed('COMPLETED', 'Hoàn tất'),
  transferFailed('TRANSFER_FAILED', 'Chuyển khoản thất bại'),
  cancelled('CANCELLED', 'Đã hủy'),
  approved('APPROVED', 'Đã chuyển tiền'),
  rejected('REJECTED', 'Bị từ chối');

  final String code;
  final String label;

  const WithdrawalStatus(this.code, this.label);

  static WithdrawalStatus fromCode(String? code) {
    switch (code?.toUpperCase()) {
      case 'APPROVED':
        return WithdrawalStatus.approved;
      case 'PROCESSING':
        return WithdrawalStatus.processing;
      case 'TRANSFERRED_AWAITING_REVIEW':
        return WithdrawalStatus.awaitingReview;
      case 'DISPUTED':
        return WithdrawalStatus.disputed;
      case 'DISPUTE_PROCESSING':
        return WithdrawalStatus.disputeProcessing;
      case 'DISPUTE_RESOLVED':
        return WithdrawalStatus.disputeResolved;
      case 'COMPLETED':
        return WithdrawalStatus.completed;
      case 'TRANSFER_FAILED':
        return WithdrawalStatus.transferFailed;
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

  /// Canonical bankCode matching `[A-Za-z0-9]{2,20}` used across both
  /// `POST /api/v1/me/bank-accounts` and `POST /api/v1/wallets/withdrawals`.
  String get apiBankCode => code == 'MANUAL' ? 'MANUAL' : name;

  static SupportedBank? findMatch(String? bankCode, [String? bankName]) {
    final c = (bankCode ?? '').trim().toLowerCase();
    final n = (bankName ?? '').trim().toLowerCase();
    for (final b in list) {
      if (b.code.toLowerCase() == c ||
          b.name.toLowerCase() == c ||
          b.shortName.toLowerCase() == c) {
        return b;
      }
    }
    if (n.isNotEmpty) {
      for (final b in list) {
        if (b.shortName.toLowerCase() == n || b.name.toLowerCase() == n) {
          return b;
        }
      }
    }
    return null;
  }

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

class SavedBankAccountModel {
  final String id;
  final String bankCode;
  final String bankName;
  final String accountNumber;
  final String accountHolderName;
  final bool isPrimary;

  const SavedBankAccountModel({
    required this.id,
    required this.bankCode,
    required this.bankName,
    required this.accountNumber,
    required this.accountHolderName,
    this.isPrimary = false,
  });

  factory SavedBankAccountModel.fromJson(Map<String, dynamic> json) {
    return SavedBankAccountModel(
      id: json['id']?.toString() ?? '',
      bankCode: json['bankCode']?.toString() ?? '',
      bankName: json['bankName']?.toString() ?? '',
      accountNumber: json['accountNumber']?.toString() ?? '',
      accountHolderName: json['accountHolderName']?.toString() ?? '',
      isPrimary: json['isPrimary'] == true,
    );
  }
}

class BankAccountHistoryModel {
  final String id;
  final String action;
  final String? previousBankCode;
  final String? previousBankName;
  final String? previousAccountNumber;
  final String? previousAccountHolderName;
  final String? bankCode;
  final String? bankName;
  final String? accountNumber;
  final String? accountHolderName;
  final DateTime createdAt;

  const BankAccountHistoryModel({
    required this.id,
    required this.action,
    this.previousBankCode,
    this.previousBankName,
    this.previousAccountNumber,
    this.previousAccountHolderName,
    this.bankCode,
    this.bankName,
    this.accountNumber,
    this.accountHolderName,
    required this.createdAt,
  });

  factory BankAccountHistoryModel.fromJson(Map<String, dynamic> json) {
    return BankAccountHistoryModel(
      id: json['id']?.toString() ?? '',
      action: json['action']?.toString() ?? '',
      previousBankCode: json['previousBankCode']?.toString(),
      previousBankName: json['previousBankName']?.toString(),
      previousAccountNumber: json['previousAccountNumber']?.toString(),
      previousAccountHolderName: json['previousAccountHolderName']?.toString(),
      bankCode: json['bankCode']?.toString(),
      bankName: json['bankName']?.toString(),
      accountNumber: json['accountNumber']?.toString(),
      accountHolderName: json['accountHolderName']?.toString(),
      createdAt: json['createdAt'] != null
          ? (DateTime.tryParse(json['createdAt'].toString())?.toLocal() ??
                DateTime.now())
          : DateTime.now(),
    );
  }
}

class WithdrawalStatusHistoryModel {
  final String? oldStatus;
  final String newStatus;
  final String action;
  final String? reason;
  final DateTime createdAt;

  const WithdrawalStatusHistoryModel({
    this.oldStatus,
    required this.newStatus,
    required this.action,
    this.reason,
    required this.createdAt,
  });

  factory WithdrawalStatusHistoryModel.fromJson(Map<String, dynamic> json) {
    return WithdrawalStatusHistoryModel(
      oldStatus: json['oldStatus']?.toString(),
      newStatus: json['newStatus']?.toString() ?? '',
      action: json['action']?.toString() ?? '',
      reason: json['reason']?.toString(),
      createdAt: json['createdAt'] != null
          ? (DateTime.tryParse(json['createdAt'].toString())?.toLocal() ??
                DateTime.now())
          : DateTime.now(),
    );
  }
}

class SellerWalletModel {
  final String id;
  final String userId;
  final double balance;
  final double pendingBalance;
  final double totalWithdrawn;
  final String status;
  final DateTime updatedAt;

  const SellerWalletModel({
    required this.id,
    required this.userId,
    required this.balance,
    this.pendingBalance = 0.0,
    this.totalWithdrawn = 0.0,
    this.status = 'ACTIVE',
    required this.updatedAt,
  });

  double get totalBalance => balance + pendingBalance;
  bool get isActive => status.toUpperCase() == 'ACTIVE';

  factory SellerWalletModel.fromJson(Map<String, dynamic> json) {
    return SellerWalletModel(
      id: json['id']?.toString() ?? '',
      userId: json['userId']?.toString() ?? '',
      balance: (json['balance'] as num?)?.toDouble() ?? 0.0,
      pendingBalance:
          (json['reservedBalance'] as num?)?.toDouble() ??
          (json['pendingBalance'] as num?)?.toDouble() ??
          0.0,
      totalWithdrawn: (json['totalWithdrawn'] as num?)?.toDouble() ?? 0.0,
      status: json['status']?.toString() ?? 'ACTIVE',
      updatedAt: json['updatedAt'] != null
          ? (DateTime.tryParse(json['updatedAt'].toString())?.toLocal() ??
                DateTime.now())
          : DateTime.now(),
    );
  }
}

class WalletTransactionModel {
  final String id;
  final double amount;
  final WalletTransactionType type;
  final String? direction;
  final String description;
  final String? referenceId;
  final double? balanceAfter;
  final DateTime createdAt;

  const WalletTransactionModel({
    required this.id,
    required this.amount,
    required this.type,
    this.direction,
    required this.description,
    this.referenceId,
    this.balanceAfter,
    required this.createdAt,
  });

  bool get isCreditTransaction {
    final normalizedDir = direction?.toUpperCase().trim();
    if (normalizedDir == 'CREDIT') return true;
    if (normalizedDir == 'DEBIT') return false;
    if (amount < 0) return false;
    if (type == WalletTransactionType.adjustment) {
      return amount >= 0;
    }
    return type.isCredit;
  }

  factory WalletTransactionModel.fromJson(Map<String, dynamic> json) {
    double? parseNullableDouble(dynamic raw) {
      if (raw is num) return raw.toDouble();
      if (raw is String) return double.tryParse(raw.trim());
      return null;
    }

    return WalletTransactionModel(
      id: json['id']?.toString() ?? '',
      amount: parseNullableDouble(json['amount']) ?? 0.0,
      type: WalletTransactionType.fromCode(json['type']?.toString()),
      direction: json['direction']?.toString().toUpperCase(),
      description: (json['description'] ?? 'Biến động số dư').toString(),
      referenceId: json['referenceId']?.toString(),
      balanceAfter: parseNullableDouble(json['balanceAfter']),
      createdAt: json['createdAt'] != null
          ? (DateTime.tryParse(json['createdAt'].toString())?.toLocal() ??
                DateTime.now())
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
  final DateTime? acceptedAt;
  final DateTime? transferredAt;
  final DateTime? completedAt;
  final String? requestCode;
  final DateTime? disputeDeadline;
  final String? evidenceUrl;
  final String? disputeType;
  final String? disputeDescription;
  final String? disputeResolution;
  final DateTime? serverTime;
  final int? remainingDisputeSeconds;
  final DateTime? fetchedAt;
  final List<String> disputeEvidenceUrls;
  final String? disputeResolutionOutcome;
  final String? disputeResolutionEvidenceUrl;
  final DateTime? exceptionRequestedAt;
  final String? exceptionReason;
  final List<String> exceptionEvidenceUrls;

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
    this.acceptedAt,
    this.transferredAt,
    this.completedAt,
    this.requestCode,
    this.disputeDeadline,
    this.evidenceUrl,
    this.disputeType,
    this.disputeDescription,
    this.disputeResolution,
    this.serverTime,
    this.remainingDisputeSeconds,
    this.fetchedAt,
    this.disputeEvidenceUrls = const [],
    this.disputeResolutionOutcome,
    this.disputeResolutionEvidenceUrl,
    this.exceptionRequestedAt,
    this.exceptionReason,
    this.exceptionEvidenceUrls = const [],
  });

  Duration? get remainingDisputeDuration {
    if (status != WithdrawalStatus.awaitingReview) return null;
    if (remainingDisputeSeconds != null) {
      final elapsed = fetchedAt != null
          ? DateTime.now().difference(fetchedAt!).inSeconds
          : 0;
      final secs = remainingDisputeSeconds! - (elapsed > 0 ? elapsed : 0);
      return Duration(seconds: secs > 0 ? secs : 0);
    }
    if (disputeDeadline == null) return null;
    final offset = (serverTime != null && fetchedAt != null)
        ? serverTime!.difference(fetchedAt!)
        : Duration.zero;
    final diff = disputeDeadline!.difference(DateTime.now().add(offset));
    return diff.isNegative ? Duration.zero : diff;
  }

  bool get isWithin48hReview {
    final rem = remainingDisputeDuration;
    return rem != null && rem > Duration.zero;
  }

  factory WalletWithdrawalModel.fromJson(Map<String, dynamic> json) {
    DateTime? tryLocal(dynamic raw) {
      if (raw == null) return null;
      return DateTime.tryParse(raw.toString())?.toLocal();
    }

    List<String> parseUrlList(dynamic raw) {
      if (raw is List) {
        return raw
            .map((e) => e?.toString().trim() ?? '')
            .where((e) => e.isNotEmpty)
            .toList();
      }
      return const [];
    }

    return WalletWithdrawalModel(
      id: json['id']?.toString() ?? '',
      amount: (json['amount'] as num?)?.toDouble() ?? 0.0,
      bankCode: json['bankCode']?.toString() ?? '',
      bankName: json['bankName']?.toString(),
      accountNumber: json['accountNumber']?.toString() ?? '',
      accountHolderName: json['accountHolderName']?.toString() ?? '',
      status: WithdrawalStatus.fromCode(json['status']?.toString()),
      adminNote: json['adminNote']?.toString(),
      createdAt: tryLocal(json['createdAt']) ?? DateTime.now(),
      processedAt: tryLocal(json['processedAt'] ?? json['reviewedAt']),
      acceptedAt: tryLocal(json['acceptedAt']),
      transferredAt: tryLocal(json['transferredAt']),
      completedAt: tryLocal(json['completedAt']),
      requestCode: json['requestCode']?.toString(),
      disputeDeadline: tryLocal(json['disputeDeadline']),
      evidenceUrl: json['evidenceUrl']?.toString(),
      disputeType: json['disputeType']?.toString(),
      disputeDescription: json['disputeDescription']?.toString(),
      disputeResolution: json['disputeResolution']?.toString(),
      serverTime: tryLocal(json['serverTime']),
      remainingDisputeSeconds: (json['remainingDisputeSeconds'] as num?)?.toInt(),
      fetchedAt: DateTime.now(),
      disputeEvidenceUrls: parseUrlList(json['disputeEvidenceUrls']),
      disputeResolutionOutcome: json['disputeResolutionOutcome']?.toString(),
      disputeResolutionEvidenceUrl:
          json['disputeResolutionEvidenceUrl']?.toString(),
      exceptionRequestedAt: tryLocal(json['exceptionRequestedAt']),
      exceptionReason: json['exceptionReason']?.toString(),
      exceptionEvidenceUrls: parseUrlList(json['exceptionEvidenceUrls']),
    );
  }
}
