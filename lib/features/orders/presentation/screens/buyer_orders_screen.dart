import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../checkout/domain/checkout_models.dart';
import '../../../checkout/presentation/checkout_providers.dart';
import '../../../checkout/presentation/widgets/order_vietqr_payment_sheet.dart';
import '../../../inspection/domain/inspection_models.dart';
import '../../../inspection/presentation/inspection_providers.dart';
import '../../../inspection/presentation/widgets/inspection_return_fee_card.dart';
import '../../../reviews/presentation/widgets/order_review_sheet.dart';
import '../../../shipments/data/shipment_repository.dart';
import '../../../shipments/domain/shipment_models.dart';
import '../../../shipments/presentation/widgets/tamper_seal_lookup_sheet.dart';
import '../../../../shared/widgets/inspection_deadline_countdown.dart';
import '../../domain/order_models.dart';
import '../buyer_order_providers.dart';

class BuyerOrdersScreen extends ConsumerStatefulWidget {
  final int initialTabIndex;
  final String? initialOrderId;
  final String? initialInspectionId;
  const BuyerOrdersScreen({
    super.key,
    this.initialTabIndex = 0,
    this.initialOrderId,
    this.initialInspectionId,
  });

  @override
  ConsumerState<BuyerOrdersScreen> createState() => _BuyerOrdersScreenState();
}

class _BuyerOrdersScreenState extends ConsumerState<BuyerOrdersScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _mainTabController;
  OrderStatus? _selectedFilter;
  final _currencyFormat = NumberFormat.currency(
    locale: 'vi_VN',
    symbol: '₫',
    decimalDigits: 0,
  );

  @override
  void initState() {
    super.initState();
    _mainTabController = TabController(
      length: 2,
      vsync: this,
      initialIndex: widget.initialTabIndex.clamp(0, 1),
    );
  }

  @override
  void dispose() {
    _mainTabController.dispose();
    super.dispose();
  }

  void _showConfirmDeliveryDialog(BuildContext context, BuyerOrderModel order) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.verified, color: Colors.green),
            SizedBox(width: 8),
            Expanded(child: Text('Xác Nhận Đã Nhận Hàng?')),
          ],
        ),
        content: const Text(
          'Vui lòng chỉ xác nhận khi bạn đã kiểm tra sản phẩm thực tế hoạt động tốt.\n\nSau khi xác nhận, tiền thanh toán trong Escrow sẽ được giải ngân ngay cho người bán.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Kiểm tra thêm'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.green,
              foregroundColor: Colors.white,
            ),
            onPressed: () async {
              Navigator.pop(context);
              final ok = await ref
                  .read(buyerOrdersNotifierProvider.notifier)
                  .confirmDelivery(order.id);
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      ok
                          ? 'Đã hoàn tất đơn hàng và giải ngân cho người bán!'
                          : 'Lỗi cập nhật. Vui lòng thử lại!',
                    ),
                    backgroundColor: ok ? Colors.green : Colors.red,
                  ),
                );
              }
            },
            child: const Text('Xác nhận nhận hàng'),
          ),
        ],
      ),
    );
  }

  void _showBuyerCancelOrderDialog(
    BuildContext context,
    BuyerOrderModel order,
  ) {
    final isPaidEscrow = order.status == OrderStatus.confirmed;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.cancel_outlined, color: Colors.red),
            SizedBox(width: 8),
            Expanded(child: Text('Hủy Đơn Hàng?')),
          ],
        ),
        content: Text(
          isPaidEscrow
              ? 'Đơn hàng chưa bàn giao cho đơn vị vận chuyển. Khi hủy đơn, khoản tiền đã thanh toán sẽ được hoàn lại về Ví SecondLife của bạn.'
              : 'Bạn có chắc muốn hủy đơn hàng đang chờ thanh toán này?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Giữ lại đơn'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            onPressed: () async {
              Navigator.pop(ctx);
              final ok = await ref
                  .read(buyerOrdersNotifierProvider.notifier)
                  .cancelOrder(order.id, reason: 'Người mua yêu cầu hủy đơn');
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      ok
                          ? (isPaidEscrow
                                ? 'Đã hủy đơn và hoàn tiền về Ví SecondLife!'
                                : 'Đã hủy đơn hàng thành công!')
                          : (ref
                                    .read(buyerOrdersNotifierProvider)
                                    .errorMessage ??
                                'Không thể hủy đơn hàng lúc này.'),
                    ),
                    backgroundColor: ok ? Colors.green : Colors.red,
                  ),
                );
              }
            },
            child: const Text('Xác Nhận Hủy'),
          ),
        ],
      ),
    );
  }

  void _showCreateReturnShipmentDialog(
    BuildContext context,
    BuyerOrderModel order,
  ) {
    final reportId = order.orderReturn?.reportId;
    if (reportId == null || reportId.trim().isEmpty) return;

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.assignment_return_rounded, color: Color(0xFF4F46E5)),
            SizedBox(width: 8),
            Expanded(child: Text('Tạo Vận Đơn Hoàn Hàng • Lalamove')),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Khiếu nại trả hàng & hoàn tiền đã được phê duyệt. Hệ thống sẽ tạo mã vận đơn Lalamove chiều hoàn (Người mua → Người bán) theo đúng địa chỉ giao nhận đã lưu trên đơn.',
              style: TextStyle(fontSize: 13, height: 1.4),
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFEEF2FF),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                'Điểm lấy hàng: ${order.deliveryAddress.isNotEmpty ? order.deliveryAddress : "Địa chỉ nhận hàng của bạn"}\nNgười nhận hoàn: ${order.sellerName}',
                style: const TextStyle(fontSize: 12, color: Color(0xFF3730A3)),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Để sau'),
          ),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF4F46E5),
              foregroundColor: Colors.white,
            ),
            icon: const Icon(Icons.local_shipping_outlined, size: 16),
            label: const Text('Tạo Mã Vận Đơn'),
            onPressed: () async {
              Navigator.pop(ctx);
              final shipment = await ref
                  .read(buyerOrdersNotifierProvider.notifier)
                  .createReturnShipment(order.id, reportId: reportId);
              if (!context.mounted) return;
              if (shipment != null) {
                final code = shipment.trackingNumber.isNotEmpty
                    ? '#${shipment.trackingNumber}'
                    : '';
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      'Đã tạo vận đơn hoàn hàng Lalamove $code thành công!',
                    ),
                    backgroundColor: Colors.green,
                  ),
                );
              } else {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      ref.read(buyerOrdersNotifierProvider).errorMessage ??
                          'Không tạo được vận đơn hoàn hàng.',
                    ),
                    backgroundColor: Colors.red,
                  ),
                );
              }
            },
          ),
        ],
      ),
    );
  }

  void _showPayInspectionFeeDialog(
    BuildContext context,
    InspectionOrderModel order,
  ) {
    final buyerFee = order.buyerFeeShare > 0
        ? order.buyerFeeShare
        : (order.buyerCommitmentDeposit > 0
              ? order.buyerCommitmentDeposit
              : 0.0);
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Row(
          children: [
            Icon(
              Icons.account_balance_wallet_outlined,
              color: Color(0xFF0D9488),
            ),
            SizedBox(width: 8),
            Expanded(child: Text('Ký Quỹ Phí Kiểm Định')),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Bạn cần ký quỹ số tiền cọc kiểm định: ${_currencyFormat.format(buyerFee)}',
            ),
            const SizedBox(height: 8),
            if (order.isAtCenter && order.returnShippingReserveFee > 0)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  '• Quỹ dự phòng trả hàng: ${_currencyFormat.format(order.returnShippingReserveFee)}. Khoản này được quyết toán theo kết quả giao dịch và tỷ lệ phí mỗi bên đã đóng.',
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: Color(0xFF0F766E),
                  ),
                ),
              ),
            const Text(
              'Tiền cọc sẽ được giữ an toàn tại SecondLife Escrow. Đơn sẽ chỉ chuyển sang giai đoạn kiểm định khi hai bên hoàn tất ký quỹ.',
              style: TextStyle(fontSize: 12, color: Colors.grey),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Đóng'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF0D9488),
              foregroundColor: Colors.white,
            ),
            onPressed: () async {
              Navigator.pop(context);
              final ok = await ref
                  .read(inspectionSubmissionNotifierProvider.notifier)
                  .payInspectionFee(order.id);
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      ok
                          ? 'Ký quỹ phí kiểm định thành công!'
                          : 'Lỗi ký quỹ. Vui lòng kiểm tra số dư ví!',
                    ),
                    backgroundColor: ok ? Colors.green : Colors.red,
                  ),
                );
              }
            },
            child: const Text('Ký Quỹ Ngay'),
          ),
        ],
      ),
    );
  }

  void _showBuyerRespondProposalDialog(
    BuildContext context,
    InspectionOrderModel order,
  ) {
    bool consentZin = true;
    bool isCounterMode = false;
    int counterBuyerFeePercent = order.buyerFeePercent ?? 50;
    final noteCtrl = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Row(
            children: [
              Icon(Icons.swap_horiz_rounded, color: Color(0xFFD97706)),
              SizedBox(width: 8),
              Expanded(child: Text('Phản Hồi Đề Xuất Phí')),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Người bán đã phản hồi và đề xuất lại phương án chia phí:',
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEF3C7),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFFFDE68A)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Phương án: ${order.feeSplitLabel}',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                          color: Color(0xFF92400E),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Phí bạn cần nộp: ${_currencyFormat.format(order.buyerFeeShare)}',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                          color: Color(0xFFB45309),
                        ),
                      ),
                      if (order.note != null && order.note!.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          'Ghi chú người bán: "${order.note}"',
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontStyle: FontStyle.italic,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  title: const Text(
                    'Đề xuất lại tỷ lệ chia phí (%)',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  value: isCounterMode,
                  onChanged: (v) => setDialogState(() => isCounterMode = v),
                ),
                if (isCounterMode) ...[
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Bạn chịu: $counterBuyerFeePercent%',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                          color: Color(0xFF0F766E),
                        ),
                      ),
                      Text(
                        'Người bán: ${100 - counterBuyerFeePercent}%',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                  Slider(
                    value: counterBuyerFeePercent.toDouble(),
                    min: 0,
                    max: 100,
                    divisions: 20,
                    label: '$counterBuyerFeePercent%',
                    activeColor: const Color(0xFF0D9488),
                    onChanged: (v) => setDialogState(
                      () => counterBuyerFeePercent = v.round(),
                    ),
                  ),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [100, 70, 50, 30, 0].map((pct) {
                      return ChoiceChip(
                        label: Text(
                          pct == 100
                              ? 'Bạn 100%'
                              : (pct == 0
                                    ? 'Seller 100%'
                                    : 'B $pct / S ${100 - pct}'),
                          style: const TextStyle(fontSize: 11),
                        ),
                        selected: counterBuyerFeePercent == pct,
                        onSelected: (_) =>
                            setDialogState(() => counterBuyerFeePercent = pct),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 8),
                ] else ...[
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Checkbox(
                        value: consentZin,
                        activeColor: const Color(0xFF16A34A),
                        onChanged: (val) =>
                            setDialogState(() => consentZin = val ?? true),
                      ),
                      const Expanded(
                        child: Padding(
                          padding: EdgeInsets.only(top: 8),
                          child: Text(
                            'Tôi đồng ý điều khoản tháo mở máy kiểm tra bo mạch (chấp nhận mất tem zin gốc nếu cần).',
                            style: TextStyle(fontSize: 11.5),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 8),
                TextField(
                  controller: noteCtrl,
                  decoration: InputDecoration(
                    labelText: 'Ghi chú phản hồi (tùy chọn)',
                    hintText: 'Nhập tin nhắn đến Người bán...',
                    hintStyle: TextStyle(
                      fontSize: 11,
                      color: Colors.grey.shade400,
                    ),
                    isDense: true,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () async {
                final noteText = noteCtrl.text.trim();
                Navigator.pop(ctx);
                final ok = await ref
                    .read(inspectionSubmissionNotifierProvider.notifier)
                    .buyerRespondRequest(
                      order.id,
                      action: 'REJECT',
                      note: noteText.isEmpty ? null : noteText,
                    );
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        ok
                            ? 'Đã từ chối đề xuất của Người bán'
                            : 'Lỗi phản hồi. Vui lòng thử lại!',
                      ),
                      backgroundColor: ok ? Colors.black87 : Colors.red,
                    ),
                  );
                }
              },
              child: const Text('Từ Chối', style: TextStyle(color: Colors.red)),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF0D9488),
                foregroundColor: Colors.white,
              ),
              onPressed: (!isCounterMode && !consentZin)
                  ? null
                  : () async {
                      final noteText = noteCtrl.text.trim();
                      final derivedPayer = counterBuyerFeePercent >= 100
                          ? 'BUYER_PAYS'
                          : (counterBuyerFeePercent <= 0
                                ? 'SELLER_PAYS'
                                : 'SPLIT_50_50');
                      Navigator.pop(ctx);
                      final ok = await ref
                          .read(inspectionSubmissionNotifierProvider.notifier)
                          .buyerRespondRequest(
                            order.id,
                            action: isCounterMode ? 'COUNTER' : 'ACCEPT',
                            counterFeePayer: isCounterMode
                                ? derivedPayer
                                : null,
                            counterBuyerFeePercent: isCounterMode
                                ? counterBuyerFeePercent
                                : null,
                            buyerConsentZin: isCounterMode ? null : consentZin,
                            note: noteText.isEmpty ? null : noteText,
                          );
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              ok
                                  ? (isCounterMode
                                        ? 'Đã gửi đề xuất chia phí mới cho Người bán!'
                                        : 'Đã đồng ý đề xuất! Đơn chuyển sang bước ký quỹ phí.')
                                  : 'Lỗi phản hồi!',
                            ),
                            backgroundColor: ok ? Colors.green : Colors.red,
                          ),
                        );
                      }
                    },
              child: Text(isCounterMode ? 'Gửi Đề Xuất Lại' : 'Đồng Ý Đề Xuất'),
            ),
          ],
        ),
      ),
    ).whenComplete(noteCtrl.dispose);
  }

  void _showAppointmentCounterDialog(
    BuildContext context,
    InspectionOrderModel order,
  ) {
    final dateFormat = DateFormat('dd/MM/yyyy HH:mm');
    final counterTimeStr = order.counterScheduledAt != null
        ? dateFormat.format(order.counterScheduledAt!)
        : 'Chưa có ngày';
    final shiftStr = order.counterShift == 'MORNING'
        ? 'Buổi sáng (08:00 - 12:00)'
        : order.counterShift == 'AFTERNOON'
        ? 'Buổi chiều (13:00 - 17:00)'
        : order.counterShift ?? '';

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.event_repeat_rounded, color: Color(0xFFF59E0B)),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                'Đề Xuất Dời Lịch Kiểm Định',
                style: TextStyle(fontSize: 16),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Trung tâm hoặc Kỹ thuật viên đề xuất dời lịch hẹn kiểm định tại nhà:',
              style: TextStyle(fontSize: 13, color: AppColors.textPrimary),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFFEF3C7),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFF59E0B)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.calendar_today_outlined,
                        size: 16,
                        color: Color(0xFFD97706),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        'Ngày hẹn mới: $counterTimeStr',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                  if (shiftStr.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        const Icon(
                          Icons.access_time_rounded,
                          size: 16,
                          color: Color(0xFFD97706),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'Ca kiểm định: $shiftStr',
                          style: const TextStyle(fontSize: 12),
                        ),
                      ],
                    ),
                  ],
                  if (order.counterNote != null &&
                      order.counterNote!.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(
                      'Lý do KTV: "${order.counterNote}"',
                      style: const TextStyle(
                        fontSize: 12,
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 10),
            const Text(
              'Lưu ý: Vì KTV đến kiểm định tại địa chỉ của Người bán, Người bán sẽ là bên xác nhận đồng ý khung giờ này trên Seller App.',
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
            ),
          ],
        ),
        actions: [
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx),
            child: const Text(
              'Đã Hiểu',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }

  void _showPassedPurchaseDecisionDialog(
    BuildContext context,
    InspectionOrderModel order, {
    DeliveryAddressModel? selectedAddress,
  }) {
    final orderAddress = order.buyerDeliveryAddress;
    final DeliveryAddressModel buyerAddress = selectedAddress ??
        (orderAddress != null && orderAddress.isValid
            ? orderAddress
            : ref.read(selectedDeliveryAddressProvider));
    final checkoutRepo = ref.read(checkoutRepositoryProvider);
    bool isLoadingQuote = true;
    bool quoteRequested = false;
    String? quoteError;
    ShippingQuoteModel? finalQuote;

    final itemPrice = order.finalItemPrice ?? order.postPrice;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          if (isLoadingQuote && buyerAddress.isValid && !quoteRequested) {
            quoteRequested = true;
            checkoutRepo
                .getShippingQuote(postId: order.postId, address: buyerAddress)
                .then((q) {
                  if (ctx.mounted) {
                    setDialogState(() {
                      finalQuote = q;
                      isLoadingQuote = false;
                      quoteError = null;
                    });
                  }
                })
                .catchError((err) {
                  if (ctx.mounted) {
                    setDialogState(() {
                      isLoadingQuote = false;
                      quoteError = err.toString();
                    });
                  }
                });
          } else if (isLoadingQuote && !buyerAddress.isValid) {
            isLoadingQuote = false;
            quoteError =
                'Hãy chọn địa chỉ nhận hàng hợp lệ để lấy báo giá vận chuyển.';
          }

          final shippingFee = finalQuote?.shippingFee ?? order.finalShippingFee;
          final totalPayable = shippingFee == null
              ? null
              : itemPrice + shippingFee;

          return AlertDialog(
            title: const Row(
              children: [
                Icon(Icons.shopping_bag_outlined, color: AppColors.primary),
                SizedBox(width: 8),
                Expanded(child: Text('Quyết Định Mua Hàng')),
              ],
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Sản phẩm đã qua kiểm định ĐẠT CHUẨN chất lượng!'),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'Giá sản phẩm:',
                              style: TextStyle(fontSize: 12),
                            ),
                            Text(
                              _currencyFormat.format(itemPrice),
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              order.isAtCenter
                                  ? 'Cước Lalamove (Hub → Bạn):'
                                  : 'Cước vận chuyển:',
                              style: const TextStyle(fontSize: 12),
                            ),
                            isLoadingQuote
                                ? const SizedBox(
                                    width: 12,
                                    height: 12,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 1.5,
                                    ),
                                  )
                                : Text(
                                    shippingFee == null
                                        ? 'Chưa có báo giá'
                                        : _currencyFormat.format(shippingFee),
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 13,
                                    ),
                                  ),
                          ],
                        ),
                        const Divider(height: 16),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'Tổng thanh toán:',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                              ),
                            ),
                            Text(
                              totalPayable == null
                                  ? 'Chưa có báo giá'
                                  : _currencyFormat.format(totalPayable),
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                                color: AppColors.primary,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(buyerAddress.isValid
                        ? buyerAddress.address
                        : 'Chưa chọn địa chỉ nhận hàng'),
                    subtitle: buyerAddress.isValid
                        ? Text('${buyerAddress.name} · ${buyerAddress.phone}')
                        : null,
                    trailing: const Icon(Icons.edit_location_alt_outlined),
                    onTap: () async {
                      Navigator.pop(ctx);
                      final selected = await context.push<DeliveryAddressModel>(
                        '/checkout/address',
                        extra: buyerAddress,
                      );
                      if (!context.mounted) return;
                      var effectiveAddress = buyerAddress;
                      if (selected != null && selected.isValid) {
                        try {
                          await ref.read(inspectionRepositoryProvider)
                              .updatePurchaseDeliveryAddress(order.id, selected);
                          effectiveAddress = selected;
                        } catch (_) {
                          if (!context.mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text(
                              'Không thể cập nhật địa chỉ nhận hàng cho đơn này.',
                            )),
                          );
                        }
                      }
                      if (context.mounted) {
                        _showPassedPurchaseDecisionDialog(
                          context,
                          order,
                          selectedAddress: effectiveAddress,
                        );
                      }
                    },
                  ),
                  if (quoteError != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      quoteError!,
                      style: const TextStyle(color: Colors.red, fontSize: 12),
                    ),
                    if (buyerAddress.isValid)
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton(
                          onPressed: () => setDialogState(() {
                            finalQuote = null;
                            quoteError = null;
                            isLoadingQuote = true;
                            quoteRequested = false;
                          }),
                          child: const Text('Thử lại báo giá'),
                        ),
                      ),
                  ],
                  if (order.isAtCenter &&
                      order.returnShippingReserveFee > 0) ...[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF0FDF4),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: const Color(0xFF86EFAC)),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.check_circle_outline,
                            size: 16,
                            color: Color(0xFF15803D),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              'Sau khi thanh toán mua hàng, quỹ dự phòng (${_currencyFormat.format(order.returnShippingReserveFee)}) được quyết toán và hoàn lại cho Buyer/Seller theo phần mỗi bên đã đóng.',
                              style: const TextStyle(
                                fontSize: 11,
                                color: Color(0xFF166534),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  const Text(
                    'Thời hạn thanh toán: 6 giờ kể từ khi có kết quả. Nếu quá hạn không thanh toán, giao dịch tự động hủy.',
                    style: TextStyle(fontSize: 11, color: Colors.grey),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () {
                  Navigator.pop(ctx);
                  _showRejectPurchaseDialog(context, order);
                },
                child: const Text(
                  'Từ Chối Mua',
                  style: TextStyle(color: Colors.red),
                ),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                ),
                onPressed:
                    isLoadingQuote ||
                        finalQuote == null ||
                        !buyerAddress.isValid
                    ? null
                    : () async {
                        Navigator.pop(ctx);
                        final requestId = const Uuid().v4();
                        final ok = await ref
                            .read(inspectionSubmissionNotifierProvider.notifier)
                            .confirmFinalPurchase(
                              order.id,
                              requestId: requestId,
                              shippingQuoteId: finalQuote!.quoteId,
                              deliveryAddress: buyerAddress,
                            );

                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                ok
                                    ? 'Thanh toán tiền hàng thành công! Đơn hàng đang được chuẩn bị giao tới bạn.'
                                    : 'Lỗi thanh toán. Vui lòng kiểm tra lại số dư ví hoặc thử lại!',
                              ),
                              backgroundColor: ok ? Colors.green : Colors.red,
                            ),
                          );
                        }
                      },
                child: const Text('Thanh Toán Ngay'),
              ),
            ],
          );
        },
      ),
    );
  }

  void _showRejectPurchaseDialog(
    BuildContext context,
    InspectionOrderModel order,
  ) {
    String selectedReason =
        'Sản phẩm có vết trầy xước và hao mòn nhiều hơn kỳ vọng';
    final customCtrl = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Row(
            children: [
              Icon(Icons.cancel_outlined, color: Colors.red),
              SizedBox(width: 8),
              Expanded(child: Text('Từ Chối Mua Tiếp')),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Bạn có quyền từ chối mua tiếp sau khi xem kết quả kiểm định. Thiết bị sẽ được hoàn trả cho Người bán.',
                ),
                const SizedBox(height: 12),
                const Text(
                  'Lý do từ chối:',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                ),
                const SizedBox(height: 6),
                ...[
                  'Sản phẩm có vết trầy xước và hao mòn nhiều hơn kỳ vọng',
                  'Linh kiện máy đã bị thay thế',
                  'Pin chai hoặc thời lượng sử dụng kém',
                  'Đổi ý không còn nhu cầu mua nữa',
                  'Lý do khác...',
                ].map(
                  (r) => RadioListTile<String>(
                    title: Text(r, style: const TextStyle(fontSize: 12)),
                    value: r,
                    groupValue: selectedReason,
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    onChanged: (val) => setDialogState(
                      () => selectedReason = val ?? selectedReason,
                    ),
                  ),
                ),
                if (selectedReason == 'Lý do khác...')
                  TextField(
                    controller: customCtrl,
                    decoration: InputDecoration(
                      labelText: 'Nhập chi tiết lý do từ chối',
                      isDense: true,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Quay Lại'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red,
                foregroundColor: Colors.white,
              ),
              onPressed: () async {
                Navigator.pop(ctx);
                final reason =
                    selectedReason == 'Lý do khác...' &&
                        customCtrl.text.trim().isNotEmpty
                    ? customCtrl.text.trim()
                    : selectedReason;

                final ok = await ref
                    .read(inspectionSubmissionNotifierProvider.notifier)
                    .rejectPurchase(order.id, reason: reason);

                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        ok
                            ? 'Đã hủy mua sản phẩm thành công.'
                            : 'Lỗi gửi yêu cầu từ chối!',
                      ),
                      backgroundColor: ok ? Colors.black87 : Colors.red,
                    ),
                  );
                }
              },
              child: const Text('Xác Nhận Hủy Mua'),
            ),
          ],
        ),
      ),
    );
  }

  void _showInspectionReportBottomSheet(
    BuildContext context,
    InspectionOrderModel order,
  ) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => DraggableScrollableSheet(
        initialChildSize: 0.75,
        minChildSize: 0.4,
        maxChildSize: 0.95,
        expand: false,
        builder: (_, scrollCtrl) => SingleChildScrollView(
          controller: scrollCtrl,
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Biên Bản Kiểm Định Chi Tiết',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: order.isPassed
                          ? const Color(0xFFDCFCE7)
                          : const Color(0xFFFEE2E2),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      order.isPassed
                          ? 'ĐẠT CHUẨN'
                          : (order.isFailed ? 'KHÔNG ĐẠT' : order.statusLabel),
                      style: TextStyle(
                        color: order.isPassed
                            ? const Color(0xFF166534)
                            : const Color(0xFF991B1B),
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                order.isAtCenter
                    ? 'Đơn vị kiểm định: ${order.inspectionCenterName != null && order.inspectionCenterName!.isNotEmpty ? order.inspectionCenterName! : "Chưa phân trạm"}'
                    : 'Kỹ thuật viên thực hiện: ${order.inspectorName != null && order.inspectorName!.isNotEmpty ? order.inspectorName! : "Chưa phân công"}',
                style: const TextStyle(fontSize: 12, color: Colors.grey),
              ),
              if (order.conditionGrade != null ||
                  order.conditionScore != null) ...[
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  children: [
                    if (order.conditionGrade != null &&
                        order.conditionGrade!.isNotEmpty)
                      Chip(
                        label: Text(
                          'Xếp loại: ${order.conditionGrade}',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 11,
                          ),
                        ),
                        backgroundColor: const Color(0xFFEFF6FF),
                        padding: EdgeInsets.zero,
                      ),
                    if (order.conditionScore != null)
                      Chip(
                        label: Text(
                          'Điểm chất lượng: ${order.conditionScore}/100',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 11,
                          ),
                        ),
                        backgroundColor: const Color(0xFFF0FDF4),
                        padding: EdgeInsets.zero,
                      ),
                  ],
                ),
              ],
              const Divider(height: 24),

              // Checklist results
              const Text(
                'Hạng Mục Đã Kiểm Tra:',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
              ),
              const SizedBox(height: 8),
              if (order.checklistResults.isEmpty)
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Text(
                    'Chưa có chi tiết checklist từ KTV',
                    style: TextStyle(fontSize: 12, color: Colors.grey),
                  ),
                )
              else
                ...order.checklistResults.map((item) {
                  final isItemPass = item.isPassed == true;
                  final isItemFail = item.isPassed == false;
                  return Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: isItemFail
                            ? Colors.red.shade200
                            : const Color(0xFFE2E8F0),
                      ),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          isItemPass
                              ? Icons.check_circle
                              : (isItemFail
                                    ? Icons.cancel
                                    : Icons.help_outline),
                          size: 18,
                          color: isItemPass
                              ? Colors.green
                              : (isItemFail ? Colors.red : Colors.grey),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                item.title,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 12.5,
                                ),
                              ),
                              if (item.note != null &&
                                  item.note!.isNotEmpty) ...[
                                const SizedBox(height: 2),
                                Text(
                                  item.note!,
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: Colors.black54,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
                }),

              // Evidence Photos
              if (order.evidencePhotoUrls.isNotEmpty) ...[
                const SizedBox(height: 16),
                Text(
                  'Ảnh Bằng Chứng Kiểm Định (${order.evidencePhotoUrls.length} ảnh):',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  height: 90,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: order.evidencePhotoUrls.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 8),
                    itemBuilder: (ctx, i) {
                      final url = order.evidencePhotoUrls[i];
                      return GestureDetector(
                        onTap: () {
                          showDialog(
                            context: ctx,
                            builder: (_) => Dialog(
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(12),
                                child: CachedNetworkImage(
                                  imageUrl: url,
                                  fit: BoxFit.contain,
                                ),
                              ),
                            ),
                          );
                        },
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: CachedNetworkImage(
                            imageUrl: url,
                            width: 90,
                            height: 90,
                            fit: BoxFit.cover,
                            placeholder: (_, __) => Container(
                              width: 90,
                              height: 90,
                              color: Colors.grey.shade200,
                            ),
                            errorWidget: (_, __, ___) => Container(
                              width: 90,
                              height: 90,
                              color: Colors.grey.shade200,
                              child: const Icon(Icons.broken_image, size: 20),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],

              // Video Proofs
              if (order.videoProofUrl != null ||
                  order.unboxingVideoUrl != null) ...[
                const SizedBox(height: 16),
                const Text(
                  'Video Ghi Hình Kỹ Thuật:',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                ),
                const SizedBox(height: 8),
                if (order.videoProofUrl != null &&
                    order.videoProofUrl!.isNotEmpty)
                  ListTile(
                    dense: true,
                    leading: const Icon(
                      Icons.videocam,
                      color: Color(0xFF0D9488),
                    ),
                    title: const Text(
                      'Video kiểm tra bo mạch & test máy',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    subtitle: Text(
                      order.videoProofUrl!,
                      style: const TextStyle(
                        fontSize: 10.5,
                        color: Color(0xFF1D4ED8),
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    trailing: IconButton(
                      icon: const Icon(Icons.copy, size: 16),
                      onPressed: () {
                        Clipboard.setData(
                          ClipboardData(text: order.videoProofUrl!),
                        );
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Đã sao chép link video'),
                          ),
                        );
                      },
                    ),
                  ),
                if (order.unboxingVideoUrl != null &&
                    order.unboxingVideoUrl!.isNotEmpty)
                  ListTile(
                    dense: true,
                    leading: const Icon(
                      Icons.inventory_2_outlined,
                      color: Color(0xFF0D9488),
                    ),
                    title: const Text(
                      'Video mở kiện hàng tại Hub',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    subtitle: Text(
                      order.unboxingVideoUrl!,
                      style: const TextStyle(
                        fontSize: 10.5,
                        color: Color(0xFF1D4ED8),
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    trailing: IconButton(
                      icon: const Icon(Icons.copy, size: 16),
                      onPressed: () {
                        Clipboard.setData(
                          ClipboardData(text: order.unboxingVideoUrl!),
                        );
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Đã sao chép link video'),
                          ),
                        );
                      },
                    ),
                  ),
              ],
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF9F7F5),
      appBar: AppBar(
        title: const Text('Đơn Mua Của Tôi'),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black87,
        elevation: 0.5,
        bottom: TabBar(
          controller: _mainTabController,
          labelColor: AppColors.primary,
          unselectedLabelColor: Colors.grey.shade600,
          indicatorColor: AppColors.primary,
          indicatorWeight: 3,
          labelStyle: const TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 13,
          ),
          tabs: const [
            Tab(text: 'Đơn Hàng Mua'),
            Tab(text: 'Đơn Kiểm Định (KTV)'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _mainTabController,
        children: [
          _buildStandardOrdersTab(context),
          _buildInspectionOrdersTab(context),
        ],
      ),
    );
  }

  // TAB 1: Standard Orders
  Widget _buildStandardOrdersTab(BuildContext context) {
    final state = ref.watch(buyerOrdersNotifierProvider);

    return Column(
      children: [
        // Search input
        Container(
          color: Colors.white,
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 2),
          child: TextField(
            onChanged: (v) => ref
                .read(buyerOrdersNotifierProvider.notifier)
                .setSearchQuery(v),
            onSubmitted: (v) => ref
                .read(buyerOrdersNotifierProvider.notifier)
                .fetchOrders(query: v),
            decoration: InputDecoration(
              hintText: 'Tìm theo tên sản phẩm, người bán, mã đơn...',
              hintStyle: const TextStyle(fontSize: 13),
              prefixIcon: const Icon(Icons.search, size: 20),
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 10,
              ),
              filled: true,
              fillColor: const Color(0xFFF3F4F6),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide.none,
              ),
            ),
          ),
        ),
        // Filter status chips
        Container(
          color: Colors.white,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _buildStatusChip('Tất cả', null),
                const SizedBox(width: 8),
                _buildStatusChip('Chờ thanh toán', OrderStatus.pending),
                _buildStatusChip('Đã thanh toán', OrderStatus.confirmed),
                const SizedBox(width: 8),
                _buildStatusChip(
                  'Chờ trả tiền sau kiểm định',
                  OrderStatus.pendingFinalPayment,
                ),
                const SizedBox(width: 8),
                _buildStatusChip('Đang vận chuyển', OrderStatus.shipping),
                const SizedBox(width: 8),
                _buildStatusChip('Đã nhận hàng', OrderStatus.delivered),
                const SizedBox(width: 8),
                _buildStatusChip('Đã hủy / Quá hạn', OrderStatus.cancelled),
              ],
            ),
          ),
        ),
        const Divider(height: 1),

        Expanded(
          child: RefreshIndicator(
            color: AppColors.primary,
            onRefresh: () async {
              await ref
                  .read(buyerOrdersNotifierProvider.notifier)
                  .fetchOrders();
            },
            child: state.isLoading
                ? const Center(
                    child: CircularProgressIndicator(color: AppColors.primary),
                  )
                : (state.errorMessage != null && state.orders.isEmpty) ||
                      state.filteredOrders.isEmpty
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.receipt_long_outlined,
                          size: 64,
                          color: Colors.grey.shade400,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          state.errorMessage != null && state.orders.isEmpty
                              ? state.errorMessage!
                              : 'Bạn chưa có đơn hàng nào trong mục này',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Colors.grey.shade600,
                            fontSize: 14,
                          ),
                        ),
                        TextButton.icon(
                          onPressed: () => ref
                              .read(buyerOrdersNotifierProvider.notifier)
                              .fetchOrders(),
                          icon: const Icon(Icons.refresh),
                          label: const Text('Tải lại'),
                        ),
                      ],
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: state.filteredOrders.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 12),
                    itemBuilder: (context, index) {
                      final sortedOrders =
                          widget.initialOrderId != null &&
                              widget.initialOrderId!.isNotEmpty
                          ? [
                              ...state.filteredOrders.where(
                                (o) => o.id == widget.initialOrderId,
                              ),
                              ...state.filteredOrders.where(
                                (o) => o.id != widget.initialOrderId,
                              ),
                            ]
                          : state.filteredOrders;
                      final order = sortedOrders[index];
                      return _buildOrderCard(context, order);
                    },
                  ),
          ),
        ),
      ],
    );
  }

  // TAB 2: Inspection Orders
  Widget _buildInspectionOrdersTab(BuildContext context) {
    final inspOrdersAsync = ref.watch(myBuyerInspectionOrdersProvider);

    return RefreshIndicator(
      color: const Color(0xFF0D9488),
      onRefresh: () async {
        ref.invalidate(myBuyerInspectionOrdersProvider);
      },
      child: inspOrdersAsync.when(
        data: (orders) {
          if (orders.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.verified_user_outlined,
                    size: 64,
                    color: Colors.grey.shade400,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Bạn chưa có đơn kiểm định nào',
                    style: TextStyle(color: Colors.grey.shade600, fontSize: 14),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Khi mua hàng chọn "Kiểm Định Kỹ Thuật", đơn sẽ hiện tại đây',
                    style: TextStyle(color: Colors.grey.shade500, fontSize: 12),
                  ),
                ],
              ),
            );
          }

          final ordered = [...orders];
          final targetId = widget.initialInspectionId;
          if (targetId != null) {
            ordered.sort((a, b) {
              if (a.id == targetId) return -1;
              if (b.id == targetId) return 1;
              return 0;
            });
          }
          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount:
                ordered.length +
                (targetId != null &&
                        !orders.any((order) => order.id == targetId)
                    ? 1
                    : 0),
            separatorBuilder: (_, _) => const SizedBox(height: 12),
            itemBuilder: (context, index) {
              if (targetId != null &&
                  !orders.any((order) => order.id == targetId) &&
                  index == 0) {
                return const Card(
                  child: Padding(
                    padding: EdgeInsets.all(14),
                    child: Text(
                      'Không tìm thấy đơn kiểm định này trong danh sách tài khoản.',
                    ),
                  ),
                );
              }
              final orderIndex =
                  targetId != null &&
                      !orders.any((order) => order.id == targetId)
                  ? index - 1
                  : index;
              final order = ordered[orderIndex];
              return _buildInspectionOrderCard(context, order);
            },
          );
        },
        loading: () => const Center(
          child: CircularProgressIndicator(color: Color(0xFF0D9488)),
        ),
        error: (e, _) => Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                'Lỗi tải danh sách kiểm định: $e',
                style: const TextStyle(fontSize: 12, color: Colors.red),
              ),
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: () =>
                    ref.invalidate(myBuyerInspectionOrdersProvider),
                child: const Text('Thử lại'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStatusChip(String label, OrderStatus? status) {
    final isSelected = _selectedFilter == status;
    return GestureDetector(
      onTap: () {
        setState(() => _selectedFilter = status);
        ref.read(buyerOrdersNotifierProvider.notifier).setFilter(status);
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.primary : const Color(0xFFF3F4F6),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: isSelected ? Colors.white : Colors.black87,
            fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
            fontSize: 12,
          ),
        ),
      ),
    );
  }

  Widget _buildOrderCard(BuildContext context, BuyerOrderModel order) {
    Color statusBg = Colors.grey.shade100;
    Color statusColor = Colors.grey.shade800;

    switch (order.status) {
      case OrderStatus.pending:
        statusBg = Colors.amber.shade50;
        statusColor = Colors.amber.shade900;
        break;
      case OrderStatus.pendingFinalPayment:
        statusBg = const Color(0xFFFFF7ED);
        statusColor = const Color(0xFFC2410C);
        break;
      case OrderStatus.confirmed:
        statusBg = Colors.blue.shade50;
        statusColor = Colors.blue.shade800;
        break;
      case OrderStatus.shipping:
        statusBg = Colors.orange.shade50;
        statusColor = Colors.orange.shade900;
        break;
      case OrderStatus.delivered:
        if (order.isAwaitingBuyerReceipt) {
          statusBg = const Color(0xFFECFDF5);
          statusColor = const Color(0xFF047857);
        } else {
          statusBg = Colors.green.shade50;
          statusColor = Colors.green.shade800;
        }
        break;
      case OrderStatus.expired:
      case OrderStatus.cancelled:
        statusBg = Colors.red.shade50;
        statusColor = Colors.red.shade800;
        break;
      case OrderStatus.unknown:
        statusBg = Colors.blue.shade50;
        statusColor = Colors.blue.shade800;
        break;
    }

    final shouldLoadShipments = order.id.isNotEmpty &&
        (order.status == OrderStatus.confirmed ||
            order.status == OrderStatus.shipping ||
            order.status == OrderStatus.delivered ||
            order.orderReturn != null);
    final orderShipmentsAsync = shouldLoadShipments
        ? ref.watch(orderShipmentsProvider(order.id))
        : null;
    final loadedShipments =
        orderShipmentsAsync?.asData?.value ?? const <ShipmentTrackingModel>[];
    final activeOutboundShipment = loadedShipments
        .where((s) => !s.isReturnLeg && !s.isCancelledOrInterrupted)
        .lastOrNull;
    final returnShipment = loadedShipments
        .where((s) => s.isReturnLeg && !s.isCancelledOrInterrupted)
        .lastOrNull;
    final trackableShipmentId = returnShipment?.shipmentId ??
        order.orderReturn?.shipmentId ??
        activeOutboundShipment?.shipmentId ??
        order.shipmentId;
    final hasAnyActiveShipment =
        activeOutboundShipment != null ||
        returnShipment != null ||
        (order.shipmentId != null && order.shipmentId!.isNotEmpty);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFEEEEEE)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Order Header
          Wrap(
            spacing: 12,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                'Mã đơn: #${order.id.length > 8 ? order.id.substring(0, 8) : order.id}',
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                  color: Colors.grey,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: statusBg,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  order.displayStatusLabel,
                  style: TextStyle(
                    color: statusColor,
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const Divider(height: 16),

          // Order Item
          Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child:
                    order.primaryImage != null && order.primaryImage!.isNotEmpty
                    ? CachedNetworkImage(
                        imageUrl: order.primaryImage!,
                        width: 60,
                        height: 60,
                        fit: BoxFit.cover,
                        errorWidget: (_, __, ___) => Container(
                          width: 60,
                          height: 60,
                          color: Colors.grey.shade200,
                          child: const Icon(Icons.image, color: Colors.grey),
                        ),
                      )
                    : Container(
                        width: 60,
                        height: 60,
                        color: Colors.grey.shade200,
                        child: const Icon(Icons.image, color: Colors.grey),
                      ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      order.productTitle,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Người bán: ${order.sellerName}',
                      style: TextStyle(
                        fontSize: 11,
                        color: Colors.grey.shade600,
                      ),
                    ),
                    if (order.deliveryAddress.trim().isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            Icons.location_on_outlined,
                            size: 14,
                            color: Colors.grey.shade600,
                          ),
                          const SizedBox(width: 3),
                          Expanded(
                            child: Text(
                              'Giao đến: ${order.deliveryAddress}',
                              style: TextStyle(
                                fontSize: 11,
                                color: Colors.grey.shade600,
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 4),
                    Text(
                      'Tổng tiền: ${order.formattedTotal}',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                        color: AppColors.primary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          if (order.isAwaitingSellerConfirm) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFEFF6FF),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFFBFDBFE)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.verified_user_outlined,
                    size: 18,
                    color: Color(0xFF1D4ED8),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Đã giữ tiền an toàn trong Ví Escrow • Đang chờ Người bán xác nhận đơn (24h).',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF1E3A8A),
                          ),
                        ),
                        if (order.confirmationDeadline != null) ...[
                          const SizedBox(height: 4),
                          InspectionDeadlineCountdown(
                            key: ValueKey(
                              '${order.id}-seller-confirm-deadline',
                            ),
                            deadline: order.confirmationDeadline!,
                            onExpired: () => ref
                                .read(buyerOrdersNotifierProvider.notifier)
                                .fetchOrders(),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ] else if (order.status == OrderStatus.confirmed &&
              activeOutboundShipment == null) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFF0FDFA),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFF99F6E4)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.inventory_2_outlined,
                    size: 18,
                    color: Color(0xFF0F766E),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      order.isAtCenterInspection
                          ? 'Đơn đã thanh toán đủ. Trung tâm Kiểm định (Hub) đang đóng gói và tạo mã vận đơn Lalamove giao đến bạn.'
                          : (order.isReadyForCarrierPickup
                                ? 'Người bán đã đóng gói sẵn sàng giao • Đang khởi tạo mã vận đơn Lalamove.'
                                : 'Người bán đã xác nhận đơn • Đang đóng gói và tạo mã vận đơn Lalamove để đi đơn.'),
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: Color(0xFF115E59),
                        height: 1.3,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],

          if (activeOutboundShipment != null) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF7ED),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFFFED7AA)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.local_shipping_outlined,
                        size: 16,
                        color: Color(0xFFEA580C),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'Vận đơn ${activeOutboundShipment.carrier.isNotEmpty ? activeOutboundShipment.carrier.toUpperCase() : "LALAMOVE"}: #${activeOutboundShipment.trackingNumber.isNotEmpty ? activeOutboundShipment.trackingNumber : activeOutboundShipment.shipmentId.substring(0, 8)}',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF9A3412),
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      InkWell(
                        onTap: () {
                          final code =
                              activeOutboundShipment.trackingNumber.isNotEmpty
                              ? activeOutboundShipment.trackingNumber
                              : activeOutboundShipment.shipmentId;
                          Clipboard.setData(ClipboardData(text: code));
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Đã sao chép mã vận đơn'),
                              duration: Duration(seconds: 1),
                            ),
                          );
                        },
                        child: const Padding(
                          padding: EdgeInsets.all(2),
                          child: Icon(
                            Icons.copy_rounded,
                            size: 14,
                            color: Color(0xFF9A3412),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${activeOutboundShipment.legLabel}${activeOutboundShipment.statusDescription.isNotEmpty ? " • ${activeOutboundShipment.statusDescription}" : ""}',
                    style: const TextStyle(
                      fontSize: 11,
                      color: Color(0xFF7C2D12),
                    ),
                  ),
                  if (activeOutboundShipment.driverName != null &&
                      activeOutboundShipment.driverName!.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      'Tài xế: ${activeOutboundShipment.driverName}${activeOutboundShipment.plateNumber != null ? " (${activeOutboundShipment.plateNumber})" : ""}',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF7C2D12),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],

          if (order.isAwaitingBuyerReceipt &&
              order.rawStatus.toUpperCase() == 'DELIVERED') ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFECFDF5),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFF6EE7B7)),
              ),
              child: const Row(
                children: [
                  Icon(
                    Icons.task_alt_rounded,
                    size: 18,
                    color: Color(0xFF059669),
                  ),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Đơn vị vận chuyển đã giao hàng thành công. Vui lòng kiểm tra sản phẩm và bấm "Đã nhận hàng" để hoàn tất giải ngân Escrow.',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: Color(0xFF065F46),
                        height: 1.3,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],

          if (order.orderReturn != null) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFEEF2FF),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFFC7D2FE)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.assignment_return_outlined,
                        size: 16,
                        color: Color(0xFF4338CA),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          order.orderReturn!.refundedAt != null
                              ? 'Đã hoàn hàng & hoàn tiền về Ví SecondLife'
                              : (order.orderReturn!.orderCode != null
                                    ? 'Vận đơn hoàn hàng Lalamove: #${order.orderReturn!.orderCode}'
                                    : 'Khiếu nại trả hàng đã được duyệt • Vui lòng tạo vận đơn hoàn hàng'),
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF3730A3),
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (order.orderReturn!.shipmentStatus != null &&
                      order.orderReturn!.shipmentStatus!.isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Text(
                      'Trạng thái chuyến hoàn: ${order.orderReturn!.shipmentStatus}',
                      style: const TextStyle(
                        fontSize: 11,
                        color: Color(0xFF4338CA),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],

          const Divider(height: 16),

          // Actions
          Wrap(
            alignment: WrapAlignment.end,
            spacing: 8,
            runSpacing: 6,
            children: [
              if (order.hasInspection &&
                  order.tamperSealId != null &&
                  order.tamperSealId!.isNotEmpty)
                OutlinedButton.icon(
                  icon: const Icon(Icons.qr_code, size: 16),
                  label: const Text(
                    'Tem niêm phong',
                    style: TextStyle(fontSize: 12),
                  ),
                  style: OutlinedButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  onPressed: () {
                    showModalBottomSheet(
                      context: context,
                      isScrollControlled: true,
                      shape: const RoundedRectangleBorder(
                        borderRadius: BorderRadius.vertical(
                          top: Radius.circular(20),
                        ),
                      ),
                      builder: (_) => TamperSealLookupSheet(
                        repository: ref.read(shipmentRepositoryProvider),
                      ),
                    );
                  },
                ),

              if (hasAnyActiveShipment ||
                  order.status == OrderStatus.shipping ||
                  order.rawStatus.toUpperCase() == 'DELIVERED')
                OutlinedButton.icon(
                  icon: const Icon(
                    Icons.navigation_outlined,
                    size: 16,
                    color: Colors.orange,
                  ),
                  label: Text(
                    returnShipment != null ||
                            (order.orderReturn?.shipmentId?.isNotEmpty ?? false)
                        ? 'Theo dõi đơn hoàn'
                        : 'Theo dõi',
                    style: const TextStyle(fontSize: 12, color: Colors.orange),
                  ),
                  style: OutlinedButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    side: const BorderSide(color: Colors.orange),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  onPressed: () {
                    context.push(
                      '/shipments/tracking/${trackableShipmentId ?? order.id}',
                    );
                  },
                ),

              if (order.canCreateReturnShipment)
                ElevatedButton.icon(
                  icon: const Icon(Icons.assignment_return_rounded, size: 16),
                  label: const Text(
                    'Tạo Vận Đơn Hoàn Hàng',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF4F46E5),
                    foregroundColor: Colors.white,
                    visualDensity: VisualDensity.compact,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  onPressed: () =>
                      _showCreateReturnShipmentDialog(context, order),
                ),

              if (order.canConfirmDelivered)
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.green,
                    foregroundColor: Colors.white,
                    visualDensity: VisualDensity.compact,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  onPressed: order.hasActiveDispute
                      ? null
                      : () => _showConfirmDeliveryDialog(context, order),
                  child: const Text(
                    'Đã nhận hàng',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                  ),
                ),

              if (order.status == OrderStatus.pending)
                ElevatedButton.icon(
                  icon: const Icon(Icons.qr_code_2_rounded, size: 16),
                  label: const Text(
                    'Thanh toán VietQR',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0D9488),
                    foregroundColor: Colors.white,
                    visualDensity: VisualDensity.compact,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  onPressed: () =>
                      showOrderVietQrPaymentSheet(context, ref, order.id),
                ),

              if (order.canCancel && activeOutboundShipment == null)
                TextButton(
                  onPressed: () => _showBuyerCancelOrderDialog(context, order),
                  child: const Text(
                    'Hủy đơn',
                    style: TextStyle(color: Colors.red, fontSize: 12),
                  ),
                ),

              if (order.status == OrderStatus.delivered &&
                  !order.isAwaitingBuyerReceipt)
                ElevatedButton.icon(
                  icon: const Icon(Icons.star_rate_rounded, size: 16),
                  label: const Text(
                    'Đánh giá',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFF59E0B),
                    foregroundColor: Colors.white,
                    visualDensity: VisualDensity.compact,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  onPressed: () => showOrderReviewSheet(
                    context,
                    orderId: order.id,
                    productTitle: order.postTitle,
                  ),
                ),

              if (order.status != OrderStatus.pending &&
                  order.status != OrderStatus.cancelled &&
                  order.status != OrderStatus.expired)
                TextButton.icon(
                  onPressed: () =>
                      context.push('/disputes?orderId=${order.id}'),
                  icon: const Icon(Icons.gavel_outlined, size: 16),
                  label: const Text(
                    'Khiếu nại',
                    style: TextStyle(fontSize: 12),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  // Inspection Order Card Widget
  Widget _buildInspectionOrderCard(
    BuildContext context,
    InspectionOrderModel order,
  ) {
    Color statusBg = const Color(0xFFF3F4F6);
    Color statusColor = const Color(0xFF374151);

    switch (order.status) {
      case 'WAITING_SELLER_APPROVAL':
        statusBg = const Color(0xFFFEF3C7);
        statusColor = const Color(0xFF92400E);
        break;
      case 'WAITING_BUYER_APPROVAL':
        statusBg = const Color(0xFFFEF3C7);
        statusColor = const Color(0xFFB45309);
        break;
      case 'WAITING_FEE_PAYMENT':
        statusBg = const Color(0xFFFFF7ED);
        statusColor = const Color(0xFFC2410C);
        break;
      case 'SCHEDULED':
      case 'CONFIRMED_PENDING_DISPATCH':
        statusBg = const Color(0xFFEFF6FF);
        statusColor = const Color(0xFF1D4ED8);
        break;
      case 'SHIPPING_TO_CENTER':
        statusBg = const Color(0xFFEDE9FE);
        statusColor = const Color(0xFF6D28D9);
        break;
      case 'INSPECTING':
        statusBg = const Color(0xFFF0FDF4);
        statusColor = const Color(0xFF15803D);
        break;
      case 'PASSED':
        statusBg = const Color(0xFFDCFCE7);
        statusColor = const Color(0xFF166534);
        break;
      case 'FAILED':
      case 'CANCELLED':
        statusBg = const Color(0xFFFEE2E2);
        statusColor = const Color(0xFF991B1B);
        break;
      default:
        break;
    }

    final needsFeePayment =
        order.isWaitingFeePayment && order.buyerPaidAt == null;
    final isPassedAndPendingFinal =
        order.isPassed && order.finalPaymentPaidAt == null;
    final isWaitingBuyer = order.isWaitingBuyerApproval;
    final feePaymentExpired =
        order.paymentDeadline?.isBefore(DateTime.now()) ?? false;
    final finalPaymentExpired =
        order.finalPaymentDeadline?.isBefore(DateTime.now()) ?? false;

    // Check shipments for Hub legs (SELLER_TO_CENTER, CENTER_TO_BUYER, CENTER_TO_SELLER)
    final shipmentsAsync =
        (order.isAtCenter &&
            !const {
              'WAITING_SELLER_APPROVAL',
              'WAITING_BUYER_APPROVAL',
              'WAITING_FEE_PAYMENT',
            }.contains(order.status.toUpperCase()))
        ? ref.watch(inspectionOrderShipmentsProvider(order.id))
        : null;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header: Code & Status
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Mã KĐ: #${order.id.length > 8 ? order.id.substring(0, 8) : order.id}',
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                  color: Colors.grey,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: statusBg,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  order.statusLabel,
                  style: TextStyle(
                    color: statusColor,
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const Divider(height: 16),

          // Product Row
          Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: order.postImageUrls.isNotEmpty
                    ? CachedNetworkImage(
                        imageUrl: order.postImageUrls.first,
                        width: 60,
                        height: 60,
                        fit: BoxFit.cover,
                        errorWidget: (_, __, ___) => Container(
                          width: 60,
                          height: 60,
                          color: Colors.grey.shade200,
                          child: const Icon(Icons.image, color: Colors.grey),
                        ),
                      )
                    : Container(
                        width: 60,
                        height: 60,
                        color: Colors.grey.shade200,
                        child: const Icon(Icons.image, color: Colors.grey),
                      ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      order.postTitle,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Người bán: ${order.sellerName}',
                      style: TextStyle(
                        fontSize: 11,
                        color: Colors.grey.shade600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Giá máy: ${_currencyFormat.format(order.postPrice)}',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                        color: AppColors.primary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),

          // Inspection Spec Pills
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: Wrap(
              spacing: 10,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Row(
                  children: [
                    Icon(
                      order.isAtHome
                          ? Icons.home_repair_service_rounded
                          : Icons.warehouse_rounded,
                      size: 16,
                      color: const Color(0xFF0F766E),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      order.orderType.label,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF0F766E),
                      ),
                    ),
                  ],
                ),
                Text(
                  'Cọc KĐ bạn chịu: ${_currencyFormat.format(order.buyerFeeShare)}',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: Colors.black87,
                  ),
                ),
              ],
            ),
          ),

          // WAITING_BUYER_APPROVAL Banner
          if (isWaitingBuyer) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFFEF3C7),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFFFDE68A)),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.info_outline,
                    size: 18,
                    color: Color(0xFFB45309),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Người bán đề xuất phương án chia phí: ${order.feePayer.label}. Vui lòng phản hồi đề xuất.',
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: Color(0xFF92400E),
                        height: 1.3,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],

          // 6H Escrow Fee Countdown Banner
          if (needsFeePayment) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF7ED),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFFFDBA74)),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.timer_outlined,
                    size: 18,
                    color: Color(0xFFC2410C),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Ký quỹ ${_currencyFormat.format(order.buyerFeeShare)} phí kiểm định trước hạn. Quá hạn, đơn có thể tự động hủy theo trạng thái backend.',
                          style: const TextStyle(
                            fontSize: 11,
                            color: Color(0xFF9A3412),
                            height: 1.3,
                          ),
                        ),
                        if (order.paymentDeadline != null) ...[
                          const SizedBox(height: 4),
                          InspectionDeadlineCountdown(
                            key: ValueKey(
                              '${order.id}-inspection-fee-deadline',
                            ),
                            deadline: order.paymentDeadline!,
                            onExpired: () =>
                                ref.invalidate(myBuyerInspectionOrdersProvider),
                          ),
                        ] else
                          const Text(
                            'Chưa nhận được hạn thanh toán; kéo để làm mới trạng thái.',
                            style: TextStyle(
                              fontSize: 10,
                              color: Color(0xFF9A3412),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],

          // PASSED Banner
          if (isPassedAndPendingFinal) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFF0FDF4),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFF86EFAC)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.check_circle_outline,
                        size: 18,
                        color: Color(0xFF15803D),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'Kiểm định ĐẠT CHUẨN${order.conditionGrade != null ? " (${order.conditionGrade})" : ""}!',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF15803D),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${order.conditionScore != null ? "Điểm đánh giá linh kiện: ${order.conditionScore}/100. " : ""}Vui lòng xem biên bản kiểm định và thanh toán trước hạn trên đơn.',
                    style: const TextStyle(
                      fontSize: 11,
                      color: Color(0xFF166534),
                      height: 1.3,
                    ),
                  ),
                  if (order.finalPaymentDeadline != null) ...[
                    const SizedBox(height: 4),
                    InspectionDeadlineCountdown(
                      key: ValueKey('${order.id}-final-payment-deadline'),
                      deadline: order.finalPaymentDeadline!,
                      onExpired: () =>
                          ref.invalidate(myBuyerInspectionOrdersProvider),
                    ),
                  ],
                ],
              ),
            ),
          ],

          // Hub Shipments Card (SELLER_TO_CENTER / CENTER_TO_BUYER / CENTER_TO_SELLER)
          if (shipmentsAsync != null)
            shipmentsAsync.when(
              data: (shipments) {
                final forwardShipment = shipments
                    .where((s) => !s.isReturnLeg && !s.isCancelledOrInterrupted)
                    .lastOrNull;
                final retShipment = shipments
                    .where((s) => s.isReturnLeg)
                    .firstOrNull;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (forwardShipment != null)
                      Container(
                        margin: const EdgeInsets.only(top: 10),
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: const Color(0xFFEFF6FF),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: const Color(0xFFBFDBFE)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Row(
                                    children: [
                                      const Icon(
                                        Icons.local_shipping_outlined,
                                        size: 16,
                                        color: Color(0xFF1D4ED8),
                                      ),
                                      const SizedBox(width: 6),
                                      Expanded(
                                        child: Text(
                                          forwardShipment.legLabel,
                                          style: const TextStyle(
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.bold,
                                            color: Color(0xFF1E3A8A),
                                          ),
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                InkWell(
                                  onTap: () => context.push(
                                    '/shipments/tracking/${forwardShipment.shipmentId}',
                                  ),
                                  child: const Text(
                                    'Theo dõi >',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                      color: Color(0xFF1D4ED8),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Mã Lalamove: #${forwardShipment.trackingNumber}${forwardShipment.statusDescription.isNotEmpty ? " (${forwardShipment.statusDescription})" : ""}',
                              style: const TextStyle(
                                fontSize: 11,
                                color: Colors.black87,
                              ),
                            ),
                          ],
                        ),
                      ),
                    if (retShipment != null && !order.isBuyerRejectedOrExpired)
                      Container(
                        margin: const EdgeInsets.only(top: 10),
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFF7ED),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: const Color(0xFFFDBA74)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Row(
                                  children: [
                                    Icon(
                                      Icons.assignment_return_outlined,
                                      size: 16,
                                      color: Color(0xFFC2410C),
                                    ),
                                    SizedBox(width: 6),
                                    Text(
                                      'Vận đơn hoàn trả về Người bán:',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.bold,
                                        color: Color(0xFFC2410C),
                                      ),
                                    ),
                                  ],
                                ),
                                InkWell(
                                  onTap: () => context.push(
                                    '/shipments/tracking/${retShipment.shipmentId}',
                                  ),
                                  child: const Text(
                                    'Xem hành trình >',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                      color: Color(0xFF0F766E),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Mã: ${retShipment.trackingNumber} (${retShipment.statusDescription})',
                              style: const TextStyle(
                                fontSize: 11,
                                color: Colors.black87,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              retShipment.getReturnReserveMessage(
                                order.returnShippingReserveFee,
                              ),
                              style: const TextStyle(
                                fontSize: 10.5,
                                color: Color(0xFF9A3412),
                                fontStyle: FontStyle.italic,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                );
              },
              loading: () => const SizedBox.shrink(),
              error: (_, __) => const SizedBox.shrink(),
            ),

          InspectionReturnFeeCard(
            order: order,
            hasReturnShipment:
                shipmentsAsync?.asData?.value.any((s) => s.isReturnLeg) == true,
          ),

          const Divider(height: 16),

          // Actions for Inspection Order
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.end,
            children: [
              if (order.isPassed ||
                  order.isFailed ||
                  order.conditionScore != null ||
                  order.checklistResults.isNotEmpty ||
                  order.evidencePhotoUrls.isNotEmpty ||
                  order.videoProofUrl != null) ...[
                OutlinedButton.icon(
                  icon: const Icon(
                    Icons.verified_outlined,
                    size: 16,
                    color: Color(0xFF0D9488),
                  ),
                  label: const Text(
                    'Chứng Nhận KĐ',
                    style: TextStyle(fontSize: 12, color: Color(0xFF0D9488)),
                  ),
                  style: OutlinedButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    side: const BorderSide(color: Color(0xFF0D9488)),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  onPressed: () =>
                      _showInspectionReportBottomSheet(context, order),
                ),
              ],

              if (order.tamperSealId != null &&
                  order.tamperSealId!.isNotEmpty) ...[
                OutlinedButton.icon(
                  icon: const Icon(Icons.qr_code, size: 16),
                  label: const Text(
                    'Tem Niêm Phong',
                    style: TextStyle(fontSize: 12),
                  ),
                  style: OutlinedButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  onPressed: () {
                    showModalBottomSheet(
                      context: context,
                      isScrollControlled: true,
                      shape: const RoundedRectangleBorder(
                        borderRadius: BorderRadius.vertical(
                          top: Radius.circular(20),
                        ),
                      ),
                      builder: (_) => TamperSealLookupSheet(
                        repository: ref.read(shipmentRepositoryProvider),
                        initialSealId: order.tamperSealId,
                      ),
                    );
                  },
                ),
              ],

              if (order.appointmentStatus == 'COUNTERED_BY_CENTER' ||
                  order.counterScheduledAt != null) ...[
                ElevatedButton.icon(
                  icon: const Icon(Icons.event_repeat_rounded, size: 16),
                  label: const Text(
                    'Dời Lịch Hẹn KTV',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFF59E0B),
                    foregroundColor: Colors.white,
                    visualDensity: VisualDensity.compact,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  onPressed: () =>
                      _showAppointmentCounterDialog(context, order),
                ),
              ],

              if (isWaitingBuyer) ...[
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFD97706),
                    foregroundColor: Colors.white,
                    visualDensity: VisualDensity.compact,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  onPressed: () =>
                      _showBuyerRespondProposalDialog(context, order),
                  child: const Text(
                    'Phản Hồi Đề Xuất',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                  ),
                ),
              ],

              if (needsFeePayment) ...[
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0D9488),
                    foregroundColor: Colors.white,
                    visualDensity: VisualDensity.compact,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  onPressed: feePaymentExpired
                      ? null
                      : () => _showPayInspectionFeeDialog(context, order),
                  child: Text(
                    feePaymentExpired ? 'Đang cập nhật hạn' : 'Ký Quỹ Phí KĐ',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],

              if (isPassedAndPendingFinal) ...[
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFE05638),
                    foregroundColor: Colors.white,
                    visualDensity: VisualDensity.compact,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  onPressed: finalPaymentExpired
                      ? null
                      : () => _showPassedPurchaseDecisionDialog(context, order),
                  child: Text(
                    finalPaymentExpired
                        ? 'Đang cập nhật hạn'
                        : 'Quyết Định Mua Hàng',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}
