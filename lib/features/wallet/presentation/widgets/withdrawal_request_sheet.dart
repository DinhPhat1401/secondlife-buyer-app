import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../../core/theme/app_colors.dart';
import '../../domain/wallet_models.dart';
import '../wallet_providers.dart';
import 'saved_bank_accounts_sheet.dart';

class WithdrawalRequestSheet extends ConsumerStatefulWidget {
  final double availableBalance;

  const WithdrawalRequestSheet({super.key, required this.availableBalance});

  static Future<bool?> show(BuildContext context, double availableBalance) {
    return showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) =>
          WithdrawalRequestSheet(availableBalance: availableBalance),
    );
  }

  @override
  ConsumerState<WithdrawalRequestSheet> createState() =>
      _WithdrawalRequestSheetState();
}

class _WithdrawalRequestSheetState
    extends ConsumerState<WithdrawalRequestSheet> {
  final _formKey = GlobalKey<FormState>();
  final _amountController = TextEditingController();
  final _accountNumberController = TextEditingController();
  final _accountHolderController = TextEditingController();
  final _manualBankController = TextEditingController();

  SupportedBank _selectedBank = SupportedBank.list[1]; // Vietcombank
  String get _bankName => _selectedBank.code == 'MANUAL'
      ? _manualBankController.text.trim()
      : _selectedBank.shortName;

  bool _isEditingBank = false;
  bool _bankInfoConfirmed = false;
  bool _prefilledFromSaved = false;
  bool _isSavingBank = false;
  String? _customError;
  String? _pendingWithdrawalKey;

  @override
  void initState() {
    super.initState();
    _amountController.addListener(() {
      if (mounted) setState(() => _pendingWithdrawalKey = null);
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final s = ref.read(sellerWalletNotifierProvider);
      if (s.savedBankAccounts.isEmpty) {
        ref.read(sellerWalletNotifierProvider.notifier).loadSavedBankAccounts();
      }
    });
  }

  @override
  void dispose() {
    _amountController.dispose();
    _accountNumberController.dispose();
    _accountHolderController.dispose();
    _manualBankController.dispose();
    super.dispose();
  }

  void _applySavedAccount(SavedBankAccountModel acc) {
    final matched = SupportedBank.findMatch(acc.bankCode, acc.bankName);
    setState(() {
      _selectedBank = matched ?? SupportedBank.list.last;
      _manualBankController.text = matched == null ? acc.bankName : '';
      _accountNumberController.text = acc.accountNumber;
      _accountHolderController.text = acc.accountHolderName.toUpperCase();
      _isEditingBank = false;
      _bankInfoConfirmed = false;
      _pendingWithdrawalKey = null;
      _customError = null;
    });
  }

  void _setAmount(double amount) {
    final target = amount > widget.availableBalance
        ? widget.availableBalance
        : amount;
    _amountController.text = target.floor().toString();
    setState(() {
      _customError = null;
      _pendingWithdrawalKey = null;
    });
  }

  bool get _hasValidBankData =>
      _bankName.isNotEmpty &&
      _accountNumberController.text.trim().length >= 6 &&
      _accountNumberController.text.trim().length <= 30 &&
      _accountHolderController.text.trim().length >= 2;

  Future<void> _saveEditedBankAccount() async {
    if (!_hasValidBankData || _isSavingBank) {
      setState(() {
        _customError =
            'Vui lòng nhập đầy đủ ngân hàng, số tài khoản (6–30 chữ số) và tên chủ tài khoản.';
      });
      return;
    }
    final accNo = _accountNumberController.text.trim();
    final holder = _accountHolderController.text.trim().toUpperCase();
    final codeToSave = _selectedBank.apiBankCode;

    final warnAccepted = await showBankInfoWarningDialog(
      context,
      bankName: _bankName,
      bankCode: codeToSave,
      accountNumber: accNo,
      accountHolderName: holder,
    );
    if (warnAccepted != true || !mounted) return;

    setState(() {
      _isSavingBank = true;
      _customError = null;
    });
    final ok = await ref
        .read(sellerWalletNotifierProvider.notifier)
        .saveBankAccount(
          bankCode: codeToSave,
          bankName: _bankName,
          accountNumber: accNo,
          accountHolderName: holder,
        );
    if (!mounted) return;
    setState(() {
      _isSavingBank = false;
      if (ok) {
        _isEditingBank = false;
        _bankInfoConfirmed = true;
      } else {
        _customError = 'Không thể lưu tài khoản ngân hàng mới.';
      }
    });
  }

  Future<bool?> _showSummaryConfirmationDialog(
    BuildContext context, {
    required double amount,
    required double remainingBalance,
    required NumberFormat currencyFormatter,
  }) {
    return showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text(
          'Xác Nhận Tổng Hợp Yêu Cầu Rút Tiền',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Column(
                  children: [
                    _summaryRow(
                      'Số tiền yêu cầu rút:',
                      currencyFormatter.format(amount),
                      highlight: true,
                    ),
                    const Divider(height: 14),
                    _summaryRow(
                      'Số dư khả dụng còn lại:',
                      currencyFormatter.format(remainingBalance),
                    ),
                    const SizedBox(height: 6),
                    _summaryRow(
                      'Ngân hàng nhận tiền:',
                      '$_bankName (${_selectedBank.apiBankCode})',
                    ),
                    const SizedBox(height: 6),
                    _summaryRow(
                      'Số tài khoản:',
                      _accountNumberController.text.trim(),
                    ),
                    const SizedBox(height: 6),
                    _summaryRow(
                      'Tên chủ tài khoản:',
                      _accountHolderController.text.trim().toUpperCase(),
                    ),
                    const SizedBox(height: 6),
                    _summaryRow(
                      'Thời gian xử lý dự kiến:',
                      '1–3 ngày làm việc',
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFFBEB),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFFFDE68A)),
                ),
                child: const Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.warning_amber_rounded,
                      size: 16,
                      color: Color(0xFFD97706),
                    ),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '$kOfficialBankWarningText\n\nKhoản tiền rút sẽ được phong tỏa trong thời gian chờ xử lý.',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: Color(0xFF92400E),
                          height: 1.4,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Quay lại'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Gửi yêu cầu rút tiền'),
          ),
        ],
      ),
    );
  }

  Widget _summaryRow(String label, String value, {bool highlight = false}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Flexible(
          child: Text(
            label,
            style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
          ),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: TextStyle(
              fontSize: highlight ? 14 : 12.5,
              fontWeight: FontWeight.bold,
              color: highlight ? AppColors.primary : const Color(0xFF0F172A),
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final walletState = ref.watch(sellerWalletNotifierProvider);
    final available = walletState.wallet?.balance ?? widget.availableBalance;
    final reserved = walletState.wallet?.pendingBalance ?? 0.0;
    final total = available + reserved;
    final savedAccounts = walletState.savedBankAccounts;

    if (!_prefilledFromSaved && !_isEditingBank) {
      if (savedAccounts.isNotEmpty) {
        _prefilledFromSaved = true;
        final preferred = walletState.defaultBankAccount ?? savedAccounts.first;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && _accountNumberController.text.isEmpty) {
            _applySavedAccount(preferred);
          }
        });
      } else if (walletState.withdrawals.isNotEmpty && !walletState.isLoading) {
        final latest = walletState.withdrawals.first;
        if (latest.accountNumber.trim().isNotEmpty &&
            latest.accountHolderName.trim().isNotEmpty) {
          _prefilledFromSaved = true;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted && _accountNumberController.text.isEmpty) {
              _applySavedAccount(
                SavedBankAccountModel(
                  id: '',
                  bankCode: latest.bankCode,
                  bankName: latest.bankName ?? latest.bankCode,
                  accountNumber: latest.accountNumber,
                  accountHolderName: latest.accountHolderName,
                ),
              );
            }
          });
        }
      }
    }

    final currencyFormatter = NumberFormat.currency(
      locale: 'vi_VN',
      symbol: '₫',
      decimalDigits: 0,
    );

    final typedAmount = double.tryParse(_amountController.text.trim()) ?? 0.0;
    final isAmountValid = typedAmount >= 10000 && typedAmount <= available;
    final remainingBalance = isAmountValid ? (available - typedAmount) : null;

    return Material(
      color: Colors.white,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      clipBehavior: Clip.antiAlias,
      child: Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.92,
        ),
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom + 20,
          top: 18,
          left: 18,
          right: 18,
        ),
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Expanded(
                      child: Text(
                        'Yêu Cầu Rút Tiền Về Ngân Hàng',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(
                        Icons.close,
                        color: AppColors.textSecondary,
                      ),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ],
                ),
                const Text(
                  kWithdrawalProcessingNotice,
                  style: TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 12),

                // Tổng số dư, Số dư khả dụng, Số dư phong tỏa, Tối thiểu
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Column(
                    children: [
                      _summaryRow(
                        'Tổng số dư ví:',
                        currencyFormatter.format(total),
                      ),
                      const SizedBox(height: 4),
                      _summaryRow(
                        'Số dư khả dụng:',
                        currencyFormatter.format(available),
                        highlight: true,
                      ),
                      if (reserved > 0) ...[
                        const SizedBox(height: 4),
                        _summaryRow(
                          'Đang chờ xử lý (phong tỏa):',
                          currencyFormatter.format(reserved),
                        ),
                      ],
                      const Divider(height: 12),
                      _summaryRow('Số tiền rút tối thiểu:', '10.000 ₫'),
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                // Bước 1: Số tiền muốn rút + dự kiến còn lại
                const Text(
                  'Bước 1: Số tiền muốn rút (VND nguyên)',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 6),
                TextFormField(
                  controller: _amountController,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: InputDecoration(
                    hintText: 'Tối thiểu 10.000 ₫',
                    prefixIcon: const Icon(
                      Icons.monetization_on_outlined,
                      color: AppColors.primary,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                  ),
                  validator: (val) {
                    if (val == null || val.trim().isEmpty) {
                      return 'Vui lòng nhập số tiền cần rút';
                    }
                    final amount = double.tryParse(val) ?? 0.0;
                    if (amount < 10000) {
                      return 'Số tiền rút tối thiểu là 10.000 VND';
                    }
                    if (amount > available) {
                      return 'Số tiền vượt quá số dư khả dụng (${currencyFormatter.format(available)})';
                    }
                    return null;
                  },
                ),
                if (remainingBalance != null) ...[
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFECFDF5),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFFA7F3D0)),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Flexible(
                          child: Text(
                            'Số dư khả dụng dự kiến còn lại:',
                            style: TextStyle(
                              fontSize: 12,
                              color: Color(0xFF065F46),
                            ),
                          ),
                        ),
                        Text(
                          currencyFormatter.format(remainingBalance),
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF047857),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    ActionChip(
                      label: const Text('200k', style: TextStyle(fontSize: 12)),
                      onPressed: () => _setAmount(200000),
                    ),
                    ActionChip(
                      label: const Text('500k', style: TextStyle(fontSize: 12)),
                      onPressed: () => _setAmount(500000),
                    ),
                    ActionChip(
                      label: const Text(
                        '1 Triệu',
                        style: TextStyle(fontSize: 12),
                      ),
                      onPressed: () => _setAmount(1000000),
                    ),
                    ActionChip(
                      label: const Text(
                        'Rút tất cả',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: AppColors.primary,
                        ),
                      ),
                      onPressed: () => _setAmount(available),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                // Bước 2: Thẻ tài khoản ngân hàng bị KHÓA + icon Chỉnh sửa góc trên bên phải
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Flexible(
                      child: Text(
                        'Bước 2: Tài khoản ngân hàng nhận tiền',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    if (walletState.bankAccountHistory.isNotEmpty)
                      TextButton.icon(
                        style: TextButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                        ),
                        onPressed: () async {
                          final chosen = await SavedBankAccountsSheet.show(
                            context,
                            initialShowHistory: true,
                          );
                          if (chosen != null && mounted) {
                            _applySavedAccount(chosen);
                          }
                        },
                        icon: const Icon(Icons.history, size: 15),
                        label: const Text(
                          'Lịch sử TK cũ',
                          style: TextStyle(fontSize: 12),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 6),

                if (!_isEditingBank)
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: const Color(0xFFCBD5E1)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: _hasValidBankData
                                    ? const Color(0xFFECFDF5)
                                    : const Color(0xFFFFFBEB),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.lock_outline,
                                    size: 12,
                                    color: _hasValidBankData
                                        ? const Color(0xFF047857)
                                        : const Color(0xFFB45309),
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    _hasValidBankData
                                        ? 'Đã khóa bảo vệ'
                                        : 'Chưa thiết lập',
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.bold,
                                      color: _hasValidBankData
                                          ? const Color(0xFF047857)
                                          : const Color(0xFFB45309),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const Spacer(),
                            OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                visualDensity: VisualDensity.compact,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                side: const BorderSide(
                                  color: Color(0xFFCBD5E1),
                                ),
                                foregroundColor: const Color(0xFF334155),
                              ),
                              onPressed: () =>
                                  setState(() => _isEditingBank = true),
                              icon: const Icon(
                                Icons.edit_outlined,
                                size: 15,
                                color: AppColors.primary,
                              ),
                              label: const Text(
                                'Chỉnh sửa',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        if (_hasValidBankData) ...[
                          Text(
                            '$_bankName (${_selectedBank.code})',
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'STK: ${_accountNumberController.text.trim()}',
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            'Chủ TK: ${_accountHolderController.text.trim().toUpperCase()}',
                            style: const TextStyle(
                              fontSize: 12,
                              color: Color(0xFF475569),
                            ),
                          ),
                        ] else ...[
                          const Text(
                            'Chưa có thông tin tài khoản ngân hàng nhận tiền.',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF334155),
                            ),
                          ),
                          const SizedBox(height: 2),
                          const Text(
                            'Nhấn nút Chỉnh sửa ở góc trên bên phải để thêm tài khoản ngân hàng.',
                            style: TextStyle(
                              fontSize: 11.5,
                              color: Color(0xFF64748B),
                            ),
                          ),
                        ],
                      ],
                    ),
                  )
                else
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: const Color(0xFFCBD5E1)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Flexible(
                              child: Text(
                                savedAccounts.isNotEmpty || _hasValidBankData
                                    ? 'Chỉnh Sửa / Lưu Tài Khoản Mới'
                                    : 'Thiết Lập Tài Khoản Nhận Tiền',
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                            TextButton(
                              onPressed: () {
                                if (savedAccounts.isNotEmpty) {
                                  _applySavedAccount(
                                    walletState.defaultBankAccount ??
                                        savedAccounts.first,
                                  );
                                } else {
                                  setState(() => _isEditingBank = false);
                                }
                              },
                              child: const Text(
                                'Hủy sửa',
                                style: TextStyle(fontSize: 12),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: () async {
                            final chosen = await showBankPickerSheet(
                              context,
                              initialBank: _selectedBank,
                            );
                            if (chosen != null && mounted) {
                              setState(() {
                                _selectedBank = chosen;
                                _bankInfoConfirmed = false;
                                _pendingWithdrawalKey = null;
                              });
                            }
                          },
                          child: InputDecorator(
                            decoration: InputDecoration(
                              labelText: 'Tìm & chọn ngân hàng thụ hưởng *',
                              suffixIcon: const Icon(Icons.search),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            child: Text(
                              '${_selectedBank.shortName} · ${_selectedBank.code}',
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                        if (_selectedBank.code == 'MANUAL') ...[
                          const SizedBox(height: 10),
                          TextFormField(
                            controller: _manualBankController,
                            decoration: const InputDecoration(
                              labelText: 'Tên ngân hàng nhận *',
                              border: OutlineInputBorder(),
                            ),
                            onChanged: (_) {
                              _bankInfoConfirmed = false;
                              _pendingWithdrawalKey = null;
                            },
                            validator: (value) =>
                                value == null || value.trim().isEmpty
                                ? 'Vui lòng nhập tên ngân hàng'
                                : null,
                          ),
                        ],
                        const SizedBox(height: 10),
                        TextFormField(
                          controller: _accountNumberController,
                          keyboardType: TextInputType.number,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                          ],
                          onChanged: (_) {
                            _bankInfoConfirmed = false;
                            _pendingWithdrawalKey = null;
                          },
                          decoration: InputDecoration(
                            labelText: 'Số tài khoản ngân hàng *',
                            hintText: 'Nhập 6 - 30 chữ số',
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        TextFormField(
                          controller: _accountHolderController,
                          textCapitalization: TextCapitalization.characters,
                          onChanged: (_) {
                            _bankInfoConfirmed = false;
                            _pendingWithdrawalKey = null;
                          },
                          decoration: InputDecoration(
                            labelText: 'Tên chủ tài khoản (VIẾT HOA) *',
                            hintText: 'VD: NGUYEN VAN A',
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Tài khoản ngân hàng cũ vẫn được lưu lại để đối soát lịch sử giao dịch.',
                          style: TextStyle(
                            fontSize: 11,
                            color: Color(0xFF64748B),
                          ),
                        ),
                        const SizedBox(height: 10),
                        Align(
                          alignment: Alignment.centerRight,
                          child: FilledButton(
                            style: FilledButton.styleFrom(
                              backgroundColor: AppColors.primary,
                            ),
                            onPressed: _isSavingBank
                                ? null
                                : _saveEditedBankAccount,
                            child: Text(
                              _isSavingBank
                                  ? 'Đang lưu...'
                                  : 'Kiểm tra & Lưu tài khoản mới',
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                if (_customError != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    _customError!,
                    style: const TextStyle(
                      color: AppColors.error,
                      fontSize: 12,
                    ),
                  ),
                ],
                const SizedBox(height: 16),

                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed:
                      walletState.isSubmittingWithdrawal || _isEditingBank
                      ? null
                      : () async {
                          if (_formKey.currentState?.validate() != true) return;
                          if (!_hasValidBankData) {
                            setState(() {
                              _customError =
                                  'Vui lòng thiết lập tài khoản ngân hàng nhận tiền hợp lệ.';
                            });
                            return;
                          }
                          final amount = double.parse(
                            _amountController.text.trim(),
                          );

                          final bankCode = _selectedBank.apiBankCode;

                          final summaryAccepted =
                              await _showSummaryConfirmationDialog(
                                context,
                                amount: amount,
                                remainingBalance: available - amount,
                                currencyFormatter: currencyFormatter,
                              );
                          if (summaryAccepted != true || !context.mounted) {
                            return;
                          }
                          if (!_bankInfoConfirmed) {
                            setState(() => _bankInfoConfirmed = true);
                          }

                          Map<String, String> confirmation;
                          try {
                            confirmation = await ref
                                .read(walletRepositoryProvider)
                                .getWithdrawalBankConfirmation();
                          } catch (e) {
                            if (context.mounted) {
                              final message =
                                  'Không thể tải xác nhận cảnh báo ngân hàng: $e';
                              setState(() => _customError = message);
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(message),
                                  backgroundColor: AppColors.error,
                                ),
                              );
                            }
                            return;
                          }

                          _pendingWithdrawalKey ??= DateTime.now()
                              .microsecondsSinceEpoch
                              .toString();
                          final success = await ref
                              .read(sellerWalletNotifierProvider.notifier)
                              .requestWithdrawal(
                                amount: amount,
                                bankCode: bankCode,
                                bankName: _bankName,
                                accountNumber: _accountNumberController.text
                                    .trim(),
                                accountHolderName: _accountHolderController.text
                                    .trim(),
                                idempotencyKey: _pendingWithdrawalKey!,
                                warningVersion: confirmation['version'] ?? '',
                              );
                          if (context.mounted) {
                            if (success) {
                              _pendingWithdrawalKey = null;
                              Navigator.pop(context, true);
                            } else {
                              setState(() {
                                _customError =
                                    ref
                                        .read(sellerWalletNotifierProvider)
                                        .errorMessage ??
                                    'Gửi yêu cầu rút tiền thất bại.';
                              });
                            }
                          }
                        },
                  child: walletState.isSubmittingWithdrawal
                      ? const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(
                            color: Colors.white,
                            strokeWidth: 2,
                          ),
                        )
                      : Text(
                          _isEditingBank
                              ? 'Hãy Lưu Tài Khoản Ngân Hàng Trước Khi Gửi'
                              : 'Gửi Yêu Cầu Rút Tiền',
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
