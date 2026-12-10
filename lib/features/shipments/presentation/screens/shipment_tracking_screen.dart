import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:latlong2/latlong.dart';
import 'package:uuid/uuid.dart';
import 'package:secondlife_app_buyer/core/theme/app_colors.dart';
import 'package:secondlife_app_buyer/shared/widgets/sl_button.dart';
import '../../data/shipment_repository.dart';
import '../../domain/shipment_models.dart';
import '../widgets/tamper_seal_lookup_sheet.dart';

class ShipmentTrackingScreen extends ConsumerStatefulWidget {
  final String shipmentId;
  final ShipmentTrackingModel? initialShipment;

  const ShipmentTrackingScreen({
    super.key,
    required this.shipmentId,
    this.initialShipment,
  });

  @override
  ConsumerState<ShipmentTrackingScreen> createState() =>
      _ShipmentTrackingScreenState();
}

class _ShipmentTrackingScreenState
    extends ConsumerState<ShipmentTrackingScreen> {
  static const _autoRefreshInterval = Duration(seconds: 12);

  Timer? _autoRefreshTimer;
  bool _isSyncingManual = false;
  bool _isRebookingReturn = false;
  ShipmentTrackingBundle? _lastLoadedBundle;
  final MapController _mapController = MapController();
  LatLng? _lastMapCenter;

  final _currencyFormat = NumberFormat.currency(
    locale: 'vi_VN',
    symbol: '₫',
    decimalDigits: 0,
  );
  final _timeOnlyFormat = DateFormat('HH:mm:ss');

  @override
  void initState() {
    super.initState();
    _startLivePolling();
  }

  @override
  void dispose() {
    _autoRefreshTimer?.cancel();
    _mapController.dispose();
    super.dispose();
  }

  void _startLivePolling() {
    _autoRefreshTimer?.cancel();
    _autoRefreshTimer = Timer.periodic(_autoRefreshInterval, (_) {
      if (!mounted) return;
      final latest = _lastLoadedBundle?.tracking;
      if (latest != null && latest.isTerminal) {
        _autoRefreshTimer?.cancel();
        return;
      }
      ref.invalidate(shipmentTrackingBundleProvider(widget.shipmentId));
    });
  }

  Future<void> _handleManualSync({bool showToast = true}) async {
    if (_isSyncingManual) return;
    setState(() => _isSyncingManual = true);
    final repo = ref.read(shipmentRepositoryProvider);
    try {
      await repo.syncTracking(widget.shipmentId);
      ref.invalidate(shipmentTrackingBundleProvider(widget.shipmentId));
      await ref.read(shipmentTrackingBundleProvider(widget.shipmentId).future);
      if (mounted && showToast) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Đã đồng bộ trạng thái mới nhất từ Lalamove'),
            backgroundColor: AppColors.success,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (mounted && showToast) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Không thể đồng bộ: $e'),
            backgroundColor: AppColors.error,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSyncingManual = false);
      }
    }
  }

  Future<void> _handlePullToRefresh() async {
    ref.invalidate(shipmentTrackingBundleProvider(widget.shipmentId));
    try {
      await ref.read(shipmentTrackingBundleProvider(widget.shipmentId).future);
    } catch (_) {}
  }

  Future<void> _handleRebookReturnShipment(ShipmentTrackingModel t) async {
    final orderId = t.orderId?.trim();
    if (_isRebookingReturn || orderId == null || orderId.isEmpty) return;

    setState(() => _isRebookingReturn = true);
    try {
      final repo = ref.read(shipmentRepositoryProvider);
      final newShipment = await repo.createOrderShipment(
        orderId,
        requestId: const Uuid().v4(),
        leg: 'BUYER_TO_SELLER',
      );
      if (!mounted) return;
      final st = newShipment.status.trim().toUpperCase();
      if (st == 'CANCELLED' || st == 'CANCELED' || st == 'FAILED') {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              (newShipment.lastError != null &&
                      newShipment.lastError!.trim().isNotEmpty)
                  ? newShipment.lastError!.trim()
                  : 'Vận đơn hoàn chưa thể kết nối tài xế Lalamove. Vui lòng thử tạo lại.',
            ),
            backgroundColor: AppColors.error,
            behavior: SnackBarBehavior.floating,
          ),
        );
        return;
      }

      ref.invalidate(orderShipmentsProvider(orderId));
      final code = newShipment.trackingNumber.isNotEmpty
          ? '#${newShipment.trackingNumber}'
          : '';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Đã tạo lại vận đơn hoàn Lalamove $code thành công!'),
          backgroundColor: AppColors.success,
          behavior: SnackBarBehavior.floating,
        ),
      );
      if (newShipment.shipmentId.isNotEmpty &&
          newShipment.shipmentId != widget.shipmentId) {
        context.pushReplacement(
          '/shipments/tracking/${newShipment.shipmentId}',
          extra: newShipment,
        );
      } else {
        ref.invalidate(shipmentTrackingBundleProvider(widget.shipmentId));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Không thể tạo lại vận đơn hoàn: $e'),
            backgroundColor: AppColors.error,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isRebookingReturn = false);
      }
    }
  }

  void _copyText(String text, String message) {
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        duration: const Duration(seconds: 2),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  void _showPodPreview(String imageUrl) {
    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.black,
        insetPadding: const EdgeInsets.all(16),
        child: Stack(
          children: [
            InteractiveViewer(
              child: CachedNetworkImage(
                imageUrl: imageUrl,
                fit: BoxFit.contain,
                placeholder: (_, _) => const SizedBox(
                  height: 280,
                  child: Center(
                    child: CircularProgressIndicator(color: Colors.white),
                  ),
                ),
                errorWidget: (_, _, _) => const SizedBox(
                  height: 220,
                  child: Center(
                    child: Icon(
                      Icons.broken_image_outlined,
                      color: Colors.white70,
                      size: 48,
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              top: 8,
              right: 8,
              child: IconButton(
                style: IconButton.styleFrom(backgroundColor: Colors.black54),
                icon: const Icon(Icons.close, color: Colors.white),
                onPressed: () => Navigator.pop(ctx),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bundleAsync = ref.watch(
      shipmentTrackingBundleProvider(widget.shipmentId),
    );

    if (bundleAsync.hasValue) {
      _lastLoadedBundle = bundleAsync.value;
      if (_lastLoadedBundle!.tracking.isTerminal) {
        _autoRefreshTimer?.cancel();
      }
    }

    final bundle = bundleAsync.value ?? _lastLoadedBundle;
    final tracking = bundle?.tracking.mergeFallback(widget.initialShipment);
    final groupedEvents = bundle != null
        ? (bundle.groupedEvents.isNotEmpty
              ? bundle.groupedEvents
              : groupShipmentEvents(bundle.events))
        : const <GroupedShipmentEvent>[];
    final rawEventCount = bundle != null
        ? (bundle.rawEventCount > 0 ? bundle.rawEventCount : bundle.events.length)
        : 0;
    final isRefreshing = bundleAsync.isLoading || _isSyncingManual;
    final isLiveActive = tracking != null && !tracking.isTerminal;

    return Scaffold(
      backgroundColor: const Color(0xFFF6F7F9),
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        elevation: 0,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(height: 1, color: const Color(0xFFE2E8F0)),
        ),
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Flexible(
              child: Text(
                'Quá Trình Giao Hàng',
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF0F172A),
                ),
              ),
            ),
            if (isLiveActive) ...[
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFFECFDF5),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: const Color(0xFFA7F3D0)),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.circle, size: 7, color: Color(0xFF10B981)),
                    SizedBox(width: 4),
                    Text(
                      'Trực tiếp',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF047857),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.verified_outlined, color: Color(0xFF059669)),
            tooltip: 'Tra cứu tem niêm phong',
            onPressed: () {
              final repo = ref.read(shipmentRepositoryProvider);
              TamperSealLookupSheet.show(context, repository: repo);
            },
          ),
          IconButton(
            icon: isRefreshing
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: AppColors.primary,
                    ),
                  )
                : const Icon(Icons.sync_rounded, color: Color(0xFF334155)),
            tooltip: 'Đồng bộ từ Lalamove',
            onPressed: _isSyncingManual ? null : () => _handleManualSync(),
          ),
        ],
      ),
      body: tracking == null || bundle == null
          ? bundleAsync.when(
              data: (_) => const SizedBox.shrink(),
              loading: () => const Center(
                child: CircularProgressIndicator(color: AppColors.primary),
              ),
              error: (error, _) => _buildErrorState(error),
            )
          : RefreshIndicator(
              color: AppColors.primary,
              onRefresh: _handlePullToRefresh,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
                children: [
                  _buildShipmentMetaCard(
                    tracking,
                    bundle.fetchedAt,
                    isRefreshing,
                  ),
                  if (tracking.isCancelledOrInterrupted ||
                      tracking.status.toUpperCase() == 'PENDING_RETRY') ...[
                    const SizedBox(height: 14),
                    _buildInterruptionBanner(tracking, bundle.events),
                  ],
                  if (tracking.pendingDeliveryProofLabel != null) ...[
                    const SizedBox(height: 14),
                    _buildPendingDeliveryProofBanner(tracking),
                  ],
                  if (tracking.canShowDriver && tracking.hasDriverDetails) ...[
                    const SizedBox(height: 14),
                    _buildDriverCard(tracking),
                  ] else if (tracking.effectiveProviderStatus == 'ON_GOING') ...[
                    const SizedBox(height: 14),
                    _buildDriverConnectingBanner(tracking),
                  ] else if (tracking.isDelivered) ...[
                    const SizedBox(height: 14),
                    _buildDeliveryCompletedBanner(),
                  ],
                  if (tracking.hasLiveLocation) ...[
                    const SizedBox(height: 14),
                    _buildLiveDriverMapCard(tracking),
                  ],
                  if (tracking.podUrl != null &&
                      tracking.podUrl!.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    _buildDeliveryProofCard(tracking),
                  ],
                  if (!tracking.isCancelledOrInterrupted) ...[
                    const SizedBox(height: 14),
                    _buildProgressCard(tracking),
                  ],
                  if (tracking.hasRouteDetails) ...[
                    const SizedBox(height: 14),
                    _buildRouteCard(tracking),
                  ],
                  const SizedBox(height: 16),
                  _buildTimelineSection(
                    tracking,
                    groupedEvents,
                    rawEventCount,
                  ),
                  if (!tracking.isTerminal) ...[
                    const SizedBox(height: 20),
                    SlButton(
                      text: 'Đồng Bộ Ngay Từ Lalamove',
                      icon: const Icon(
                        Icons.refresh_rounded,
                        color: Colors.white,
                        size: 20,
                      ),
                      isLoading: _isSyncingManual,
                      onPressed: () => _handleManualSync(),
                    ),
                  ],
                ],
              ),
            ),
    );
  }

  Widget _buildPendingDeliveryProofBanner(ShipmentTrackingModel t) {
    final label = t.pendingDeliveryProofLabel;
    if (label == null) return const SizedBox.shrink();
    final podTime = formatShipmentTimestamp(t.proofOfDeliveryAt);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFBEB),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFFDE68A)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: const BoxDecoration(
              color: Color(0xFFFEF3C7),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.verified_outlined,
              color: Color(0xFFB45309),
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF92400E),
                  ),
                ),
                if (podTime.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    'Thời điểm ghi nhận: $podTime',
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: Color(0xFFB45309),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorState(Object error) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.local_shipping_outlined,
                size: 48,
                color: Colors.grey.shade400,
              ),
              const SizedBox(height: 12),
              const Text(
                'Không thể tải thông tin vận đơn',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF0F172A),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                error.toString(),
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 13, color: Color(0xFF64748B)),
              ),
              const SizedBox(height: 16),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                ),
                onPressed: _handlePullToRefresh,
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: const Text('Thử lại'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildShipmentMetaCard(
    ShipmentTrackingModel t,
    DateTime fetchedAt,
    bool isRefreshing,
  ) {
    final Color badgeBg;
    final Color badgeBorder;
    final Color badgeFg;

    if (t.isDelivered) {
      badgeBg = const Color(0xFFDCFCE7);
      badgeBorder = const Color(0xFF86EFAC);
      badgeFg = const Color(0xFF166534);
    } else if (t.isCancelledOrInterrupted) {
      badgeBg = const Color(0xFFFFE4E6);
      badgeBorder = const Color(0xFFFDA4AF);
      badgeFg = const Color(0xFF9F1239);
    } else {
      badgeBg = const Color(0xFFFEF3C7);
      badgeBorder = const Color(0xFFFCD34D);
      badgeFg = const Color(0xFF92400E);
    }

    final displayFee = t.actualFee ?? t.quotedFee;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0A0F172A),
            blurRadius: 10,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Top row: Tracking Code & Status Badge
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'MÃ VẬN ĐƠN LALAMOVE',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.4,
                        color: Color(0xFF94A3B8),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Flexible(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF8FAFC),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: const Color(0xFFE2E8F0)),
                            ),
                            child: Text(
                              t.trackingNumber.isNotEmpty
                                  ? t.trackingNumber
                                  : 'Đang cấp mã',
                              style: const TextStyle(
                                fontFamily: 'monospace',
                                fontWeight: FontWeight.w800,
                                fontSize: 13.5,
                                color: Color(0xFF0F172A),
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                        if (t.trackingNumber.isNotEmpty) ...[
                          const SizedBox(width: 6),
                          InkWell(
                            borderRadius: BorderRadius.circular(8),
                            onTap: () => _copyText(
                              t.trackingNumber,
                              'Đã sao chép mã vận đơn ${t.trackingNumber}',
                            ),
                            child: Container(
                              padding: const EdgeInsets.all(7),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF1F5F9),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: const Icon(
                                Icons.copy_rounded,
                                size: 16,
                                color: Color(0xFF475569),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: badgeBg,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: badgeBorder),
            ),
            child: Text(
              t.displayStatusTitle,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: badgeFg,
              ),
            ),
          ),

          const Divider(height: 24, color: Color(0xFFE2E8F0)),

          // 2-column Meta Grid matching Web FE (OrderTrackingModal lines 1175-1207)
          Row(
            children: [
              Expanded(
                child: _buildMetaTile(
                  label: 'THỜI ĐIỂM GIAO THỰC TẾ',
                  icon: Icons.check_circle_outline_rounded,
                  iconColor: t.deliveredAt != null
                      ? const Color(0xFF059669)
                      : const Color(0xFF94A3B8),
                  value: t.deliveredAt != null
                      ? formatShipmentTimestamp(t.deliveredAt)
                      : 'Chưa hoàn tất giao',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _buildMetaTile(
                  label: 'CHẶNG GIAO NHẬN',
                  icon: Icons.local_shipping_outlined,
                  iconColor: const Color(0xFFEA580C),
                  value: t.legLabel,
                ),
              ),
            ],
          ),

          // Return shipment actual fee notice (exact Web FE line 1164-1173)
          if (t.isReturnLeg) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(11),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF7ED),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFFDBA74)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Cước trả hàng thực tế: ${t.actualFee == null ? 'đang chờ đối soát' : _currencyFormat.format(t.actualFee)}',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF9A3412),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    t.getReturnReserveMessage(t.quotedFee),
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: Color(0xFF9A3412),
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
          ] else if (displayFee != null) ...[
            // Normal leg: ONLY show fee if backend actually returned a value (no empty placeholders)
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      t.actualFee != null
                          ? 'Cước vận chuyển thực tế'
                          : 'Cước vận chuyển Lalamove',
                      style: const TextStyle(
                        fontSize: 12,
                        color: Color(0xFF64748B),
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    _currencyFormat.format(displayFee),
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF0F172A),
                    ),
                  ),
                ],
              ),
            ),
          ],

          // Carrier + Last synced footer
          const SizedBox(height: 12),
          Row(
            children: [
              Icon(
                isRefreshing ? Icons.sync_rounded : Icons.access_time_rounded,
                size: 14,
                color: const Color(0xFF64748B),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Đối tác: Giao hàng Lalamove • Cập nhật lúc ${_timeOnlyFormat.format(fetchedAt)}',
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: Color(0xFF64748B),
                  ),
                ),
              ),
            ],
          ),

          if (t.shareLink != null && t.shareLink!.isNotEmpty) ...[
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFFEA580C),
                  side: const BorderSide(color: Color(0xFFFDBA74)),
                  backgroundColor: const Color(0xFFFFF7ED),
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                onPressed: () => _copyText(
                  t.shareLink!,
                  'Đã sao chép liên kết theo dõi Lalamove',
                ),
                icon: const Icon(Icons.open_in_new_rounded, size: 17),
                label: const Text(
                  'Sao chép link theo dõi Lalamove',
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ],

          if (t.lastError != null && t.lastError!.isNotEmpty) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(11),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF1F2),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFFECDD3)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.warning_amber_rounded,
                    size: 16,
                    color: Color(0xFFE11D48),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Ghi chú tài xế / cảnh báo Lalamove:',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF9F1239),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          t.lastError!,
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: Color(0xFF9F1239),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildMetaTile({
    required String label,
    required IconData icon,
    required Color iconColor,
    required String value,
  }) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 9.5,
              fontWeight: FontWeight.w800,
              color: Color(0xFF94A3B8),
            ),
          ),
          const SizedBox(height: 4),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 1),
                child: Icon(icon, size: 14, color: iconColor),
              ),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  value,
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF1E293B),
                    height: 1.3,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildInterruptionBanner(
    ShipmentTrackingModel t,
    List<ShipmentTimelineEvent> events,
  ) {
    final canRebook = t.canBuyerRebookReturn(events);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF1F2),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFFECDD3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(
                Icons.warning_amber_rounded,
                size: 18,
                color: Color(0xFFE11D48),
              ),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'SỰ CỐ GIAO VẬN / VẬN ĐƠN BỊ GIÁN ĐOẠN',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFFBE123C),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            t.interruptionDescription,
            style: const TextStyle(
              fontSize: 12,
              color: Color(0xFF9F1239),
              height: 1.4,
            ),
          ),
          if (canRebook) ...[
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF4F46E5),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                onPressed: _isRebookingReturn
                    ? null
                    : () => _handleRebookReturnShipment(t),
                icon: _isRebookingReturn
                    ? const SizedBox(
                        width: 15,
                        height: 15,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.assignment_return_rounded, size: 17),
                label: Text(
                  _isRebookingReturn
                      ? 'Đang tạo lại vận đơn hoàn...'
                      : 'Tạo lại vận đơn hoàn',
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildDriverConnectingBanner(ShipmentTrackingModel t) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFEEF2FF),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFC7D2FE)),
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: const BoxDecoration(
              color: Color(0xFFE0E7FF),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.local_shipping_rounded,
              color: Color(0xFF4338CA),
              size: 22,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFC7D2FE),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: const Text(
                        'TÀI XẾ ĐÃ NHẬN CHUYẾN',
                        style: TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF312E81),
                        ),
                      ),
                    ),
                    if (t.driverId != null && t.driverId!.isNotEmpty) ...[
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          '#${t.driverId}',
                          style: const TextStyle(
                            fontSize: 11,
                            fontFamily: 'monospace',
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF334155),
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 4),
                const Text(
                  'Tài xế Lalamove đang trên đường đến điểm lấy hàng. Đang kết nối tín hiệu tài xế...',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF1E1B4B),
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDeliveryCompletedBanner() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFECFDF5),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFA7F3D0)),
      ),
      child: const Row(
        children: [
          Icon(
            Icons.check_circle_rounded,
            size: 20,
            color: Color(0xFF059669),
          ),
          SizedBox(width: 10),
          Expanded(
            child: Text(
              'Chuyến xe Lalamove đã hoàn tất giao hàng thành công!',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: Color(0xFF064E3B),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Mirrors Web FE Driver Card (OrderTrackingModal lines 1277-1335).
  /// Never renders empty placeholder rows when `phone` or `plateNumber` is null.
  Widget _buildDriverCard(ShipmentTrackingModel t) {
    final hasPhone = t.driverPhone != null && t.driverPhone!.isNotEmpty;
    final hasPlate = t.plateNumber != null && t.plateNumber!.isNotEmpty;

    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF7ED),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFFED7AA)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFFFED7AA),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: const Text(
                  'TÀI XẾ LALAMOVE',
                  style: TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF7C2D12),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Thông tin người vận chuyển',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF1E293B),
                  ),
                ),
              ),
              if (t.hasLiveLocation)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFECFDF5),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: const Color(0xFFA7F3D0)),
                  ),
                  child: const Text(
                    'GPS trực tiếp',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF047857),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              if (t.driverPhoto != null && t.driverPhoto!.isNotEmpty)
                ClipOval(
                  child: CachedNetworkImage(
                    imageUrl: t.driverPhoto!,
                    width: 48,
                    height: 48,
                    fit: BoxFit.cover,
                    errorWidget: (_, _, _) => _buildDriverAvatarFallback(),
                  ),
                )
              else
                _buildDriverAvatarFallback(),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      t.driverName ?? 'Tài xế Lalamove',
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                    if (hasPhone) ...[
                      const SizedBox(height: 3),
                      Text(
                        'SĐT: ${t.driverPhone}',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFFC2410C),
                        ),
                      ),
                    ],
                    if (hasPlate) ...[
                      const SizedBox(height: 3),
                      Text(
                        'Biển số xe: ${t.plateNumber}',
                        style: const TextStyle(
                          fontSize: 12,
                          fontFamily: 'monospace',
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF334155),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (hasPhone)
                IconButton(
                  style: IconButton.styleFrom(
                    backgroundColor: Colors.white,
                    side: const BorderSide(color: Color(0xFFFDBA74)),
                  ),
                  icon: const Icon(
                    Icons.phone_in_talk_rounded,
                    color: Color(0xFFEA580C),
                    size: 20,
                  ),
                  tooltip: 'Sao chép SĐT tài xế',
                  onPressed: () => _copyText(
                    t.driverPhone!,
                    'Đã sao chép SĐT tài xế: ${t.driverPhone}',
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildDriverAvatarFallback() {
    return Container(
      width: 48,
      height: 48,
      decoration: const BoxDecoration(
        color: Color(0xFFFED7AA),
        shape: BoxShape.circle,
      ),
      child: const Icon(
        Icons.person_rounded,
        color: Color(0xFF9A3412),
        size: 26,
      ),
    );
  }

  Widget _buildLiveDriverMapCard(ShipmentTrackingModel t) {
    final point = LatLng(t.driverLat!, t.driverLng!);
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
            child: Row(
              children: [
                const Icon(
                  Icons.my_location_rounded,
                  size: 16,
                  color: Color(0xFFEA580C),
                ),
                const SizedBox(width: 6),
                const Expanded(
                  child: Text(
                    'Vị trí tài xế Lalamove trực tuyến',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF0F172A),
                    ),
                  ),
                ),
                if (t.driverLocationUpdatedAt != null)
                  Text(
                    formatShipmentTimeOnly(t.driverLocationUpdatedAt),
                    style: const TextStyle(
                      fontSize: 11,
                      color: Color(0xFF64748B),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
              ],
            ),
          ),
          SizedBox(
            height: 200,
            child: Builder(
              builder: (_) {
                if (_lastMapCenter != point) {
                  _lastMapCenter = point;
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (!mounted) return;
                    try {
                      _mapController.move(point, 15);
                    } catch (_) {}
                  });
                }
                return FlutterMap(
                  mapController: _mapController,
                  options: MapOptions(
                    initialCenter: point,
                    initialZoom: 15,
                  ),
                  children: [
                    TileLayer(
                      urlTemplate:
                          'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                      userAgentPackageName: 'com.secondlife.app',
                    ),
                    MarkerLayer(
                      markers: [
                        Marker(
                          point: point,
                          width: 40,
                          height: 40,
                          child: Container(
                            decoration: BoxDecoration(
                          color: const Color(0xFFEA580C),
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 2.5),
                          boxShadow: const [
                            BoxShadow(
                              color: Colors.black26,
                              blurRadius: 6,
                              offset: Offset(0, 2),
                            ),
                          ],
                        ),
                        child: const Icon(
                          Icons.local_shipping_rounded,
                          color: Colors.white,
                          size: 20,
                        ),
                      ),
                    ),
                  ],
                ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDeliveryProofCard(ShipmentTrackingModel t) {
    final podUrl = t.podUrl!;
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: const Color(0xFFECFDF5),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFA7F3D0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.photo_camera_outlined,
                size: 20,
                color: Color(0xFF047857),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Ảnh chụp tài xế đã giao hàng thành công (POD)',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 12.5,
                        color: Color(0xFF064E3B),
                      ),
                    ),
                    Text(
                      t.proofOfDeliveryAt != null
                          ? 'Ghi nhận lúc ${formatShipmentTimestamp(t.proofOfDeliveryAt)}'
                          : 'Biên bản chữ ký / ảnh bưu kiện tại cửa',
                      style: const TextStyle(
                        fontSize: 11,
                        color: Color(0xFF047857),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          GestureDetector(
            onTap: () => _showPodPreview(podUrl),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: CachedNetworkImage(
                imageUrl: podUrl,
                height: 170,
                width: double.infinity,
                fit: BoxFit.cover,
                placeholder: (_, _) => Container(
                  height: 170,
                  color: Colors.white,
                  child: const Center(child: CircularProgressIndicator()),
                ),
                errorWidget: (_, _, _) => Container(
                  height: 110,
                  color: Colors.white,
                  child: const Center(
                    child: Text('Không thể tải ảnh xác nhận giao hàng'),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Mirrors Web FE `LalamoveProgress.tsx` 4-step pipeline.
  Widget _buildProgressCard(ShipmentTrackingModel t) {
    const steps = [
      (title: 'Tạo vận đơn', desc: 'Đang điều phối tài xế'),
      (title: 'Tài xế nhận đơn', desc: 'Đang đến lấy hàng'),
      (title: 'Đã lấy kiện', desc: 'Đang trên đường giao'),
      (title: 'Đã giao thành công', desc: 'Đã bàn giao người nhận'),
    ];
    final currentStep = t.progressStepIndex;
    final completeCurrent = t.isDelivered;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(
                Icons.inventory_2_outlined,
                size: 17,
                color: Color(0xFFEA580C),
              ),
              SizedBox(width: 6),
              Expanded(
                child: Text(
                  'TIẾN TRÌNH VẬN CHUYỂN LALAMOVE',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.4,
                    color: Color(0xFF64748B),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: List.generate(steps.length * 2 - 1, (index) {
              if (index.isOdd) {
                final stepBefore = index ~/ 2;
                final completed = currentStep > stepBefore ||
                    (currentStep == stepBefore && completeCurrent);
                return Expanded(
                  child: Container(
                    height: 3,
                    margin: const EdgeInsets.only(top: 13),
                    decoration: BoxDecoration(
                      color: completed
                          ? const Color(0xFF10B981)
                          : const Color(0xFFE2E8F0),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                );
              }
              final step = index ~/ 2;
              final isCurrent = currentStep == step;
              final isDone =
                  currentStep > step || (isCurrent && completeCurrent);

              return SizedBox(
                width: 62,
                child: Column(
                  children: [
                    Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        color: isDone
                            ? const Color(0xFF059669)
                            : isCurrent
                                ? const Color(0xFFEA580C)
                                : const Color(0xFFF1F5F9),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: isDone
                              ? const Color(0xFF059669)
                              : isCurrent
                                  ? const Color(0xFFEA580C)
                                  : const Color(0xFFCBD5E1),
                          width: 1.5,
                        ),
                      ),
                      child: Center(
                        child: isDone
                            ? const Icon(
                                Icons.check_rounded,
                                size: 15,
                                color: Colors.white,
                              )
                            : Text(
                                '${step + 1}',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w800,
                                  color: isCurrent
                                      ? Colors.white
                                      : const Color(0xFF94A3B8),
                                ),
                              ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      steps[step].title,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        height: 1.2,
                        color: isCurrent && !isDone
                            ? const Color(0xFFEA580C)
                            : isDone
                                ? const Color(0xFF0F172A)
                                : const Color(0xFF94A3B8),
                      ),
                    ),
                  ],
                ),
              );
            }),
          ),
        ],
      ),
    );
  }

  Widget _buildRouteCard(ShipmentTrackingModel t) {
    final hasSender = (t.senderName != null && t.senderName!.isNotEmpty) ||
        (t.originAddress != null && t.originAddress!.isNotEmpty);
    final hasReceiver = (t.receiverName != null && t.receiverName!.isNotEmpty) ||
        (t.destinationAddress != null && t.destinationAddress!.isNotEmpty);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(
                Icons.route_outlined,
                size: 17,
                color: Color(0xFFEA580C),
              ),
              SizedBox(width: 6),
              Expanded(
                child: Text(
                  'ĐIỂM LẤY & GIAO HÀNG',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.4,
                    color: Color(0xFF64748B),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (hasSender)
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    width: 22,
                    child: Column(
                      children: [
                        const SizedBox(height: 3),
                        Container(
                          width: 12,
                          height: 12,
                          decoration: BoxDecoration(
                            color: const Color(0xFF10B981),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: const Color(0xFFA7F3D0),
                              width: 3,
                            ),
                          ),
                        ),
                        if (hasReceiver)
                          Expanded(
                            child: Container(
                              width: 2,
                              margin: const EdgeInsets.symmetric(vertical: 4),
                              color: const Color(0xFFE2E8F0),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(bottom: hasReceiver ? 14 : 0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'ĐIỂM LẤY HÀNG',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.4,
                              color: Color(0xFF64748B),
                            ),
                          ),
                          if (t.senderName != null &&
                              t.senderName!.isNotEmpty) ...[
                            const SizedBox(height: 2),
                            Text(
                              '${t.senderName}${t.senderPhone != null ? ' • ${t.senderPhone}' : ''}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 13,
                                color: Color(0xFF0F172A),
                              ),
                            ),
                          ],
                          if (t.originAddress != null &&
                              t.originAddress!.isNotEmpty) ...[
                            const SizedBox(height: 2),
                            Text(
                              t.originAddress!,
                              style: const TextStyle(
                                fontSize: 12,
                                color: Color(0xFF475569),
                                height: 1.35,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          if (hasReceiver)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(
                  width: 22,
                  child: Icon(
                    Icons.location_on_rounded,
                    size: 18,
                    color: AppColors.primary,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'ĐIỂM GIAO HÀNG',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.4,
                          color: Color(0xFF64748B),
                        ),
                      ),
                      if (t.receiverName != null &&
                          t.receiverName!.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          '${t.receiverName}${t.receiverPhone != null ? ' • ${t.receiverPhone}' : ''}',
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                      ],
                      if (t.destinationAddress != null &&
                          t.destinationAddress!.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          t.destinationAddress!,
                          style: const TextStyle(
                            fontSize: 12,
                            color: Color(0xFF475569),
                            height: 1.35,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }

  /// Mirrors Web FE `groupedEvents` Timeline (OrderTrackingModal lines 1398-1487).
  Widget _buildTimelineSection(
    ShipmentTrackingModel t,
    List<GroupedShipmentEvent> events,
    int rawEventCount,
  ) {
    final summaryText =
        '${events.length} mốc tiến trình${rawEventCount > events.length ? ' • $rawEventCount lần cập nhật' : ''}';

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.access_time_rounded,
                size: 17,
                color: Color(0xFFEA580C),
              ),
              const SizedBox(width: 6),
              const Expanded(
                child: Text(
                  'LỊCH SỬ SỰ KIỆN LALAMOVE',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.4,
                    color: Color(0xFF64748B),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  summaryText,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.right,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF64748B),
                  ),
                ),
              ),
            ],
          ),
          const Divider(height: 20, color: Color(0xFFF1F5F9)),

          if (t.effectiveProviderStatus == 'ON_GOING') ...[
            Container(
              margin: const EdgeInsets.only(bottom: 14),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFEEF2FF),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFC7D2FE)),
              ),
              child: const Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.info_outline_rounded,
                    size: 16,
                    color: Color(0xFF4F46E5),
                  ),
                  SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Tài xế đã nhận đơn & đang di chuyển tới lấy hàng.',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF312E81),
                          ),
                        ),
                        SizedBox(height: 3),
                        Text(
                          'Tiến trình tiếp theo "Đã lấy kiện" sẽ tự động cập nhật khi tài xế lấy hàng và xác nhận trên ứng dụng.',
                          style: TextStyle(
                            fontSize: 11,
                            color: Color(0xFF3730A3),
                            height: 1.35,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],

          if (events.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 14),
              child: Center(
                child: Text(
                  'Chưa có nhật ký sự kiện ghi nhận từ Lalamove. Hệ thống sẽ cập nhật khi tài xế nhận đơn và bắt đầu giao.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12,
                    color: Color(0xFF94A3B8),
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ),
            )
          else
            Column(
              children: List.generate(events.length, (index) {
                final ev = events[index];
                final isLast = index == events.length - 1;
                final Color badgeBg;
                final Color badgeFg;
                final Color badgeBorder;

                if (ev.isPositive) {
                  badgeBg = const Color(0xFFDCFCE7);
                  badgeFg = const Color(0xFF166534);
                  badgeBorder = const Color(0xFF86EFAC);
                } else if (ev.isError) {
                  badgeBg = const Color(0xFFFFE4E6);
                  badgeFg = const Color(0xFF9F1239);
                  badgeBorder = const Color(0xFFFDA4AF);
                } else {
                  badgeBg = const Color(0xFFFEF3C7);
                  badgeFg = const Color(0xFF92400E);
                  badgeBorder = const Color(0xFFFCD34D);
                }

                return IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SizedBox(
                        width: 24,
                        child: Column(
                          children: [
                            const SizedBox(height: 4),
                            Container(
                              width: ev.isLatest ? 16 : 12,
                              height: ev.isLatest ? 16 : 12,
                              decoration: BoxDecoration(
                                color: ev.isLatest
                                    ? const Color(0xFFEA580C)
                                    : const Color(0xFFCBD5E1),
                                shape: BoxShape.circle,
                                border: ev.isLatest
                                    ? Border.all(
                                        color: const Color(0xFFFFEDD5),
                                        width: 3,
                                      )
                                    : null,
                              ),
                            ),
                            if (!isLast)
                              Expanded(
                                child: Container(
                                  width: 2,
                                  margin:
                                      const EdgeInsets.symmetric(vertical: 4),
                                  color: const Color(0xFFE2E8F0),
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Container(
                          margin: EdgeInsets.only(bottom: isLast ? 0 : 12),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: ev.isLatest
                                ? const Color(0xFFFFFBF5)
                                : const Color(0xFFFAF8F5),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: ev.isLatest
                                  ? const Color(0xFFFED7AA)
                                  : const Color(0xFFE2E8F0),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Wrap(
                                spacing: 6,
                                runSpacing: 4,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: badgeBg,
                                      borderRadius: BorderRadius.circular(6),
                                      border: Border.all(color: badgeBorder),
                                    ),
                                    child: Text(
                                      ev.title,
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w800,
                                        color: badgeFg,
                                      ),
                                    ),
                                  ),
                                  if (ev.isLatest)
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 6,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFEA580C),
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                      child: const Text(
                                        'HIỆN TẠI',
                                        style: TextStyle(
                                          fontSize: 9,
                                          fontWeight: FontWeight.w800,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                              if (ev.formattedTimeDisplay.isNotEmpty) ...[
                                const SizedBox(height: 5),
                                Text(
                                  ev.formattedTimeDisplay,
                                  style: const TextStyle(
                                    fontSize: 10.5,
                                    fontFamily: 'monospace',
                                    color: Color(0xFF64748B),
                                  ),
                                ),
                              ],
                              const SizedBox(height: 5),
                              Text(
                                ev.description,
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: Color(0xFF334155),
                                  height: 1.35,
                                ),
                              ),
                              if (ev.reason != null &&
                                  ev.reason!.isNotEmpty) ...[
                                const SizedBox(height: 6),
                                Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.all(8),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(
                                      color: const Color(0xFFE2E8F0),
                                    ),
                                  ),
                                  child: Text(
                                    ev.reason!,
                                    style: const TextStyle(
                                      fontSize: 11,
                                      color: Color(0xFF64748B),
                                      fontStyle: FontStyle.italic,
                                    ),
                                  ),
                                ),
                              ],
                              if (ev.count > 1) ...[
                                const SizedBox(height: 5),
                                Text(
                                  'Đã đồng bộ tín hiệu ${ev.count} lần từ hệ thống đối tác Lalamove',
                                  style: const TextStyle(
                                    fontSize: 10,
                                    color: Color(0xFF94A3B8),
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              }),
            ),
        ],
      ),
    );
  }
}
