import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/display_formatters.dart';
import '../../auth/presentation/auth_providers.dart';
import '../../orders/presentation/buyer_order_providers.dart';
import '../domain/user_report_model.dart';
import 'report_providers.dart';

const _orderReasons = <String, String>{
  'MISLEADING_DESCRIPTION': 'Mô tả sai lệch / không đúng thực tế',
  'RETURN_NOT_AS_DESCRIBED': 'Hàng nhận được hư hỏng / khác biệt',
  'ITEM_NOT_RECEIVED': 'Chưa nhận được hàng',
  'COUNTERFEIT': 'Hàng giả / hàng nhái',
  'FRAUD': 'Dấu hiệu lừa đảo / gian lận',
  'LATE_HANDOVER': 'Chậm bàn giao hàng hóa',
  'SELLER_CANCELLATION': 'Người bán tự ý hủy giao dịch',
  'OTHER': 'Lý do khác',
};

const _listingReasons = <String, String>{
  'FRAUD': 'Dấu hiệu lừa đảo / gian lận',
  'MISLEADING_DESCRIPTION': 'Mô tả sai lệch / gian dối thông tin',
  'DUPLICATE_LISTING': 'Bài đăng trùng lặp / spam',
  'OTHER': 'Vi phạm khác',
};

class BuyerDisputesScreen extends ConsumerStatefulWidget {
  final String? initialOrderId;
  final String? initialPostId;
  final String? initialReportId;
  const BuyerDisputesScreen({
    super.key,
    this.initialOrderId,
    this.initialPostId,
    this.initialReportId,
  });

  @override
  ConsumerState<BuyerDisputesScreen> createState() =>
      _BuyerDisputesScreenState();
}

class _BuyerDisputesScreenState extends ConsumerState<BuyerDisputesScreen> {
  String _targetFilter = 'ALL';
  String _statusFilter = 'ALL';
  final _searchController = TextEditingController();
  final Map<String, Future<Uint8List>> _evidenceCache = {};
  bool _initialFormShown = false;
  bool _initialReportOpened = false;
  String? _bookingReturnForReportId;

  @override
  void initState() {
    super.initState();
    if (widget.initialOrderId != null || widget.initialPostId != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _openCreateForm());
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _openCreateForm() async {
    if (_initialFormShown || !mounted) return;
    _initialFormShown = true;
    final ordersState = ref.read(buyerOrdersNotifierProvider);
    if (ordersState.orders.isEmpty && !ordersState.isLoading) {
      await ref.read(buyerOrdersNotifierProvider.notifier).fetchOrders();
    }
    if (!mounted) return;
    final created = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _CreateReportSheet(
        initialOrderId: widget.initialOrderId,
        initialPostId: widget.initialPostId,
      ),
    );
    if (created == true) {
      ref.invalidate(buyerReportsProvider);
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Khiếu nại đã được gửi.')));
      }
    }
  }

  Future<void> _openBlankForm() async {
    final ordersState = ref.read(buyerOrdersNotifierProvider);
    if (ordersState.orders.isEmpty && !ordersState.isLoading) {
      await ref.read(buyerOrdersNotifierProvider.notifier).fetchOrders();
    }
    if (!mounted) return;
    final created = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => const _CreateReportSheet(),
    );
    if (created == true) {
      ref.invalidate(buyerReportsProvider);
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Khiếu nại đã được gửi.')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final reportAsync = ref.watch(buyerReportsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Khiếu nại của tôi')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openBlankForm,
        icon: const Icon(Icons.add),
        label: const Text('Tạo khiếu nại'),
      ),
      body: RefreshIndicator(
        onRefresh: () async => ref.invalidate(buyerReportsProvider),
        child: reportAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, _) => ListView(
            children: [
              const SizedBox(height: 120),
              const Icon(Icons.cloud_off_outlined, size: 44),
              const SizedBox(height: 12),
              const Center(child: Text('Không thể tải danh sách khiếu nại.')),
              Center(
                child: TextButton(
                  onPressed: () => ref.invalidate(buyerReportsProvider),
                  child: const Text('Thử lại'),
                ),
              ),
            ],
          ),
          data: (reports) {
            final targetReportId = widget.initialReportId?.trim();
            if (!_initialReportOpened &&
                targetReportId != null &&
                targetReportId.isNotEmpty) {
              final matched = reports
                  .where((r) => r.id == targetReportId)
                  .firstOrNull;
              if (matched != null) {
                _initialReportOpened = true;
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (mounted) _showReportTimeline(matched);
                });
              }
            }

            final query = _searchController.text.trim().toLowerCase();
            final filtered = reports
                .where((report) {
                  final target = report.orderId != null ? 'ORDER' : 'LISTING';
                  if (_targetFilter != 'ALL' && target != _targetFilter) {
                    return false;
                  }
                  if (_statusFilter != 'ALL' && report.status != _statusFilter) {
                    return false;
                  }
                  if (query.isNotEmpty &&
                      !report.description.toLowerCase().contains(query) &&
                      !report.reasonCode.toLowerCase().contains(query) &&
                      !report.id.toLowerCase().contains(query) &&
                      !(report.orderId ?? report.postId ?? '')
                          .toLowerCase()
                          .contains(query)) {
                    return false;
                  }
                  return true;
                })
                .toList();
            if (targetReportId != null && targetReportId.isNotEmpty) {
              filtered.sort((a, b) {
                if (a.id == targetReportId) return -1;
                if (b.id == targetReportId) return 1;
                return 0;
              });
            }
            final visible = filtered.toList(growable: false);
            return ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
              children: [
                TextField(
                  controller: _searchController,
                  onChanged: (_) => setState(() {}),
                  decoration: const InputDecoration(
                    prefixIcon: Icon(Icons.search),
                    hintText: 'Tìm theo nội dung hoặc mã vụ việc',
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _statTile('Tổng hồ sơ', reports.length.toString()),
                    _statTile(
                      'Chờ tiếp nhận',
                      reports
                          .where((r) => r.status == 'OPEN')
                          .length
                          .toString(),
                    ),
                    _statTile(
                      'Đang thẩm định',
                      reports
                          .where((r) => r.status == 'IN_REVIEW')
                          .length
                          .toString(),
                    ),
                    _statTile(
                      'Đã xử lý',
                      reports
                          .where(
                            (r) =>
                                r.status == 'CONFIRMED' ||
                                r.status == 'DISMISSED',
                          )
                          .length
                          .toString(),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    _filterChip(
                      'Tất cả',
                      'ALL',
                      _targetFilter,
                      (v) => setState(() => _targetFilter = v),
                    ),
                    _filterChip(
                      'Đơn hàng',
                      'ORDER',
                      _targetFilter,
                      (v) => setState(() => _targetFilter = v),
                    ),
                    _filterChip(
                      'Bài đăng',
                      'LISTING',
                      _targetFilter,
                      (v) => setState(() => _targetFilter = v),
                    ),
                    DropdownButton<String>(
                      value: _statusFilter,
                      onChanged: (value) =>
                          setState(() => _statusFilter = value ?? 'ALL'),
                      items: const [
                        DropdownMenuItem(
                          value: 'ALL',
                          child: Text('Mọi trạng thái'),
                        ),
                        DropdownMenuItem(
                          value: 'OPEN',
                          child: Text('Chờ tiếp nhận'),
                        ),
                        DropdownMenuItem(
                          value: 'IN_REVIEW',
                          child: Text('Đang thẩm định'),
                        ),
                        DropdownMenuItem(
                          value: 'CONFIRMED',
                          child: Text('Đã xác nhận'),
                        ),
                        DropdownMenuItem(
                          value: 'DISMISSED',
                          child: Text('Đã bác bỏ'),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (visible.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 76),
                    child: Column(
                      children: [
                        const Icon(
                          Icons.inbox_outlined,
                          size: 52,
                          color: AppColors.textMuted,
                        ),
                        const SizedBox(height: 10),
                        Text(
                          reports.isEmpty
                              ? 'Bạn chưa có khiếu nại nào.'
                              : 'Không có kết quả phù hợp.',
                        ),
                        if (reports.isEmpty)
                          TextButton(
                            onPressed: _openBlankForm,
                            child: const Text('Tạo khiếu nại đầu tiên'),
                          ),
                      ],
                    ),
                  )
                else
                  ...visible.map(_reportCard),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _filterChip(
    String label,
    String value,
    String selected,
    ValueChanged<String> onSelected,
  ) {
    return ChoiceChip(
      label: Text(label),
      selected: value == selected,
      onSelected: (_) => onSelected(value),
    );
  }

  Widget _statTile(String label, String value) {
    final width = (MediaQuery.sizeOf(context).width - 48) / 2;
    return Container(
      width: width.clamp(130, 220),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: AppColors.border),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }

  Future<void> _bookReturnShipment(UserReportModel report) async {
    final orderId = report.orderId?.trim();
    if (orderId == null || orderId.isEmpty) return;
    if (_bookingReturnForReportId == report.id) return;
    setState(() => _bookingReturnForReportId = report.id);
    try {
      final shipment = await ref
          .read(buyerOrdersNotifierProvider.notifier)
          .createReturnShipment(orderId, reportId: report.id);
      if (!mounted) return;
      if (shipment != null) {
        ref.invalidate(buyerReportsProvider);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Đã tạo vận đơn hoàn hàng Lalamove thành công.'),
            backgroundColor: Colors.green,
          ),
        );
        context.push(
          '/shipments/tracking/${shipment.shipmentId}',
          extra: shipment,
        );
      } else {
        final err =
            ref.read(buyerOrdersNotifierProvider).errorMessage ??
            'Không thể tạo vận đơn hoàn hàng lúc này.';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(err), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _bookingReturnForReportId = null);
      }
    }
  }

  bool _canBookReturnFromReport(UserReportModel report) {
    final hasReturnAction = report.resolutionAction == 'RETURN_AND_REFUND';
    final hasShipment = report.returnShipmentId?.trim().isNotEmpty == true;
    final hasOrder = report.orderId?.trim().isNotEmpty == true;
    return hasReturnAction &&
        !hasShipment &&
        hasOrder &&
        report.refundedAt == null;
  }

  Widget _reportCard(UserReportModel report) {
    final isOrder = report.orderId != null;
    final resolved =
        report.status == 'CONFIRMED' || report.status == 'DISMISSED';
    final isHighlighted =
        widget.initialReportId != null &&
        widget.initialReportId!.trim().isNotEmpty &&
        report.id == widget.initialReportId!.trim();
    final isBooking = _bookingReturnForReportId == report.id;
    final statusLabel = formatDisputeStatusLabel(report.status);
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: isHighlighted
            ? const BorderSide(color: AppColors.primary, width: 2)
            : BorderSide(color: Colors.grey.shade200),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  isOrder ? Icons.receipt_long : Icons.storefront,
                  color: AppColors.primary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Vụ việc #${report.id.length > 8 ? report.id.substring(0, 8) : report.id}',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
                Chip(label: Text(statusLabel)),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              isOrder
                  ? 'Đơn hàng #${report.orderId}'
                  : 'Bài đăng #${report.postId}',
            ),
            Text(
              _orderReasons[report.reasonCode] ??
                  _listingReasons[report.reasonCode] ??
                  'Lý do khác',
              style: const TextStyle(
                color: AppColors.primary,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 6),
            Text(report.description),
            if (report.evidenceUrls.isNotEmpty) ...[
              const SizedBox(height: 8),
              const Text('Bằng chứng đã gửi:'),
              Wrap(
                spacing: 4,
                children: report.evidenceUrls.asMap().entries.map((entry) {
                  return TextButton.icon(
                    onPressed: () => _openEvidence(entry.value, entry.key + 1),
                    icon: const Icon(Icons.image_outlined, size: 16),
                    label: Text('Ảnh ${entry.key + 1}'),
                  );
                }).toList(),
              ),
            ],
            if (resolved && report.responsibleParty != null) ...[
              const Divider(height: 20),
              Text(
                'Bên chịu trách nhiệm: ${formatResponsiblePartyLabel(report.responsibleParty)}',
              ),
              if (report.decisionReason?.isNotEmpty == true)
                Text(report.decisionReason!),
              if (report.resolutionAction?.isNotEmpty == true)
                Text(
                  'Phương án xử lý: ${formatDisputeResolutionActionLabel(report.resolutionAction)}',
                ),
              if (report.returnShipmentId?.isNotEmpty == true) ...[
                const SizedBox(height: 6),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFFEA580C),
                    side: const BorderSide(color: Color(0xFFFDBA74)),
                    visualDensity: VisualDensity.compact,
                  ),
                  onPressed: () => context.push(
                    '/shipments/tracking/${report.returnShipmentId}',
                  ),
                  icon: const Icon(Icons.local_shipping_outlined, size: 16),
                  label: Text(
                    'Theo dõi vận đơn hoàn trả #${report.returnShipmentId!.length > 8 ? report.returnShipmentId!.substring(0, 8) : report.returnShipmentId!}',
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
              ] else if (_canBookReturnFromReport(report)) ...[
                const SizedBox(height: 6),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF4F46E5),
                    foregroundColor: Colors.white,
                    visualDensity: VisualDensity.compact,
                  ),
                  onPressed: isBooking
                      ? null
                      : () => _bookReturnShipment(report),
                  icon: isBooking
                      ? const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.assignment_return_rounded, size: 16),
                  label: Text(
                    isBooking
                        ? 'Đang tạo vận đơn...'
                        : 'Tạo vận đơn hoàn hàng',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
              if (report.refundAmount != null)
                Text(
                  'Số tiền hoàn: ${NumberFormat.currency(locale: 'vi_VN', symbol: '₫', decimalDigits: 0).format(report.refundAmount)}',
                ),
              if (report.returnApprovedAt != null)
                Text(
                  'Duyệt hoàn hàng: ${MaterialLocalizations.of(context).formatMediumDate(report.returnApprovedAt!.toLocal())}',
                ),
              if (report.refundedAt != null)
                Text(
                  'Hoàn tiền: ${MaterialLocalizations.of(context).formatMediumDate(report.refundedAt!.toLocal())}',
                ),
              if (report.resolvedAt != null)
                Text(
                  'Hoàn tất: ${MaterialLocalizations.of(context).formatMediumDate(report.resolvedAt!.toLocal())}',
                ),
            ],
            if (report.createdAt != null)
              Align(
                alignment: Alignment.centerRight,
                child: Text(
                  MaterialLocalizations.of(
                    context,
                  ).formatMediumDate(report.createdAt!.toLocal()),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            Align(
              alignment: Alignment.centerRight,
              child: Wrap(
                spacing: 4,
                children: [
                  if (report.status == 'OPEN' || report.status == 'IN_REVIEW')
                    TextButton.icon(
                      onPressed: () => _openSupplementalEvidenceSheet(report),
                      icon: const Icon(Icons.add_a_photo_outlined, size: 16),
                      label: const Text('Bổ sung bằng chứng'),
                    ),
                  TextButton.icon(
                    onPressed: () => _showReportTimeline(report),
                    icon: const Icon(Icons.timeline, size: 16),
                    label: const Text('Xem toàn bộ tiến trình'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openSupplementalEvidenceSheet(UserReportModel report) async {
    final msgCtrl = TextEditingController();
    final picker = ImagePicker();
    final uploadedUrls = <String>[];
    bool uploading = false;
    bool submitting = false;
    String? err;

    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              20,
              4,
              20,
              20 + MediaQuery.viewInsetsOf(ctx).bottom,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Bổ Sung Bằng Chứng Khiếu Nại',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Gửi thêm giải trình hoặc hình ảnh chứng minh cho Ban Quản Trị xem xét.',
                    style: TextStyle(fontSize: 12, color: AppColors.textMuted),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: msgCtrl,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      labelText: 'Nội dung bổ sung *',
                      hintText: 'Mô tả thêm chi tiết tình trạng sản phẩm...',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: (uploading || submitting)
                        ? null
                        : () async {
                            try {
                              final files = await picker.pickMultiImage(
                                imageQuality: 85,
                              );
                              if (files.isEmpty) return;
                              setSheetState(() {
                                uploading = true;
                                err = null;
                              });
                              final repo = ref.read(userReportRepositoryProvider);
                              for (final f in files.take(5 - uploadedUrls.length)) {
                                final url = await repo.uploadEvidence(f.path);
                                uploadedUrls.add(url);
                              }
                            } catch (e) {
                              err = e.toString();
                            } finally {
                              if (ctx.mounted) {
                                setSheetState(() => uploading = false);
                              }
                            }
                          },
                    icon: uploading
                        ? const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.add_photo_alternate_outlined, size: 18),
                    label: Text(
                      uploading
                          ? 'Đang tải ảnh lên...'
                          : 'Đính kèm ảnh (${uploadedUrls.length}/5)',
                    ),
                  ),
                  if (err != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      err!,
                      style: const TextStyle(color: Colors.red, fontSize: 12),
                    ),
                  ],
                  const SizedBox(height: 14),
                  ElevatedButton(
                    onPressed: (uploading || submitting)
                        ? null
                        : () async {
                            final msg = msgCtrl.text.trim();
                            if (msg.isEmpty) {
                              setSheetState(
                                () => err = 'Vui lòng nhập nội dung bổ sung.',
                              );
                              return;
                            }
                            setSheetState(() {
                              submitting = true;
                              err = null;
                            });
                            try {
                              await ref
                                  .read(userReportRepositoryProvider)
                                  .submitSupplementalEvidence(
                                    reportId: report.id,
                                    message: msg,
                                    evidenceUrls: uploadedUrls,
                                  );
                              if (ctx.mounted) Navigator.pop(ctx, true);
                            } catch (e) {
                              if (ctx.mounted) {
                                setSheetState(() {
                                  submitting = false;
                                  err = e.toString();
                                });
                              }
                            }
                          },
                    child: Text(submitting ? 'Đang gửi...' : 'Gửi Bổ Sung'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    msgCtrl.dispose();
    if (ok == true) {
      ref.invalidate(buyerReportsProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Đã gửi bổ sung bằng chứng thành công.'),
          ),
        );
      }
    }
  }

  Future<void> _showReportTimeline(UserReportModel report) async {
    final resolved =
        report.status == 'CONFIRMED' || report.status == 'DISMISSED';
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Tiến trình khiếu nại'),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Mã hồ sơ: ${report.id}'),
              const SizedBox(height: 12),
              _timelineStep(
                'Tiếp nhận khiếu nại',
                report.createdAt,
                true,
                'Lý do: ${_orderReasons[report.reasonCode] ?? _listingReasons[report.reasonCode] ?? 'Lý do khác'}\nNội dung: ${report.description}',
              ),
              const Divider(),
              _timelineStep(
                'Thẩm định',
                null,
                report.status != 'OPEN',
                report.status == 'OPEN'
                    ? 'Đang chờ tiếp nhận.'
                    : 'Trạng thái: ${formatDisputeStatusLabel(report.status)}',
              ),
              const Divider(),
              _timelineStep(
                'Kết quả xử lý',
                report.resolvedAt,
                resolved,
                resolved
                    ? 'Bên chịu trách nhiệm: ${formatResponsiblePartyLabel(report.responsibleParty)}${report.decisionReason?.isNotEmpty == true ? '\nLý do: ${report.decisionReason}' : ''}'
                    : 'Hồ sơ chưa có kết quả cuối cùng.',
              ),
              if (report.resolutionAction == 'RETURN_AND_REFUND') ...[
                const Divider(),
                const Text('Phương án: Hoàn hàng và hoàn tiền'),
                if (report.returnShipmentId?.isNotEmpty == true) ...[
                  const SizedBox(height: 6),
                  OutlinedButton.icon(
                    onPressed: () {
                      Navigator.pop(context);
                      this.context.push(
                        '/shipments/tracking/${report.returnShipmentId}',
                      );
                    },
                    icon: const Icon(Icons.local_shipping_outlined, size: 16),
                    label: Text(
                      'Theo dõi vận đơn #${report.returnShipmentId!.length > 8 ? report.returnShipmentId!.substring(0, 8) : report.returnShipmentId!}',
                    ),
                  ),
                ] else if (_canBookReturnFromReport(report)) ...[
                  const SizedBox(height: 6),
                  ElevatedButton.icon(
                    onPressed: () {
                      Navigator.pop(context);
                      _bookReturnShipment(report);
                    },
                    icon: const Icon(Icons.assignment_return_rounded, size: 16),
                    label: const Text('Tạo vận đơn hoàn hàng'),
                  ),
                ],
                if (report.refundAmount != null)
                  Text(
                    'Tiền hoàn: ${NumberFormat.currency(locale: 'vi_VN', symbol: '₫', decimalDigits: 0).format(report.refundAmount)}',
                  ),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Đóng'),
          ),
        ],
      ),
    );
  }

  Widget _timelineStep(
    String title,
    DateTime? date,
    bool complete,
    String detail,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            complete ? Icons.check_circle : Icons.radio_button_unchecked,
            color: complete ? AppColors.success : AppColors.textMuted,
            size: 18,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                if (date != null)
                  Text(
                    MaterialLocalizations.of(
                      context,
                    ).formatFullDate(date.toLocal()),
                  ),
                Text(detail, style: Theme.of(context).textTheme.bodySmall),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<Uint8List> _getEvidenceFuture(String evidenceUrl) {
    return _evidenceCache.putIfAbsent(evidenceUrl, () {
      final idMatch = RegExp(
        r'[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}',
      ).firstMatch(evidenceUrl);
      final targetPath = idMatch != null
          ? '/api/v1/reports/evidence/${idMatch.group(0)}'
          : evidenceUrl;
      return ref
          .read(apiClientProvider)
          .dio
          .get<List<int>>(
            targetPath,
            options: Options(responseType: ResponseType.bytes),
          )
          .then((response) {
            final bytes = Uint8List.fromList(response.data ?? const <int>[]);
            if (bytes.isEmpty) {
              throw Exception('Dữ liệu hình ảnh trống.');
            }
            return bytes;
          })
          .catchError((Object err) {
            _evidenceCache.remove(evidenceUrl);
            throw err;
          });
    });
  }

  Future<void> _openEvidence(String evidenceUrl, int index) async {
    Future<Uint8List> imageFuture = _getEvidenceFuture(evidenceUrl);
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (dialogCtx, setDialogState) => Dialog(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: FutureBuilder<Uint8List>(
              future: imageFuture,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return SizedBox(
                    width: 280,
                    height: 200,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(
                          Icons.broken_image_outlined,
                          size: 42,
                          color: Colors.grey,
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Không thể tải ảnh bằng chứng.',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            TextButton(
                              onPressed: () => Navigator.of(dialogCtx).pop(),
                              child: const Text('Đóng'),
                            ),
                            ElevatedButton(
                              onPressed: () {
                                _evidenceCache.remove(evidenceUrl);
                                setDialogState(() {
                                  imageFuture = _getEvidenceFuture(evidenceUrl);
                                });
                              },
                              child: const Text('Thử lại'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  );
                }
                if (!snapshot.hasData) {
                  return const SizedBox(
                    width: 280,
                    height: 180,
                    child: Center(child: CircularProgressIndicator()),
                  );
                }
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Align(
                      alignment: Alignment.centerRight,
                      child: IconButton(
                        tooltip: 'Đóng',
                        onPressed: () => Navigator.of(dialogCtx).pop(),
                        icon: const Icon(Icons.close),
                      ),
                    ),
                    Flexible(
                      child: Image.memory(
                        snapshot.data!,
                        fit: BoxFit.contain,
                        errorBuilder: (_, _, _) => const Padding(
                          padding: EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.broken_image_outlined,
                                size: 42,
                                color: Colors.grey,
                              ),
                              SizedBox(height: 8),
                              Text('Không thể hiển thị định dạng ảnh này.'),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text('Bằng chứng $index'),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _CreateReportSheet extends ConsumerStatefulWidget {
  final String? initialOrderId;
  final String? initialPostId;
  const _CreateReportSheet({this.initialOrderId, this.initialPostId});

  @override
  ConsumerState<_CreateReportSheet> createState() => _CreateReportSheetState();
}

class _CreateReportSheetState extends ConsumerState<_CreateReportSheet> {
  final _formKey = GlobalKey<FormState>();
  final _postIdController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _picker = ImagePicker();
  final List<String> _evidenceUrls = [];
  bool _isOrder = true;
  String? _selectedOrderId;
  String _reason = 'MISLEADING_DESCRIPTION';
  bool _isUploading = false;
  bool _isSubmitting = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    if (widget.initialPostId != null) {
      _isOrder = false;
      _postIdController.text = widget.initialPostId!;
      _reason = 'FRAUD';
    }
    _selectedOrderId = widget.initialOrderId;
  }

  @override
  void dispose() {
    _postIdController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _pickEvidence() async {
    try {
      final files = await _picker.pickMultiImage(imageQuality: 90);
      if (files.isEmpty || !mounted) return;
      setState(() {
        _isUploading = true;
        _errorMessage = null;
      });
      final repository = ref.read(userReportRepositoryProvider);
      for (final file in files) {
        final size = await File(file.path).length();
        if (size > 15 * 1024 * 1024) {
          throw FormatException('Tệp ${file.name} vượt quá 15 MB.');
        }
        final url = await repository.uploadEvidence(file.path);
        if (mounted) setState(() => _evidenceUrls.add(url));
      }
    } catch (error) {
      if (mounted) setState(() => _errorMessage = error.toString());
    } finally {
      if (mounted) setState(() => _isUploading = false);
    }
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    setState(() => _errorMessage = null);
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isSubmitting = true);
    try {
      final repo = ref.read(userReportRepositoryProvider);
      final description = _descriptionController.text.trim();
      if (_isOrder) {
        await repo.createOrderReport(
          orderId: _selectedOrderId!,
          reasonCode: _reason,
          description: description,
          evidenceUrls: _evidenceUrls,
        );
      } else {
        await repo.createListingReport(
          postId: _postIdController.text.trim(),
          reasonCode: _reason,
          description: description,
          evidenceUrls: _evidenceUrls,
        );
      }
      if (mounted) Navigator.of(context).pop(true);
    } catch (error) {
      if (mounted) setState(() => _errorMessage = error.toString());
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final orders = ref
        .watch(buyerOrdersNotifierProvider)
        .orders
        .where(
          (order) =>
              order.canOpenDispute ||
              (widget.initialOrderId != null &&
                  order.id == widget.initialOrderId),
        )
        .toList(growable: false);
    final reasons = _isOrder ? _orderReasons : _listingReasons;
    if (!reasons.containsKey(_reason)) _reason = reasons.keys.first;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: DraggableScrollableSheet(
        expand: false,
        initialChildSize: .92,
        minChildSize: .65,
        maxChildSize: .96,
        builder: (context, scrollController) => Form(
          key: _formKey,
          child: ListView(
            controller: scrollController,
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.black26,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Báo cáo & khiếu nại',
                style: Theme.of(
                  context,
                ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
              ),
              const Text('Bảo vệ quyền lợi người dùng SecondLife'),
              if (widget.initialOrderId == null &&
                  widget.initialPostId == null) ...[
                const SizedBox(height: 16),
                SegmentedButton<bool>(
                  segments: const [
                    ButtonSegment(
                      value: true,
                      label: Text('Đơn hàng'),
                      icon: Icon(Icons.receipt_long),
                    ),
                    ButtonSegment(
                      value: false,
                      label: Text('Bài đăng'),
                      icon: Icon(Icons.storefront),
                    ),
                  ],
                  selected: {_isOrder},
                  onSelectionChanged: (value) => setState(() {
                    _isOrder = value.first;
                    _reason = _isOrder ? 'MISLEADING_DESCRIPTION' : 'FRAUD';
                  }),
                ),
              ],
              const SizedBox(height: 16),
              if (_isOrder) ...[
                DropdownButtonFormField<String>(
                  isExpanded: true,
                  initialValue:
                      orders.any((order) => order.id == _selectedOrderId)
                      ? _selectedOrderId
                      : null,
                  decoration: const InputDecoration(
                    labelText: 'Chọn đơn hàng cần khiếu nại *',
                  ),
                  items: orders
                      .map(
                        (order) => DropdownMenuItem(
                          value: order.id,
                          child: Text(
                            '[${order.id.substring(0, order.id.length > 8 ? 8 : order.id.length)}] ${order.postTitle}',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: (value) =>
                      setState(() => _selectedOrderId = value),
                  validator: (value) =>
                      value == null ? 'Vui lòng chọn đơn hàng' : null,
                ),
                if (orders.isEmpty) ...[
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFFBEB),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: const Color(0xFFFDE68A)),
                    ),
                    child: const Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.info_outline,
                          size: 16,
                          color: Color(0xFFB45309),
                        ),
                        SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Hiện chưa có đơn hàng đủ điều kiện khiếu nại (đơn đã giao trong vòng 48 giờ và tiền Escrow chưa giải ngân).',
                            style: TextStyle(
                              fontSize: 12,
                              color: Color(0xFF92400E),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ] else
                TextFormField(
                  controller: _postIdController,
                  decoration: const InputDecoration(
                    labelText: 'Mã bài đăng cần báo cáo *',
                    hintText: 'Post ID hoặc UUID',
                  ),
                  validator: (value) => value == null || value.trim().isEmpty
                      ? 'Vui lòng nhập mã bài đăng'
                      : null,
                ),
              const SizedBox(height: 14),
              DropdownButtonFormField<String>(
                key: ValueKey<bool>(_isOrder),
                isExpanded: true,
                initialValue: _reason,
                decoration: const InputDecoration(
                  labelText: 'Lý do khiếu nại *',
                ),
                items: reasons.entries
                    .map(
                      (entry) => DropdownMenuItem(
                        value: entry.key,
                        child: Text(entry.value),
                      ),
                    )
                    .toList(),
                onChanged: (value) =>
                    setState(() => _reason = value ?? reasons.keys.first),
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _descriptionController,
                minLines: 4,
                maxLines: 7,
                maxLength: 2000,
                decoration: const InputDecoration(
                  labelText: 'Chi tiết sự việc *',
                  hintText:
                      'Mô tả sự việc, mốc thời gian và sai khác thực tế (tối thiểu 10 ký tự)...',
                  alignLabelWithHint: true,
                ),
                validator: (value) {
                  final length = value?.trim().length ?? 0;
                  if (length < 10) return 'Vui lòng nhập tối thiểu 10 ký tự';
                  if (length > 2000)
                    return 'Mô tả không được vượt quá 2000 ký tự';
                  return null;
                },
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: _isUploading || _isSubmitting ? null : _pickEvidence,
                icon: _isUploading
                    ? const SizedBox.square(
                        dimension: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.upload_file),
                label: Text(
                  _isUploading
                      ? 'Đang tải bằng chứng...'
                      : 'Thêm ảnh bằng chứng (tùy chọn)',
                ),
              ),
              if (_evidenceUrls.isNotEmpty)
                ..._evidenceUrls.asMap().entries.map(
                  (entry) => ListTile(
                    dense: true,
                    leading: const Icon(Icons.image_outlined),
                    title: Text('Tệp bằng chứng ${entry.key + 1}'),
                    subtitle: Text(
                      entry.value,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    trailing: IconButton(
                      tooltip: 'Xóa khỏi khiếu nại',
                      onPressed: _isSubmitting
                          ? null
                          : () => setState(
                              () => _evidenceUrls.removeAt(entry.key),
                            ),
                      icon: const Icon(Icons.close),
                    ),
                  ),
                ),
              if (_errorMessage != null) ...[
                const SizedBox(height: 8),
                Text(
                  _errorMessage!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ],
              const SizedBox(height: 18),
              FilledButton.icon(
                onPressed: _isSubmitting || _isUploading ? null : _submit,
                icon: _isSubmitting
                    ? const SizedBox.square(
                        dimension: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.send),
                label: const Text('Gửi khiếu nại'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
