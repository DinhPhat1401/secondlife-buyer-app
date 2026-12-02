import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../../core/theme/app_colors.dart';
import '../../domain/wallet_models.dart';
import '../wallet_providers.dart';
import 'bank_account_history_timeline.dart';

/// Modal tìm kiếm ngân hàng độc lập, an toàn không bao giờ làm đóng nhầm sheet cha.
Future<SupportedBank?> showBankPickerSheet(
  BuildContext context, {
  required SupportedBank initialBank,
}) {
  return showModalBottomSheet<SupportedBank>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (pickerCtx) {
      String query = '';
      return StatefulBuilder(
        builder: (pickerCtx, setSheetState) {
          final q = query.trim().toLowerCase();
          final filtered = q.isEmpty
              ? SupportedBank.list
              : SupportedBank.list
                    .where(
                      (b) =>
                          b.shortName.toLowerCase().contains(q) ||
                          b.name.toLowerCase().contains(q) ||
                          b.code.toLowerCase().contains(q),
                    )
                    .toList();

          return Material(
            color: Colors.white,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
            clipBehavior: Clip.antiAlias,
            child: Container(
              height: MediaQuery.of(pickerCtx).size.height * 0.78,
              padding: EdgeInsets.only(
                left: 16,
                right: 16,
                top: 14,
                bottom: MediaQuery.of(pickerCtx).viewInsets.bottom + 12,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Expanded(
                        child: Text(
                          'Tìm & Chọn Ngân Hàng Nhận Tiền',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.pop(pickerCtx),
                        icon: const Icon(Icons.close),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  TextField(
                    autofocus: true,
                    onChanged: (v) => setSheetState(() => query = v),
                    decoration: InputDecoration(
                      hintText: 'Tìm theo tên ngân hàng, mã (VCB, TPB...) hoặc BIN...',
                      prefixIcon: const Icon(Icons.search, size: 20),
                      isDense: true,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Expanded(
                    child: filtered.isEmpty
                        ? const Center(
                            child: Text(
                              'Không tìm thấy ngân hàng phù hợp.',
                              style: TextStyle(color: Colors.grey),
                            ),
                          )
                        : ListView.separated(
                            itemCount: filtered.length,
                            separatorBuilder: (_, _) =>
                                const Divider(height: 1),
                            itemBuilder: (_, idx) {
                              final b = filtered[idx];
                              final selected = b.code == initialBank.code;
                              return ListTile(
                                dense: true,
                                selected: selected,
                                leading: const Icon(
                                  Icons.account_balance_outlined,
                                  size: 20,
                                ),
                                title: Text(
                                  b.shortName,
                                  style: TextStyle(
                                    fontWeight: selected
                                        ? FontWeight.bold
                                        : FontWeight.w600,
                                  ),
                                ),
                                subtitle: Text('${b.name} • BIN ${b.code}'),
                                trailing: selected
                                    ? const Icon(
                                        Icons.check_circle,
                                        color: Color(0xFF059669),
                                        size: 20,
                                      )
                                    : null,
                                onTap: () => Navigator.pop(pickerCtx, b),
                              );
                            },
                          ),
                  ),
                ],
              ),
            ),
          );
        },
      );
    },
  );
}

Future<bool?> showBankInfoWarningDialog(
  BuildContext context, {
  required String bankName,
  required String bankCode,
  required String accountNumber,
  required String accountHolderName,
}) {
  return showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      title: const Row(
        children: [
          Icon(Icons.warning_amber_rounded, color: Color(0xFFD97706)),
          SizedBox(width: 8),
          Expanded(
            child: Text(
              'Cảnh Báo Thông Tin Ngân Hàng',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              kOfficialBankWarningText,
              style: TextStyle(
                fontSize: 12.5,
                height: 1.45,
                color: Color(0xFF334155),
              ),
            ),
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Ngân hàng: $bankName ($bankCode)',
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Số tài khoản: $accountNumber',
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Chủ tài khoản: ${accountHolderName.toUpperCase()}',
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.bold,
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
          child: const Text('Xác nhận'),
        ),
      ],
    ),
  );
}

class SavedBankAccountsSheet extends ConsumerStatefulWidget {
  final bool initialShowHistory;

  const SavedBankAccountsSheet({super.key, this.initialShowHistory = false});

  static Future<SavedBankAccountModel?> show(
    BuildContext context, {
    bool initialShowHistory = false,
  }) {
    return showModalBottomSheet<SavedBankAccountModel>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) =>
          SavedBankAccountsSheet(initialShowHistory: initialShowHistory),
    );
  }

  @override
  ConsumerState<SavedBankAccountsSheet> createState() =>
      _SavedBankAccountsSheetState();
}

class _SavedBankAccountsSheetState
    extends ConsumerState<SavedBankAccountsSheet> {
  final _formKey = GlobalKey<FormState>();
  final _accountNumberCtrl = TextEditingController();
  final _accountHolderCtrl = TextEditingController();
  final _manualBankCtrl = TextEditingController();

  SupportedBank _selectedBank = SupportedBank.list[1]; // Vietcombank
  String? _editingAccountId;
  bool _isEditing = false;
  bool _showHistory = false;
  bool _isSaving = false;
  bool _isDeleting = false;

  @override
  void initState() {
    super.initState();
    _showHistory = widget.initialShowHistory;
    Future.microtask(
      () => ref
          .read(sellerWalletNotifierProvider.notifier)
          .loadSavedBankAccounts(),
    );
  }

  @override
  void dispose() {
    _accountNumberCtrl.dispose();
    _accountHolderCtrl.dispose();
    _manualBankCtrl.dispose();
    super.dispose();
  }

  void _openEditor(SavedBankAccountModel? existing) {
    setState(() {
      _isEditing = true;
      _editingAccountId = existing?.id;
      if (existing != null) {
        final matched = SupportedBank.findMatch(
          existing.bankCode,
          existing.bankName,
        );
        _selectedBank = matched ?? SupportedBank.list.last;
        _manualBankCtrl.text = matched == null ? existing.bankName : '';
        _accountNumberCtrl.text = existing.accountNumber;
        _accountHolderCtrl.text = existing.accountHolderName;
      } else {
        _selectedBank = SupportedBank.list[1];
        _manualBankCtrl.clear();
        _accountNumberCtrl.clear();
        _accountHolderCtrl.clear();
      }
    });
  }

  Future<void> _confirmDelete(SavedBankAccountModel account) async {
    if (_isDeleting) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Xóa tài khoản ngân hàng?'),
        content: Text(
          'Bạn có chắc muốn xóa tài khoản ${account.bankName} (${account.accountNumber}) khỏi danh sách đã lưu?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Xóa'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _isDeleting = true);
    final ok = await ref
        .read(sellerWalletNotifierProvider.notifier)
        .deleteBankAccount(account.id);
    if (!mounted) return;
    setState(() => _isDeleting = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? 'Đã xóa tài khoản ngân hàng thành công.'
              : 'Không thể xóa tài khoản ngân hàng lúc này.',
        ),
        backgroundColor: ok ? const Color(0xFF059669) : Colors.red.shade700,
      ),
    );
  }

  Future<void> _submitForm() async {
    if (_formKey.currentState?.validate() != true || _isSaving) return;
    final bankName = _selectedBank.code == 'MANUAL'
        ? _manualBankCtrl.text.trim()
        : _selectedBank.shortName;
    final bankCode = _selectedBank.apiBankCode;
    final accNo = _accountNumberCtrl.text.trim();
    final holder = _accountHolderCtrl.text.trim().toUpperCase();

    final confirmed = await showBankInfoWarningDialog(
      context,
      bankName: bankName,
      bankCode: bankCode,
      accountNumber: accNo,
      accountHolderName: holder,
    );
    if (confirmed != true || !mounted) return;

    setState(() => _isSaving = true);
    final notifier = ref.read(sellerWalletNotifierProvider.notifier);
    final isUpdate = _editingAccountId != null && _editingAccountId!.isNotEmpty;
    final ok = isUpdate
        ? await notifier.updateBankAccount(
            id: _editingAccountId!,
            bankCode: bankCode,
            bankName: bankName,
            accountNumber: accNo,
            accountHolderName: holder,
          )
        : await notifier.saveBankAccount(
            bankCode: bankCode,
            bankName: bankName,
            accountNumber: accNo,
            accountHolderName: holder,
          );
    if (!mounted) return;
    setState(() {
      _isSaving = false;
      if (ok) {
        _isEditing = false;
        _editingAccountId = null;
      }
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? (isUpdate
                    ? 'Đã cập nhật tài khoản ngân hàng thành công.'
                    : 'Đã lưu tài khoản mới. Thông tin tài khoản cũ đã được ghi vào lịch sử truy vết.')
              : 'Không thể lưu tài khoản ngân hàng. Vui lòng kiểm tra lại.',
        ),
        backgroundColor: ok ? const Color(0xFF059669) : Colors.red.shade700,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final walletState = ref.watch(sellerWalletNotifierProvider);
    final primary = walletState.defaultBankAccount;
    final history = walletState.bankAccountHistory;
    final dateFmt = DateFormat('dd/MM/yyyy HH:mm');

    return Material(
      color: Colors.white,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      clipBehavior: Clip.antiAlias,
      child: Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.88,
        ),
        padding: EdgeInsets.only(
          left: 18,
          right: 18,
          top: 16,
          bottom: MediaQuery.of(context).viewInsets.bottom + 20,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Tài Khoản Ngân Hàng Nhận Tiền',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          'Thông tin được khóa bảo vệ; mọi thay đổi đều lưu lịch sử truy vết giao dịch.',
                          style: TextStyle(
                            fontSize: 11.5,
                            color: Color(0xFF64748B),
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // Chế độ Khóa mặc định kèm biểu tượng Chỉnh sửa góc trên bên phải
              if (!_isEditing && primary != null)
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.primary, width: 1.4),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFECFDF5),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.lock_outline,
                                  size: 12,
                                  color: Color(0xFF047857),
                                ),
                                SizedBox(width: 4),
                                Text(
                                  'Đang khóa bảo vệ',
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.bold,
                                    color: Color(0xFF047857),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const Spacer(),
                          IconButton(
                            tooltip: 'Chỉnh sửa tài khoản ngân hàng',
                            visualDensity: VisualDensity.compact,
                            onPressed: _isDeleting
                                ? null
                                : () => _openEditor(primary),
                            icon: const Icon(
                              Icons.edit_outlined,
                              size: 20,
                              color: AppColors.primary,
                            ),
                          ),
                          IconButton(
                            tooltip: 'Xóa tài khoản ngân hàng',
                            visualDensity: VisualDensity.compact,
                            onPressed: _isDeleting
                                ? null
                                : () => _confirmDelete(primary),
                            icon: const Icon(
                              Icons.delete_outline_rounded,
                              size: 20,
                              color: Colors.red,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '${primary.bankName} (${primary.bankCode})',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'STK: ${primary.accountNumber}',
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        'Chủ TK: ${primary.accountHolderName}',
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: Color(0xFF475569),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Align(
                        alignment: Alignment.centerRight,
                        child: FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            visualDensity: VisualDensity.compact,
                          ),
                          onPressed: () => Navigator.pop(context, primary),
                          child: const Text(
                            'Áp dụng tài khoản này',
                            style: TextStyle(fontSize: 12),
                          ),
                        ),
                      ),
                    ],
                  ),
                )
              else if (!_isEditing && primary == null)
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Column(
                    children: [
                      const Icon(
                        Icons.account_balance_outlined,
                        size: 36,
                        color: Color(0xFF94A3B8),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Chưa thiết lập tài khoản ngân hàng nhận tiền',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 10),
                      FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.primary,
                        ),
                        onPressed: () => _openEditor(null),
                        icon: const Icon(Icons.add, size: 16),
                        label: const Text('Thiết lập tài khoản ngân hàng'),
                      ),
                    ],
                  ),
                ),

              // Form chỉnh sửa / lưu tài khoản ngân hàng mới (có nút Tìm kiếm ngân hàng)
              if (_isEditing)
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: const Color(0xFFCBD5E1)),
                  ),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          primary != null
                              ? 'Cập Nhật / Lưu Tài Khoản Ngân Hàng Mới'
                              : 'Thiết Lập Tài Khoản Ngân Hàng Nhận Tiền',
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 12),
                        InkWell(
                          borderRadius: BorderRadius.circular(10),
                          onTap: () async {
                            final chosen = await showBankPickerSheet(
                              context,
                              initialBank: _selectedBank,
                            );
                            if (chosen != null && mounted) {
                              setState(() => _selectedBank = chosen);
                            }
                          },
                          child: InputDecorator(
                            decoration: const InputDecoration(
                              labelText: 'Tìm & chọn ngân hàng thụ hưởng *',
                              border: OutlineInputBorder(),
                              isDense: true,
                              suffixIcon: Icon(Icons.search),
                            ),
                            child: Text(
                              '${_selectedBank.shortName} (${_selectedBank.name} · ${_selectedBank.code})',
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
                            controller: _manualBankCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Tên ngân hàng nhận *',
                              border: OutlineInputBorder(),
                              isDense: true,
                            ),
                            validator: (v) => v == null || v.trim().isEmpty
                                ? 'Vui lòng nhập tên ngân hàng'
                                : null,
                          ),
                        ],
                        const SizedBox(height: 10),
                        TextFormField(
                          controller: _accountNumberCtrl,
                          keyboardType: TextInputType.number,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                          ],
                          decoration: const InputDecoration(
                            labelText: 'Số tài khoản (6–30 chữ số) *',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                          validator: (v) {
                            final clean = v?.trim() ?? '';
                            if (clean.length < 6 || clean.length > 30) {
                              return 'Số tài khoản hợp lệ gồm từ 6 đến 30 chữ số';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 10),
                        TextFormField(
                          controller: _accountHolderCtrl,
                          textCapitalization: TextCapitalization.characters,
                          decoration: const InputDecoration(
                            labelText: 'Tên chủ tài khoản (VIẾT HOA) *',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                          validator: (v) => v == null || v.trim().length < 2
                              ? 'Vui lòng nhập tên chủ tài khoản'
                              : null,
                        ),
                        if (primary != null) ...[
                          const SizedBox(height: 8),
                          Text(
                            'Tài khoản cũ (${primary.bankName} • ${primary.accountNumber}) sẽ được giữ trong lịch sử truy vết giao dịch.',
                            style: const TextStyle(
                              fontSize: 11,
                              color: Color(0xFF64748B),
                            ),
                          ),
                        ],
                        const SizedBox(height: 12),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            TextButton(
                              onPressed: _isSaving
                                  ? null
                                  : () => setState(() => _isEditing = false),
                              child: const Text('Hủy'),
                            ),
                            const SizedBox(width: 8),
                            FilledButton(
                              style: FilledButton.styleFrom(
                                backgroundColor: AppColors.primary,
                              ),
                              onPressed: _isSaving ? null : _submitForm,
                              child: Text(
                                _isSaving
                                    ? 'Đang lưu...'
                                    : 'Kiểm tra & Lưu tài khoản mới',
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),

              // Mục Lịch sử truy vết ngân hàng cũ
              if (history.isNotEmpty) ...[
                const SizedBox(height: 12),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: () =>
                        setState(() => _showHistory = !_showHistory),
                    icon: const Icon(Icons.history, size: 16),
                    label: Text(
                      _showHistory
                          ? 'Thu gọn lịch sử tài khoản cũ'
                          : 'Xem lịch sử tài khoản ngân hàng cũ (${history.length})',
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
                ),
                if (_showHistory)
                  BankAccountHistoryTimeline(
                    items: history,
                    dateFormatter: dateFmt,
                    onCollapse: () => setState(() => _showHistory = false),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
