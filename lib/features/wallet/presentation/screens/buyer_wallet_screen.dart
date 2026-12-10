import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import '../../../../core/theme/app_colors.dart';
import '../../domain/wallet_models.dart';
import '../wallet_providers.dart';
import '../widgets/saved_bank_accounts_sheet.dart';
import '../widgets/vietqr_deposit_sheet.dart';
import '../widgets/withdrawal_request_sheet.dart';
import '../widgets/withdrawal_status_timeline.dart';

class BuyerWalletScreen extends ConsumerStatefulWidget {
  final String? initialWithdrawalId;

  const BuyerWalletScreen({super.key, this.initialWithdrawalId});

  @override
  ConsumerState<BuyerWalletScreen> createState() => _BuyerWalletScreenState();
}

class _BuyerWalletScreenState extends ConsumerState<BuyerWalletScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: 2,
      vsync: this,
      initialIndex: widget.initialWithdrawalId != null ? 1 : 0,
    );
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  String _formatRemaining48h(WalletWithdrawalModel wd) {
    final diff = wd.remainingDisputeDuration;
    if (diff == null || diff <= Duration.zero) {
      return 'Đã hết hạn báo cáo 48 giờ';
    }
    final hours = diff.inHours;
    final mins = diff.inMinutes.remainder(60);
    return 'Còn $hours giờ $mins phút để kiểm tra & báo lỗi';
  }

  Widget _buildNetworkEvidenceWrap(List<String> urls) {
    if (urls.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: urls
            .map(
              (url) => ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Image.network(
                  url,
                  width: 64,
                  height: 64,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => Container(
                    width: 64,
                    height: 64,
                    color: const Color(0xFFF1F5F9),
                    child: const Icon(
                      Icons.broken_image_outlined,
                      size: 20,
                      color: Colors.grey,
                    ),
                  ),
                ),
              ),
            )
            .toList(),
      ),
    );
  }

  Future<void> _openWithdrawalDetailSheet(
    WalletWithdrawalModel wd,
    NumberFormat currencyFormatter,
    DateFormat dateFormatter,
  ) async {
    final repo = ref.read(walletRepositoryProvider);
    final historyFuture = repo.getWithdrawalHistory(wd.id);
    final Future<Uint8List?>? evidenceFuture = wd.evidenceUrl != null
        ? repo.getWithdrawalEvidenceBytes(wd.evidenceUrl!)
        : null;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(ctx).size.height * 0.85,
        ),
        padding: const EdgeInsets.all(18),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      'Chi Tiết Yêu Cầu #${wd.requestCode ?? (wd.id.length > 8 ? wd.id.substring(0, 8) : wd.id)}',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(ctx),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              const Divider(),
              _detailRow('Số tiền rút:', currencyFormatter.format(wd.amount)),
              _detailRow(
                'Ngân hàng nhận:',
                '${wd.bankName ?? wd.bankCode} (${wd.bankCode})',
              ),
              _detailRow('Số tài khoản:', wd.accountNumber),
              _detailRow('Tên chủ tài khoản:', wd.accountHolderName),
              _detailRow('Trạng thái:', wd.status.label),
              _detailRow('Thời điểm gửi:', dateFormatter.format(wd.createdAt)),
              if (wd.transferredAt != null)
                _detailRow(
                  'Xác nhận chuyển khoản:',
                  dateFormatter.format(wd.transferredAt!),
                ),
              if (wd.disputeDeadline != null)
                _detailRow(
                  'Hạn báo cáo lỗi (48h):',
                  dateFormatter.format(wd.disputeDeadline!),
                ),
              if (wd.disputeType != null) ...[
                const SizedBox(height: 8),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFF7ED),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFFFED7AA)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Báo cáo lỗi: ${kWithdrawalDisputeTypes[wd.disputeType] ?? 'Vấn đề khác'}',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF9A3412),
                        ),
                      ),
                      if (wd.disputeDescription != null)
                        Text(
                          wd.disputeDescription!,
                          style: const TextStyle(fontSize: 12),
                        ),
                      _buildNetworkEvidenceWrap(wd.disputeEvidenceUrls),
                      if (wd.disputeResolutionOutcome != null) ...[
                        const SizedBox(height: 6),
                        Text(
                          'Phương án xử lý: ${kWithdrawalResolutionOutcomes[wd.disputeResolutionOutcome] ?? 'Đang xử lý'}',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF065F46),
                          ),
                        ),
                      ],
                      if (wd.disputeResolution != null)
                        Text(
                          'Kết quả xử lý: ${wd.disputeResolution!}',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF065F46),
                          ),
                        ),
                      if (wd.disputeResolutionEvidenceUrl != null &&
                          wd.disputeResolutionEvidenceUrl!.isNotEmpty)
                        _buildNetworkEvidenceWrap([
                          wd.disputeResolutionEvidenceUrl!,
                        ]),
                    ],
                  ),
                ),
              ],
              if (wd.exceptionRequestedAt != null) ...[
                const SizedBox(height: 8),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFEEF2FF),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFFC7D2FE)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Yêu cầu hỗ trợ ngoại lệ (${dateFormatter.format(wd.exceptionRequestedAt!)})',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF3730A3),
                        ),
                      ),
                      if (wd.exceptionReason != null &&
                          wd.exceptionReason!.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                            wd.exceptionReason!,
                            style: const TextStyle(fontSize: 12),
                          ),
                        ),
                      const Padding(
                        padding: EdgeInsets.only(top: 4),
                        child: Text(
                          'Đang chờ Admin/Manager xem xét thủ công (không tự động hoàn tiền).',
                          style: TextStyle(
                            fontSize: 11,
                            color: Color(0xFF4338CA),
                          ),
                        ),
                      ),
                      _buildNetworkEvidenceWrap(wd.exceptionEvidenceUrls),
                    ],
                  ),
                ),
              ],
              if (evidenceFuture != null) ...[
                const SizedBox(height: 12),
                const Text(
                  'Ảnh minh chứng giao dịch chuyển khoản:',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 6),
                FutureBuilder<Uint8List?>(
                  future: evidenceFuture,
                  builder: (_, snap) {
                    if (snap.connectionState == ConnectionState.waiting) {
                      return const Padding(
                        padding: EdgeInsets.all(16),
                        child: Center(child: CircularProgressIndicator()),
                      );
                    }
                    if (snap.data == null) {
                      return const Text(
                        'Chưa thể hiển thị ảnh minh chứng.',
                        style: TextStyle(fontSize: 12, color: Colors.grey),
                      );
                    }
                    return ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Image.memory(
                        snap.data!,
                        height: 220,
                        width: double.infinity,
                        fit: BoxFit.contain,
                      ),
                    );
                  },
                ),
              ],
              const SizedBox(height: 12),
              const Text(
                'Lịch sử cập nhật trạng thái:',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 6),
              FutureBuilder<List<WithdrawalStatusHistoryModel>>(
                future: historyFuture,
                builder: (_, snap) {
                  final items = snap.data ?? const [];
                  if (snap.connectionState == ConnectionState.waiting) {
                    return const Padding(
                      padding: EdgeInsets.all(12),
                      child: Center(child: CircularProgressIndicator()),
                    );
                  }
                  if (items.isEmpty) {
                    return const Text(
                      'Chưa có lịch sử chuyển trạng thái chi tiết.',
                      style: TextStyle(fontSize: 12, color: Colors.grey),
                    );
                  }
                  return WithdrawalStatusTimeline(
                    items: items,
                    dateFormatter: dateFormatter,
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _detailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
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
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _reportWithdrawalIssue(WalletWithdrawalModel withdrawal) async {
    String selected = kWithdrawalDisputeTypes.keys.first;
    final description = TextEditingController();
    String? descriptionError;
    final evidenceUrls = <String>[];
    bool uploading = false;
    final picker = ImagePicker();

    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text(
            'Báo Cáo Vấn Đề Chuyển Khoản',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: selected,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Loại vấn đề gặp phải *',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                  items: kWithdrawalDisputeTypes.entries
                      .map(
                        (e) => DropdownMenuItem(
                          value: e.key,
                          child: Text(
                            e.value,
                            style: const TextStyle(fontSize: 12.5),
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setDialogState(() => selected = v);
                  },
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: description,
                  maxLines: 4,
                  onChanged: (_) {
                    if (descriptionError != null) {
                      setDialogState(() => descriptionError = null);
                    }
                  },
                  decoration: InputDecoration(
                    labelText: 'Mô tả chi tiết vấn đề *',
                    border: const OutlineInputBorder(),
                    errorText: descriptionError,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Ảnh minh chứng sao kê (tối đa 3 ảnh, không bắt buộc)',
                  style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    for (int i = 0; i < evidenceUrls.length; i++)
                      Stack(
                        clipBehavior: Clip.none,
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: Image.network(
                              evidenceUrls[i],
                              width: 56,
                              height: 56,
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) => Container(
                                width: 56,
                                height: 56,
                                color: const Color(0xFFF1F5F9),
                                child: const Icon(Icons.image_outlined, size: 18),
                              ),
                            ),
                          ),
                          Positioned(
                            top: -6,
                            right: -6,
                            child: InkWell(
                              onTap: () => setDialogState(
                                () => evidenceUrls.removeAt(i),
                              ),
                              child: const CircleAvatar(
                                radius: 10,
                                backgroundColor: Colors.red,
                                child: Icon(
                                  Icons.close,
                                  size: 12,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    if (evidenceUrls.length < 3)
                      OutlinedButton.icon(
                        onPressed: uploading
                            ? null
                            : () async {
                                final file = await picker.pickImage(
                                  source: ImageSource.gallery,
                                  imageQuality: 82,
                                );
                                if (file == null || !ctx.mounted) return;
                                setDialogState(() => uploading = true);
                                try {
                                  final url = await ref
                                      .read(sellerWalletNotifierProvider.notifier)
                                      .uploadDisputeEvidenceImage(file.path);
                                  if (!ctx.mounted) return;
                                  setDialogState(() => evidenceUrls.add(url));
                                } catch (_) {
                                  if (!ctx.mounted) return;
                                  setDialogState(() {
                                    descriptionError =
                                        'Không thể tải ảnh minh chứng lên. Vui lòng thử lại.';
                                  });
                                } finally {
                                  if (ctx.mounted) {
                                    setDialogState(() => uploading = false);
                                  }
                                }
                              },
                        icon: uploading
                            ? const SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.add_photo_alternate_outlined, size: 16),
                        label: const Text('Thêm ảnh', style: TextStyle(fontSize: 12)),
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                const Text(
                  'Không nhập mật khẩu hoặc mã OTP ngân hàng.',
                  style: TextStyle(fontSize: 11, color: Colors.grey),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Đóng'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
              onPressed: uploading
                  ? null
                  : () {
                      final clean = description.text.trim();
                      if (clean.isEmpty) {
                        setDialogState(() {
                          descriptionError =
                              'Vui lòng nhập mô tả chi tiết vấn đề.';
                        });
                        return;
                      }
                      Navigator.pop(ctx, {
                        'type': selected,
                        'description': clean,
                        'evidenceUrls': List<String>.from(evidenceUrls),
                      });
                    },
              child: const Text('Gửi báo cáo'),
            ),
          ],
        ),
      ),
    );
    if (result != null && mounted) {
      if (result['type'] == 'NOT_RECEIVED') {
        final confirmBankDelay = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text(
              'Lưu ý thời gian xử lý giao dịch ngân hàng',
              style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.bold),
            ),
            content: const Text(
              'Có thể ngân hàng đang xử lý giao dịch, vui lòng chờ thêm hoặc xác nhận báo cáo lỗi.',
              style: TextStyle(fontSize: 13),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Chờ thêm'),
              ),
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Xác nhận báo cáo lỗi'),
              ),
            ],
          ),
        );
        if (confirmBankDelay != true || !mounted) {
          description.dispose();
          return;
        }
      }
      final ok = await ref
          .read(sellerWalletNotifierProvider.notifier)
          .reportWithdrawalIssue(
            withdrawalId: withdrawal.id,
            type: result['type'] as String,
            description: result['description'] as String,
            evidenceUrls:
                (result['evidenceUrls'] as List<String>?) ?? const [],
          );
      if (mounted) {
        final err = ref.read(sellerWalletNotifierProvider).errorMessage;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              ok
                  ? 'Báo cáo đã được ghi nhận và đang chờ bộ phận phụ trách xử lý.'
                  : (err ?? 'Không thể gửi báo cáo vấn đề. Vui lòng thử lại.'),
            ),
          ),
        );
      }
    }
    description.dispose();
  }

  Future<void> _requestWithdrawalException(
    WalletWithdrawalModel withdrawal,
  ) async {
    final reasonCtrl = TextEditingController();
    String? reasonError;
    final evidenceUrls = <String>[];
    bool uploading = false;
    final picker = ImagePicker();

    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text(
            'Yêu Cầu Hỗ Trợ Ngoại Lệ',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFFBEB),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFFFDE68A)),
                  ),
                  child: const Text(
                    'Giao dịch đã hoàn tất sau thời hạn đối soát 48 giờ. Yêu cầu ngoại lệ sẽ được chuyển đến Admin/Manager xem xét thủ công và không tự động hoàn tiền.',
                    style: TextStyle(fontSize: 11.5, color: Color(0xFF92400E)),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: reasonCtrl,
                  maxLines: 4,
                  onChanged: (_) {
                    if (reasonError != null) {
                      setDialogState(() => reasonError = null);
                    }
                  },
                  decoration: InputDecoration(
                    labelText: 'Lý do cần hỗ trợ ngoại lệ *',
                    border: const OutlineInputBorder(),
                    errorText: reasonError,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    for (int i = 0; i < evidenceUrls.length; i++)
                      Stack(
                        clipBehavior: Clip.none,
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: Image.network(
                              evidenceUrls[i],
                              width: 56,
                              height: 56,
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) => Container(
                                width: 56,
                                height: 56,
                                color: const Color(0xFFF1F5F9),
                                child: const Icon(Icons.image_outlined, size: 18),
                              ),
                            ),
                          ),
                          Positioned(
                            top: -6,
                            right: -6,
                            child: InkWell(
                              onTap: () => setDialogState(
                                () => evidenceUrls.removeAt(i),
                              ),
                              child: const CircleAvatar(
                                radius: 10,
                                backgroundColor: Colors.red,
                                child: Icon(
                                  Icons.close,
                                  size: 12,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    if (evidenceUrls.length < 3)
                      OutlinedButton.icon(
                        onPressed: uploading
                            ? null
                            : () async {
                                final file = await picker.pickImage(
                                  source: ImageSource.gallery,
                                  imageQuality: 82,
                                );
                                if (file == null || !ctx.mounted) return;
                                setDialogState(() => uploading = true);
                                try {
                                  final url = await ref
                                      .read(sellerWalletNotifierProvider.notifier)
                                      .uploadDisputeEvidenceImage(
                                        file.path,
                                        folder:
                                            'secondlife/withdrawals/exceptions',
                                      );
                                  if (!ctx.mounted) return;
                                  setDialogState(() => evidenceUrls.add(url));
                                } catch (_) {
                                  if (!ctx.mounted) return;
                                  setDialogState(() {
                                    reasonError =
                                        'Không thể tải ảnh minh chứng lên. Vui lòng thử lại.';
                                  });
                                } finally {
                                  if (ctx.mounted) {
                                    setDialogState(() => uploading = false);
                                  }
                                }
                              },
                        icon: uploading
                            ? const SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.add_photo_alternate_outlined, size: 16),
                        label: const Text('Thêm ảnh', style: TextStyle(fontSize: 12)),
                      ),
                  ],
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Đóng'),
            ),
            FilledButton(
              onPressed: uploading
                  ? null
                  : () {
                      final clean = reasonCtrl.text.trim();
                      if (clean.isEmpty) {
                        setDialogState(() {
                          reasonError =
                              'Vui lòng nhập lý do cần hỗ trợ ngoại lệ.';
                        });
                        return;
                      }
                      Navigator.pop(ctx, {
                        'reason': clean,
                        'evidenceUrls': List<String>.from(evidenceUrls),
                      });
                    },
              child: const Text('Gửi yêu cầu'),
            ),
          ],
        ),
      ),
    );
    if (result != null && mounted) {
      final ok = await ref
          .read(sellerWalletNotifierProvider.notifier)
          .requestWithdrawalException(
            withdrawalId: withdrawal.id,
            reason: result['reason'] as String,
            evidenceUrls:
                (result['evidenceUrls'] as List<String>?) ?? const [],
          );
      if (mounted) {
        final err = ref.read(sellerWalletNotifierProvider).errorMessage;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              ok
                  ? 'Yêu cầu hỗ trợ ngoại lệ đã được ghi nhận để Admin/Manager xem xét.'
                  : (err ?? 'Không thể gửi yêu cầu hỗ trợ ngoại lệ lúc này.'),
            ),
          ),
        );
      }
    }
    reasonCtrl.dispose();
  }

  Future<void> _cancelWithdrawal(WalletWithdrawalModel withdrawal) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hủy yêu cầu rút tiền?'),
        content: const Text(
          'Số tiền đang phong tỏa sẽ được cộng lại ngay vào số dư khả dụng nếu yêu cầu chưa được nhân viên tiếp nhận.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Quay lại'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red.shade700),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Hủy yêu cầu'),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      final ok = await ref
          .read(sellerWalletNotifierProvider.notifier)
          .cancelWithdrawal(withdrawal.id);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              ok
                  ? 'Đã hủy yêu cầu rút tiền và giải phóng số dư.'
                  : 'Chỉ yêu cầu đang chờ tiếp nhận mới có thể hủy.',
            ),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final walletState = ref.watch(sellerWalletNotifierProvider);
    final wallet = walletState.wallet;
    final currencyFormatter = NumberFormat.currency(
      locale: 'vi_VN',
      symbol: '₫',
      decimalDigits: 0,
    );
    final dateFormatter = DateFormat('dd/MM/yyyy HH:mm');
    final hideBalance = ref.watch(hideWalletBalanceProvider);

    return Scaffold(
      backgroundColor: const Color(0xFFF9F7F5),
      appBar: AppBar(
        title: const Text(
          'Ví Ký Quỹ & Rút Tiền',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            tooltip: 'Danh bạ ngân hàng',
            icon: const Icon(Icons.account_balance_outlined),
            onPressed: () => SavedBankAccountsSheet.show(context),
          ),
          IconButton(
            tooltip: 'Làm mới',
            icon: const Icon(Icons.refresh),
            onPressed: () =>
                ref.read(sellerWalletNotifierProvider.notifier).loadWalletData(),
          ),
        ],
      ),
      body: walletState.isLoading && wallet == null
          ? const Center(child: CircularProgressIndicator())
          : wallet == null && walletState.errorMessage != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.error_outline,
                      size: 48,
                      color: AppColors.error,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      walletState.errorMessage!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: AppColors.textSecondary),
                    ),
                    const SizedBox(height: 16),
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: Colors.white,
                      ),
                      onPressed: () => ref
                          .read(sellerWalletNotifierProvider.notifier)
                          .loadWalletData(),
                      icon: const Icon(Icons.refresh, size: 18),
                      label: const Text('Thử lại'),
                    ),
                  ],
                ),
              ),
            )
          : NestedScrollView(
              headerSliverBuilder: (context, innerBoxIsScrolled) => [
                SliverToBoxAdapter(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (walletState.errorMessage != null)
                        Container(
                          margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFEF2F2),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: const Color(0xFFFECACA)),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.error_outline,
                                color: AppColors.error,
                                size: 18,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  walletState.errorMessage!,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: Color(0xFF991B1B),
                                  ),
                                ),
                              ),
                              TextButton(
                                onPressed: () => ref
                                    .read(sellerWalletNotifierProvider.notifier)
                                    .loadWalletData(),
                                child: const Text('Thử lại'),
                              ),
                            ],
                          ),
                        ),
                      Padding(
                        padding: const EdgeInsets.all(16.0),
                        child: Container(
                          padding: const EdgeInsets.all(20),
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [Color(0xFF2C3E50), Color(0xFF1A252F)],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  const Flexible(
                                    child: Text(
                                      'VÍ ĐIỆN TỬ SECONDLIFE',
                                      style: TextStyle(
                                        color: Colors.white70,
                                        fontSize: 11,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                  IconButton(
                                    constraints: const BoxConstraints(),
                                    padding: EdgeInsets.zero,
                                    icon: Icon(
                                      hideBalance
                                          ? Icons.visibility_off_outlined
                                          : Icons.visibility_outlined,
                                      color: Colors.white70,
                                      size: 20,
                                    ),
                                    onPressed: () => ref
                                        .read(
                                          hideWalletBalanceProvider.notifier,
                                        )
                                        .toggle(),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              const Text(
                                'Số dư khả dụng',
                                style: TextStyle(
                                  color: Colors.white70,
                                  fontSize: 12.5,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                hideBalance
                                    ? '•••••••• ₫'
                                    : currencyFormatter.format(
                                        wallet?.balance ?? 0,
                                      ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 27,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 14),
                              const Divider(color: Colors.white24, height: 1),
                              const SizedBox(height: 12),
                              Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        const Text(
                                          'Đang chờ xử lý / phong tỏa',
                                          style: TextStyle(
                                            color: Colors.white70,
                                            fontSize: 11,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          hideBalance
                                              ? '••••••'
                                              : currencyFormatter.format(
                                                  wallet?.pendingBalance ?? 0,
                                                ),
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 13.5,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        const Text(
                                          'Tổng số dư ví',
                                          style: TextStyle(
                                            color: Colors.white70,
                                            fontSize: 11,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          hideBalance
                                              ? '••••••'
                                              : currencyFormatter.format(
                                                  wallet?.totalBalance ?? 0,
                                                ),
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 13.5,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 16),
                              Row(
                                children: [
                                  Expanded(
                                    child: ElevatedButton.icon(
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: AppColors.primary,
                                        foregroundColor: Colors.white,
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 11,
                                        ),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(
                                            12,
                                          ),
                                        ),
                                      ),
                                      icon: const Icon(
                                        Icons.qr_code_2_rounded,
                                        size: 18,
                                      ),
                                      label: const Text(
                                        'Nạp tiền VietQR',
                                        style: TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      onPressed: () =>
                                          showVietQrDepositSheet(context, ref),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: OutlinedButton.icon(
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor: Colors.white,
                                        side: const BorderSide(
                                          color: Colors.white70,
                                        ),
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 11,
                                        ),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(
                                            12,
                                          ),
                                        ),
                                      ),
                                      icon: const Icon(
                                        Icons.account_balance_wallet_outlined,
                                        size: 18,
                                      ),
                                      label: const Text(
                                        'Rút tiền về NH',
                                        style: TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      onPressed: () async {
                                        final ok =
                                            await WithdrawalRequestSheet.show(
                                              context,
                                              wallet?.balance ?? 0.0,
                                            );
                                        if (ok == true && context.mounted) {
                                          _tabController.animateTo(1);
                                          ScaffoldMessenger.of(
                                            context,
                                          ).showSnackBar(
                                            const SnackBar(
                                              content: Text(
                                                kWithdrawalSubmittedNotice,
                                              ),
                                              backgroundColor: Color(
                                                0xFF059669,
                                              ),
                                            ),
                                          );
                                        }
                                      },
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                SliverPersistentHeader(
                  pinned: true,
                  delegate: _PinnedTabBarDelegate(
                    TabBar(
                      controller: _tabController,
                      labelColor: AppColors.primary,
                      unselectedLabelColor: AppColors.textSecondary,
                      indicatorColor: AppColors.primary,
                      tabs: const [
                        Tab(text: 'Biến Động Số Dư'),
                        Tab(text: 'Lịch Sử Rút Tiền'),
                      ],
                    ),
                  ),
                ),
              ],
              body: TabBarView(
                controller: _tabController,
                children: [
                  // Tab 1: Transactions with Type Filters & Pagination
                  RefreshIndicator(
                    onRefresh: () => ref
                        .read(sellerWalletNotifierProvider.notifier)
                        .loadWalletData(),
                    child: Column(
                      children: [
                        Container(
                          color: Colors.white,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 8,
                          ),
                          child: SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              children: [
                                _buildTxTypeChip(
                                  'Tất cả',
                                  'ALL',
                                  walletState.transactionTypeFilter,
                                ),
                                const SizedBox(width: 8),
                                _buildTxTypeChip(
                                  'Nạp tiền',
                                  'DEPOSIT',
                                  walletState.transactionTypeFilter,
                                ),
                                const SizedBox(width: 8),
                                _buildTxTypeChip(
                                  'Thanh toán',
                                  'PAYMENT',
                                  walletState.transactionTypeFilter,
                                ),
                                const SizedBox(width: 8),
                                _buildTxTypeChip(
                                  'Hoàn tiền',
                                  'REFUND',
                                  walletState.transactionTypeFilter,
                                ),
                                const SizedBox(width: 8),
                                _buildTxTypeChip(
                                  'Rút tiền',
                                  'WITHDRAW',
                                  walletState.transactionTypeFilter,
                                ),
                              ],
                            ),
                          ),
                        ),
                        const Divider(height: 1),
                        Expanded(
                          child: walletState.filteredTransactions.isEmpty
                              ? _buildEmpty('Chưa có phát sinh giao dịch nào')
                              : ListView.separated(
                                  padding: const EdgeInsets.all(16),
                                  itemCount:
                                      walletState.filteredTransactions.length +
                                      (walletState.txHasMore ? 1 : 0),
                                  separatorBuilder: (_, _) =>
                                      const SizedBox(height: 8),
                                  itemBuilder: (context, index) {
                                    if (index >=
                                        walletState
                                            .filteredTransactions
                                            .length) {
                                      return Center(
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(
                                            vertical: 8,
                                          ),
                                          child: walletState.isLoadingMoreTx
                                              ? const SizedBox(
                                                  width: 24,
                                                  height: 24,
                                                  child:
                                                      CircularProgressIndicator(
                                                        strokeWidth: 2.5,
                                                        color:
                                                            AppColors.primary,
                                                      ),
                                                )
                                              : OutlinedButton.icon(
                                                  onPressed: () => ref
                                                      .read(
                                                        sellerWalletNotifierProvider
                                                            .notifier,
                                                      )
                                                      .loadMoreTransactions(),
                                                  icon: const Icon(
                                                    Icons.expand_more_rounded,
                                                  ),
                                                  label: const Text('Tải thêm'),
                                                ),
                                        ),
                                      );
                                    }
                                    final tx =
                                        walletState.filteredTransactions[index];
                                    final isPositive = tx.isCreditTransaction;
                                    return Container(
                                      decoration: BoxDecoration(
                                        color: Colors.white,
                                        borderRadius: BorderRadius.circular(12),
                                        border: Border.all(
                                          color: const Color(0xFFE2E8F0),
                                        ),
                                      ),
                                      child: ListTile(
                                        leading: CircleAvatar(
                                          backgroundColor: isPositive
                                              ? const Color(0xFFE8F5E9)
                                              : const Color(0xFFFFEBEE),
                                          child: Icon(
                                            isPositive
                                                ? Icons.add
                                                : Icons.remove,
                                            color: isPositive
                                                ? const Color(0xFF2E7D32)
                                                : const Color(0xFFC62828),
                                            size: 18,
                                          ),
                                        ),
                                        title: Text(
                                          tx.description,
                                          style: const TextStyle(
                                            fontSize: 13.5,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        subtitle: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Text(
                                              '${tx.type.label} • ${dateFormatter.format(tx.createdAt.toLocal())}',
                                              style: const TextStyle(
                                                fontSize: 11.5,
                                              ),
                                            ),
                                            if (tx.balanceAfter != null)
                                              Text(
                                                hideBalance
                                                    ? 'Số dư sau GD: ••••••'
                                                    : 'Số dư sau GD: ${currencyFormatter.format(tx.balanceAfter)}',
                                                style: const TextStyle(
                                                  fontSize: 11,
                                                  color: Color(0xFF64748B),
                                                ),
                                              ),
                                          ],
                                        ),
                                        trailing: Text(
                                          '${isPositive ? "+" : "-"}${currencyFormatter.format(tx.amount.abs())}',
                                          style: TextStyle(
                                            fontSize: 13.5,
                                            fontWeight: FontWeight.bold,
                                            color: isPositive
                                                ? const Color(0xFF2E7D32)
                                                : const Color(0xFFC62828),
                                          ),
                                        ),
                                      ),
                                    );
                                  },
                                ),
                        ),
                      ],
                    ),
                  ),

                  // Tab 2: Withdrawals with Pagination
                  RefreshIndicator(
                    onRefresh: () => ref
                        .read(sellerWalletNotifierProvider.notifier)
                        .loadWalletData(),
                    child: walletState.withdrawals.isEmpty
                        ? _buildEmpty('Chưa có yêu cầu rút tiền nào')
                        : ListView.separated(
                            padding: const EdgeInsets.all(16),
                            itemCount:
                                walletState.withdrawals.length +
                                (walletState.wdHasMore ? 1 : 0),
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 10),
                            itemBuilder: (context, index) {
                              if (index >= walletState.withdrawals.length) {
                                return Center(
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 8,
                                    ),
                                    child: walletState.isLoadingMoreWd
                                        ? const SizedBox(
                                            width: 24,
                                            height: 24,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2.5,
                                              color: AppColors.primary,
                                            ),
                                          )
                                        : OutlinedButton.icon(
                                            onPressed: () => ref
                                                .read(
                                                  sellerWalletNotifierProvider
                                                      .notifier,
                                                )
                                                .loadMoreWithdrawals(),
                                            icon: const Icon(
                                              Icons.expand_more_rounded,
                                            ),
                                            label: const Text('Tải thêm'),
                                          ),
                                  ),
                                );
                              }
                              final wd = walletState.withdrawals[index];
                              return _buildWithdrawalCard(
                                wd,
                                currencyFormatter,
                                dateFormatter,
                              );
                            },
                          ),
                  ),
                ],
              ),
            ),
    );
  }

  Widget _buildTxTypeChip(String label, String value, String selected) {
    final isSelected = selected == value;
    return ChoiceChip(
      label: Text(label, style: const TextStyle(fontSize: 12)),
      selected: isSelected,
      selectedColor: AppColors.primary.withValues(alpha: 0.16),
      labelStyle: TextStyle(
        color: isSelected ? AppColors.primary : Colors.black87,
        fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
      ),
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      visualDensity: VisualDensity.compact,
      onSelected: (_) => ref
          .read(sellerWalletNotifierProvider.notifier)
          .setTransactionTypeFilter(value),
    );
  }

  Widget _buildEmpty(String text) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.receipt_long_outlined,
            size: 48,
            color: Colors.grey.shade400,
          ),
          const SizedBox(height: 8),
          Text(text, style: TextStyle(color: Colors.grey.shade600)),
        ],
      ),
    );
  }

  Widget _buildWithdrawalCard(
    WalletWithdrawalModel wd,
    NumberFormat currencyFormatter,
    DateFormat dateFormatter,
  ) {
    return InkWell(
      onTap: () =>
          _openWithdrawalDetailSheet(wd, currencyFormatter, dateFormatter),
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFE2E8F0)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    '#${wd.requestCode ?? (wd.id.length > 8 ? wd.id.substring(0, 8) : wd.id)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF1F5F9),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      wd.status.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${wd.bankName ?? wd.bankCode} • ${wd.accountNumber}',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        wd.accountHolderName,
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: Color(0xFF64748B),
                        ),
                      ),
                    ],
                  ),
                ),
                Text(
                  currencyFormatter.format(wd.amount),
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: AppColors.primary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              'Gửi lúc: ${dateFormatter.format(wd.createdAt)}',
              style: const TextStyle(fontSize: 11, color: Colors.grey),
            ),
            if (wd.status == WithdrawalStatus.pendingReview) ...[
              const SizedBox(height: 4),
              const Text(
                'Thông tin ngân hàng đã cố định cho lệnh này. Muốn đổi TK nhận, vui lòng hủy và tạo yêu cầu mới.',
                style: TextStyle(fontSize: 10.5, color: Color(0xFF64748B)),
              ),
            ],
            if (wd.isWithin48hReview) ...[
              const SizedBox(height: 6),
              Text(
                _formatRemaining48h(wd),
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF0F766E),
                ),
              ),
            ],
            if (wd.exceptionRequestedAt != null) ...[
              const SizedBox(height: 6),
              const Text(
                'Đã gửi yêu cầu hỗ trợ ngoại lệ (chờ Admin/Manager xem xét)',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF4338CA),
                ),
              ),
            ],
            if (wd.adminNote != null && wd.adminNote!.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                'Ghi chú: ${wd.adminNote}',
                style: const TextStyle(fontSize: 11.5, color: Color(0xFFB91C1C)),
              ),
            ],
            Wrap(
              spacing: 8,
              alignment: WrapAlignment.end,
              children: [
                TextButton(
                  onPressed: () => _openWithdrawalDetailSheet(
                    wd,
                    currencyFormatter,
                    dateFormatter,
                  ),
                  child: const Text(
                    'Xem chi tiết',
                    style: TextStyle(fontSize: 12),
                  ),
                ),
                if (wd.status == WithdrawalStatus.pendingReview)
                  TextButton(
                    onPressed: () => _cancelWithdrawal(wd),
                    child: const Text(
                      'Hủy yêu cầu',
                      style: TextStyle(fontSize: 12, color: Colors.red),
                    ),
                  ),
                if (wd.isWithin48hReview) ...[
                  TextButton(
                    onPressed: () => _reportWithdrawalIssue(wd),
                    child: const Text(
                      'Báo cáo vấn đề',
                      style: TextStyle(fontSize: 12, color: Color(0xFFB45309)),
                    ),
                  ),
                  TextButton(
                    onPressed: () async {
                      final confirmed = await showDialog<bool>(
                        context: context,
                        builder: (ctx) => AlertDialog(
                          title: const Text('Xác nhận đã nhận đủ tiền?'),
                          content: Text(
                            'Bạn xác nhận đã nhận đủ ${currencyFormatter.format(wd.amount)} vào tài khoản ${wd.bankName ?? wd.bankCode} (${wd.accountNumber})?\n\nSau khi xác nhận, yêu cầu rút tiền sẽ được hoàn tất và không thể gửi khiếu nại giao dịch này.',
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(ctx, false),
                              child: const Text('Quay lại'),
                            ),
                            FilledButton(
                              style: FilledButton.styleFrom(
                                backgroundColor: const Color(0xFF059669),
                              ),
                              onPressed: () => Navigator.pop(ctx, true),
                              child: const Text('Xác nhận đã nhận tiền'),
                            ),
                          ],
                        ),
                      );
                      if (confirmed != true || !mounted) return;
                      final ok = await ref
                          .read(sellerWalletNotifierProvider.notifier)
                          .confirmReceipt(wd.id);
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              ok
                                  ? 'Đã xác nhận nhận đủ tiền.'
                                  : 'Không thể xác nhận lúc này.',
                            ),
                          ),
                        );
                      }
                    },
                    child: const Text(
                      'Đã nhận tiền',
                      style: TextStyle(fontSize: 12, color: Color(0xFF059669)),
                    ),
                  ),
                ],
                if (wd.status == WithdrawalStatus.disputed ||
                    wd.status == WithdrawalStatus.disputeProcessing)
                  TextButton(
                    onPressed: () async {
                      final confirmed = await showDialog<bool>(
                        context: context,
                        builder: (ctx) => AlertDialog(
                          title: const Text(
                            'Đóng báo cáo và xác nhận đã nhận tiền?',
                          ),
                          content: Text(
                            'Bạn đã nhận được đủ ${currencyFormatter.format(wd.amount)} vào tài khoản ${wd.bankName ?? wd.bankCode} (${wd.accountNumber}) và muốn đóng báo cáo sự cố để hoàn tất yêu cầu rút tiền này?',
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(ctx, false),
                              child: const Text('Quay lại'),
                            ),
                            FilledButton(
                              style: FilledButton.styleFrom(
                                backgroundColor: const Color(0xFF059669),
                              ),
                              onPressed: () => Navigator.pop(ctx, true),
                              child: const Text('Đóng báo cáo & xác nhận'),
                            ),
                          ],
                        ),
                      );
                      if (confirmed != true || !mounted) return;
                      final ok = await ref
                          .read(sellerWalletNotifierProvider.notifier)
                          .confirmReceipt(wd.id);
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              ok
                                  ? 'Đã đóng báo cáo sự cố và xác nhận nhận đủ tiền.'
                                  : 'Không thể xác nhận lúc này.',
                            ),
                          ),
                        );
                      }
                    },
                    child: const Text(
                      'Đóng báo cáo & đã nhận tiền',
                      style: TextStyle(fontSize: 12, color: Color(0xFF059669)),
                    ),
                  ),
                if (wd.status == WithdrawalStatus.completed &&
                    wd.exceptionRequestedAt == null)
                  TextButton(
                    onPressed: () => _requestWithdrawalException(wd),
                    child: const Text(
                      'Hỗ trợ ngoại lệ',
                      style: TextStyle(fontSize: 12, color: Color(0xFF4338CA)),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _PinnedTabBarDelegate extends SliverPersistentHeaderDelegate {
  final TabBar tabBar;

  const _PinnedTabBarDelegate(this.tabBar);

  @override
  double get minExtent => tabBar.preferredSize.height;

  @override
  double get maxExtent => tabBar.preferredSize.height;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    return Container(color: Colors.white, child: tabBar);
  }

  @override
  bool shouldRebuild(covariant _PinnedTabBarDelegate oldDelegate) =>
      tabBar != oldDelegate.tabBar;
}
