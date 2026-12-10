import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import '../../../../core/theme/app_colors.dart';
import '../../domain/wallet_models.dart';
import '../wallet_providers.dart';
import '../widgets/withdrawal_request_sheet.dart';
import '../widgets/withdrawal_status_timeline.dart';

class WithdrawalHistoryScreen extends ConsumerStatefulWidget {
  final String? initialWithdrawalId;

  const WithdrawalHistoryScreen({super.key, this.initialWithdrawalId});

  @override
  ConsumerState<WithdrawalHistoryScreen> createState() =>
      _WithdrawalHistoryScreenState();
}

class _WithdrawalHistoryScreenState
    extends ConsumerState<WithdrawalHistoryScreen> {
  String _selectedFilter = 'ALL';
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  bool _didAutoOpenInitial = false;

  static const List<({String id, String label})> _filters = [
    (id: 'ALL', label: 'Tất cả'),
    (id: 'PENDING', label: 'Chờ tiếp nhận'),
    (id: 'PROCESSING', label: 'Đang chuyển'),
    (id: 'AWAITING', label: 'Chờ xác nhận 48h'),
    (id: 'DISPUTED', label: 'Báo cáo lỗi'),
    (id: 'COMPLETED', label: 'Hoàn tất'),
    (id: 'CLOSED', label: 'Từ chối / Hủy'),
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(sellerWalletNotifierProvider.notifier).loadWalletData();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  bool _matchesFilter(WalletWithdrawalModel wd, String filter) {
    switch (filter) {
      case 'PENDING':
        return wd.status == WithdrawalStatus.pendingReview;
      case 'PROCESSING':
        return wd.status == WithdrawalStatus.processing ||
            wd.status == WithdrawalStatus.transferFailed;
      case 'AWAITING':
        return wd.status == WithdrawalStatus.awaitingReview;
      case 'DISPUTED':
        return wd.status == WithdrawalStatus.disputed ||
            wd.status == WithdrawalStatus.disputeProcessing;
      case 'COMPLETED':
        return wd.status == WithdrawalStatus.completed ||
            wd.status == WithdrawalStatus.disputeResolved ||
            wd.status == WithdrawalStatus.approved;
      case 'CLOSED':
        return wd.status == WithdrawalStatus.rejected ||
            wd.status == WithdrawalStatus.cancelled;
      case 'ALL':
      default:
        return true;
    }
  }

  int _countForFilter(List<WalletWithdrawalModel> list, String filter) {
    if (filter == 'ALL') return list.length;
    return list.where((wd) => _matchesFilter(wd, filter)).length;
  }

  ({Color bg, Color fg, Color border}) _statusStyle(WithdrawalStatus status) {
    switch (status) {
      case WithdrawalStatus.completed:
      case WithdrawalStatus.disputeResolved:
      case WithdrawalStatus.approved:
        return (
          bg: const Color(0xFFECFDF5),
          fg: const Color(0xFF065F46),
          border: const Color(0xFFA7F3D0),
        );
      case WithdrawalStatus.awaitingReview:
        return (
          bg: const Color(0xFFF0FDFA),
          fg: const Color(0xFF115E59),
          border: const Color(0xFF99F6E4),
        );
      case WithdrawalStatus.processing:
        return (
          bg: const Color(0xFFF0F9FF),
          fg: const Color(0xFF075985),
          border: const Color(0xFFBAE6FD),
        );
      case WithdrawalStatus.disputed:
      case WithdrawalStatus.disputeProcessing:
        return (
          bg: const Color(0xFFFFF7ED),
          fg: const Color(0xFF9A3412),
          border: const Color(0xFFFED7AA),
        );
      case WithdrawalStatus.rejected:
      case WithdrawalStatus.transferFailed:
        return (
          bg: const Color(0xFFFEF2F2),
          fg: const Color(0xFF991B1B),
          border: const Color(0xFFFECACA),
        );
      case WithdrawalStatus.cancelled:
        return (
          bg: const Color(0xFFF1F5F9),
          fg: const Color(0xFF475569),
          border: const Color(0xFFCBD5E1),
        );
      case WithdrawalStatus.pendingReview:
        return (
          bg: const Color(0xFFFFFBEB),
          fg: const Color(0xFF92400E),
          border: const Color(0xFFFDE68A),
        );
    }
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

  void _tryAutoOpenInitial(
    List<WalletWithdrawalModel> list,
    NumberFormat currencyFormatter,
    DateFormat dateFormatter,
  ) {
    if (_didAutoOpenInitial ||
        widget.initialWithdrawalId == null ||
        widget.initialWithdrawalId!.isEmpty ||
        list.isEmpty) {
      return;
    }
    final matched = list
        .where((w) => w.id == widget.initialWithdrawalId)
        .firstOrNull;
    if (matched == null) return;
    _didAutoOpenInitial = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _openWithdrawalDetailSheet(matched, currencyFormatter, dateFormatter);
    });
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
          maxHeight: MediaQuery.of(ctx).size.height * 0.86,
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
                      'Chi Tiết Rút Tiền #${wd.requestCode ?? (wd.id.length > 8 ? wd.id.substring(0, 8) : wd.id)}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 15.5,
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
                  'Hạn đối soát (48h):',
                  dateFormatter.format(wd.disputeDeadline!),
                ),
              if (wd.adminNote != null && wd.adminNote!.isNotEmpty)
                _detailRow('Ghi chú xử lý:', wd.adminNote!),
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
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                            wd.disputeDescription!,
                            style: const TextStyle(fontSize: 12),
                          ),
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
                    return GestureDetector(
                      onTap: () {
                        showDialog<void>(
                          context: ctx,
                          builder: (dCtx) => Dialog(
                            backgroundColor: Colors.black,
                            insetPadding: const EdgeInsets.all(12),
                            child: Stack(
                              children: [
                                InteractiveViewer(
                                  child: Image.memory(
                                    snap.data!,
                                    fit: BoxFit.contain,
                                  ),
                                ),
                                Positioned(
                                  top: 8,
                                  right: 8,
                                  child: IconButton(
                                    style: IconButton.styleFrom(
                                      backgroundColor: Colors.black54,
                                    ),
                                    onPressed: () => Navigator.pop(dCtx),
                                    icon: const Icon(
                                      Icons.close,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Image.memory(
                          snap.data!,
                          height: 220,
                          width: double.infinity,
                          fit: BoxFit.contain,
                        ),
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
              const SizedBox(height: 12),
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

  Future<void> _cancelWithdrawal(WalletWithdrawalModel wd) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hủy yêu cầu rút tiền?'),
        content: const Text(
          'Số tiền đang tạm giữ sẽ được hoàn trả ngay về số dư khả dụng của ví.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Quay lại'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Xác nhận hủy'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final ok = await ref
        .read(sellerWalletNotifierProvider.notifier)
        .cancelWithdrawal(wd.id);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            ok
                ? 'Đã hủy yêu cầu rút tiền và hoàn tiền về số dư khả dụng.'
                : 'Không thể hủy yêu cầu rút tiền lúc này.',
          ),
        ),
      );
    }
  }

  Future<void> _confirmReceipt(
    WalletWithdrawalModel wd,
    NumberFormat currencyFormatter,
  ) async {
    final closingDispute = wd.status == WithdrawalStatus.disputed ||
        wd.status == WithdrawalStatus.disputeProcessing;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          closingDispute
              ? 'Đóng báo cáo và xác nhận đã nhận tiền?'
              : 'Xác nhận đã nhận đủ tiền?',
        ),
        content: Text(
          closingDispute
              ? 'Bạn đã nhận được đủ ${currencyFormatter.format(wd.amount)} vào tài khoản ${wd.bankName ?? wd.bankCode} (${wd.accountNumber}) và muốn đóng báo cáo sự cố để hoàn tất yêu cầu rút tiền này?'
              : 'Bạn xác nhận đã nhận đủ ${currencyFormatter.format(wd.amount)} vào tài khoản ${wd.bankName ?? wd.bankCode} (${wd.accountNumber})?\n\nSau khi xác nhận, yêu cầu rút tiền sẽ được hoàn tất và không thể gửi khiếu nại giao dịch này.',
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
            child: Text(
              closingDispute
                  ? 'Đóng báo cáo & xác nhận'
                  : 'Xác nhận đã nhận tiền',
            ),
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
                ? (closingDispute
                      ? 'Đã đóng báo cáo sự cố và xác nhận nhận đủ tiền.'
                      : 'Đã xác nhận nhận đủ tiền.')
                : 'Không thể xác nhận lúc này.',
          ),
        ),
      );
    }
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
            'Báo Cáo Sự Cố Chuyển Khoản',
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
                            : const Icon(
                                Icons.add_photo_alternate_outlined,
                                size: 16,
                              ),
                        label: const Text(
                          'Thêm ảnh',
                          style: TextStyle(fontSize: 12),
                        ),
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
                                        'Không thể tải ảnh minh chứng lên.';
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
                            : const Icon(
                                Icons.add_photo_alternate_outlined,
                                size: 16,
                              ),
                        label: const Text(
                          'Thêm ảnh',
                          style: TextStyle(fontSize: 12),
                        ),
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
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF4338CA),
              ),
              onPressed: uploading
                  ? null
                  : () {
                      final clean = reasonCtrl.text.trim();
                      if (clean.isEmpty) {
                        setDialogState(() {
                          reasonError = 'Vui lòng nhập lý do cần hỗ trợ.';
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
                  ? 'Đã gửi yêu cầu hỗ trợ ngoại lệ.'
                  : (err ?? 'Không thể gửi yêu cầu hỗ trợ ngoại lệ.'),
            ),
          ),
        );
      }
    }
    reasonCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final walletState = ref.watch(sellerWalletNotifierProvider);
    final hideBalance = ref.watch(hideWalletBalanceProvider);
    final wallet = walletState.wallet;
    final currencyFormatter = NumberFormat.currency(
      locale: 'vi_VN',
      symbol: '₫',
      decimalDigits: 0,
    );
    final dateFormatter = DateFormat('dd/MM/yyyy HH:mm');

    _tryAutoOpenInitial(
      walletState.withdrawals,
      currencyFormatter,
      dateFormatter,
    );

    final filteredList = walletState.withdrawals.where((wd) {
      if (!_matchesFilter(wd, _selectedFilter)) return false;
      if (_searchQuery.trim().isEmpty) return true;
      final q = _searchQuery.trim().toLowerCase();
      return (wd.requestCode?.toLowerCase().contains(q) ?? false) ||
          wd.id.toLowerCase().contains(q) ||
          wd.bankCode.toLowerCase().contains(q) ||
          (wd.bankName?.toLowerCase().contains(q) ?? false) ||
          wd.accountNumber.toLowerCase().contains(q) ||
          wd.accountHolderName.toLowerCase().contains(q);
    }).toList();

    return Scaffold(
      backgroundColor: const Color(0xFFF9F7F5),
      appBar: AppBar(
        title: const Text(
          'Lịch Sử Rút Tiền',
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
        ),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black87,
        elevation: 0.5,
        actions: [
          IconButton(
            tooltip: 'Làm mới',
            icon: const Icon(Icons.refresh),
            onPressed: () =>
                ref.read(sellerWalletNotifierProvider.notifier).loadWalletData(),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        onPressed: () async {
          final ok = await WithdrawalRequestSheet.show(
            context,
            wallet?.balance ?? 0.0,
          );
          if (ok == true && context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text(kWithdrawalSubmittedNotice),
                backgroundColor: Color(0xFF059669),
              ),
            );
          }
        },
        icon: const Icon(Icons.account_balance_wallet_outlined, size: 18),
        label: const Text(
          'Rút tiền',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
      body: RefreshIndicator(
        onRefresh: () =>
            ref.read(sellerWalletNotifierProvider.notifier).loadWalletData(),
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            // Compact Balance Header
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF24263E), Color(0xFF343859)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'Số dư ví khả dụng',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: Colors.white70,
                                fontSize: 12,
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
                              size: 18,
                            ),
                            onPressed: () => ref
                                .read(hideWalletBalanceProvider.notifier)
                                .toggle(),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        hideBalance
                            ? '•••••••• ₫'
                            : currencyFormatter.format(wallet?.balance ?? 0),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 10),
                      const Divider(color: Colors.white24, height: 1),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Đang chờ xử lý / phong tỏa',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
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
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Tổng yêu cầu rút',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: Colors.white70,
                                    fontSize: 11,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${walletState.withdrawals.length} lệnh',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),

            // Search box
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                child: TextField(
                  controller: _searchController,
                  onChanged: (val) => setState(() => _searchQuery = val),
                  style: const TextStyle(fontSize: 13),
                  decoration: InputDecoration(
                    hintText: 'Tìm mã lệnh, ngân hàng, số tài khoản...',
                    hintStyle: const TextStyle(fontSize: 12.5),
                    prefixIcon: const Icon(Icons.search, size: 18),
                    suffixIcon: _searchQuery.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.close, size: 16),
                            onPressed: () {
                              _searchController.clear();
                              setState(() => _searchQuery = '');
                            },
                          )
                        : null,
                    filled: true,
                    fillColor: Colors.white,
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                    ),
                  ),
                ),
              ),
            ),

            // Horizontal Status Filter Chips
            SliverToBoxAdapter(
              child: SizedBox(
                height: 40,
                child: ListView.separated(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  scrollDirection: Axis.horizontal,
                  itemCount: _filters.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                  itemBuilder: (context, index) {
                    final f = _filters[index];
                    final selected = _selectedFilter == f.id;
                    final count = _countForFilter(
                      walletState.withdrawals,
                      f.id,
                    );
                    return ChoiceChip(
                      label: Text(
                        '${f.label} ($count)',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: selected
                              ? Colors.white
                              : const Color(0xFF334155),
                        ),
                      ),
                      selected: selected,
                      selectedColor: const Color(0xFF24263E),
                      backgroundColor: Colors.white,
                      side: BorderSide(
                        color: selected
                            ? const Color(0xFF24263E)
                            : const Color(0xFFE2E8F0),
                      ),
                      showCheckmark: false,
                      onSelected: (_) => setState(() => _selectedFilter = f.id),
                    );
                  },
                ),
              ),
            ),

            // Loading / Empty / List
            if (walletState.isLoading && walletState.withdrawals.isEmpty)
              const SliverFillRemaining(
                hasScrollBody: false,
                child: Center(child: CircularProgressIndicator()),
              )
            else if (filteredList.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.receipt_long_outlined,
                          size: 48,
                          color: Colors.grey.shade400,
                        ),
                        const SizedBox(height: 10),
                        Text(
                          _selectedFilter == 'ALL' && _searchQuery.isEmpty
                              ? 'Chưa có yêu cầu rút tiền nào'
                              : 'Không tìm thấy yêu cầu phù hợp',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: Colors.grey.shade700,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Kéo xuống để làm mới hoặc nhấn nút Rút tiền để tạo yêu cầu mới.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey.shade500,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 88),
                sliver: SliverList.separated(
                  itemCount: filteredList.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final wd = filteredList[index];
                    final style = _statusStyle(wd.status);
                    return InkWell(
                      onTap: () => _openWithdrawalDetailSheet(
                        wd,
                        currencyFormatter,
                        dateFormatter,
                      ),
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
                                      color: style.bg,
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(color: style.border),
                                    ),
                                    child: Text(
                                      wd.status.label,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.bold,
                                        color: style.fg,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        '${wd.bankName ?? wd.bankCode} • ${wd.accountNumber}',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        wd.accountHolderName,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 11.5,
                                          color: Color(0xFF64748B),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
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
                              style: const TextStyle(
                                fontSize: 11,
                                color: Colors.grey,
                              ),
                            ),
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
                              const SizedBox(height: 4),
                              const Text(
                                'Đã gửi yêu cầu hỗ trợ ngoại lệ (chờ xem xét)',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFF4338CA),
                                ),
                              ),
                            ],
                            if (wd.adminNote != null &&
                                wd.adminNote!.isNotEmpty) ...[
                              const SizedBox(height: 4),
                              Text(
                                'Ghi chú: ${wd.adminNote}',
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  color: Color(0xFF475569),
                                ),
                              ),
                            ],
                            const SizedBox(height: 4),
                            Align(
                              alignment: Alignment.centerRight,
                              child: Wrap(
                                spacing: 4,
                                runSpacing: 0,
                                alignment: WrapAlignment.end,
                                children: [
                                  TextButton(
                                    style: TextButton.styleFrom(
                                      visualDensity: VisualDensity.compact,
                                    ),
                                    onPressed: () => _openWithdrawalDetailSheet(
                                      wd,
                                      currencyFormatter,
                                      dateFormatter,
                                    ),
                                    child: const Text(
                                      'Chi tiết',
                                      style: TextStyle(fontSize: 12),
                                    ),
                                  ),
                                  if (wd.status ==
                                      WithdrawalStatus.pendingReview)
                                    TextButton(
                                      style: TextButton.styleFrom(
                                        visualDensity: VisualDensity.compact,
                                      ),
                                      onPressed: () => _cancelWithdrawal(wd),
                                      child: const Text(
                                        'Hủy yêu cầu',
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: Colors.red,
                                        ),
                                      ),
                                    ),
                                  if (wd.isWithin48hReview) ...[
                                    TextButton(
                                      style: TextButton.styleFrom(
                                        visualDensity: VisualDensity.compact,
                                      ),
                                      onPressed: () =>
                                          _reportWithdrawalIssue(wd),
                                      child: const Text(
                                        'Báo cáo lỗi',
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: Color(0xFFB45309),
                                        ),
                                      ),
                                    ),
                                    TextButton(
                                      style: TextButton.styleFrom(
                                        visualDensity: VisualDensity.compact,
                                      ),
                                      onPressed: () => _confirmReceipt(
                                        wd,
                                        currencyFormatter,
                                      ),
                                      child: const Text(
                                        'Đã nhận tiền',
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.bold,
                                          color: Color(0xFF059669),
                                        ),
                                      ),
                                    ),
                                  ],
                                  if (wd.status == WithdrawalStatus.disputed ||
                                      wd.status ==
                                          WithdrawalStatus.disputeProcessing)
                                    TextButton(
                                      style: TextButton.styleFrom(
                                        visualDensity: VisualDensity.compact,
                                      ),
                                      onPressed: () => _confirmReceipt(
                                        wd,
                                        currencyFormatter,
                                      ),
                                      child: const Text(
                                        'Đóng báo cáo & đã nhận tiền',
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.bold,
                                          color: Color(0xFF059669),
                                        ),
                                      ),
                                    ),
                                  if (wd.status == WithdrawalStatus.completed &&
                                      wd.exceptionRequestedAt == null)
                                    TextButton(
                                      style: TextButton.styleFrom(
                                        visualDensity: VisualDensity.compact,
                                      ),
                                      onPressed: () =>
                                          _requestWithdrawalException(wd),
                                      child: const Text(
                                        'Hỗ trợ ngoại lệ',
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: Color(0xFF4338CA),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}
