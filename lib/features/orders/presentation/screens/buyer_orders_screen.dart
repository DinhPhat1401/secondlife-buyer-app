import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../inspection/domain/inspection_models.dart';
import '../../../inspection/presentation/inspection_providers.dart';
import '../../../shipments/presentation/widgets/tamper_seal_lookup_sheet.dart';
import '../../../shipments/presentation/screens/shipment_tracking_screen.dart';
import '../../domain/order_models.dart';
import '../buyer_order_providers.dart';

class BuyerOrdersScreen extends ConsumerStatefulWidget {
  const BuyerOrdersScreen({super.key});

  @override
  ConsumerState<BuyerOrdersScreen> createState() => _BuyerOrdersScreenState();
}

class _BuyerOrdersScreenState extends ConsumerState<BuyerOrdersScreen> with SingleTickerProviderStateMixin {
  late final TabController _mainTabController;
  OrderStatus? _selectedFilter;
  final _currencyFormat = NumberFormat.currency(locale: 'vi_VN', symbol: '₫', decimalDigits: 0);

  @override
  void initState() {
    super.initState();
    _mainTabController = TabController(length: 2, vsync: this);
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
            Expanded(
              child: Text('Xác Nhận Đã Nhận Hàng?'),
            ),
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
            style: ElevatedButton.styleFrom(backgroundColor: Colors.green, foregroundColor: Colors.white),
            onPressed: () async {
              Navigator.pop(context);
              final ok = await ref.read(buyerOrdersNotifierProvider.notifier).confirmDelivery(order.id);
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(ok ? 'Đã hoàn tất đơn hàng và giải ngân cho người bán!' : 'Lỗi cập nhật. Vui lòng thử lại!'),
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

  void _showConfirmFinalPaymentDialog(BuildContext context, dynamic order) {
    final String orderId = order is BuyerOrderModel ? order.id : (order as InspectionOrderModel).id;
    final String formattedPrice = order is BuyerOrderModel ? order.formattedTotal : _currencyFormat.format((order as InspectionOrderModel).postPrice);

    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.payment, color: AppColors.primary),
            SizedBox(width: 8),
            Expanded(
              child: Text('Thanh Toán Tiền Hàng'),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Sản phẩm đã qua kiểm định ĐẠT CHUẨN chất lượng!'),
            const SizedBox(height: 8),
            Text(
              'Số tiền thanh toán: $formattedPrice',
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: AppColors.primary),
            ),
            const SizedBox(height: 8),
            const Text(
              'Sau khi xác nhận thanh toán nốt, đơn hàng sẽ được kích hoạt giao tận nơi kèm Tem Niêm Phong kiểm định.',
              style: TextStyle(fontSize: 12, color: Colors.grey),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Để sau'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary, foregroundColor: Colors.white),
            onPressed: () async {
              Navigator.pop(context);
              final ok = order is BuyerOrderModel
                  ? await ref.read(buyerOrdersNotifierProvider.notifier).confirmFinalPurchase(orderId)
                  : await ref.read(inspectionSubmissionNotifierProvider.notifier).confirmFinalPurchase(orderId);

              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(ok
                        ? 'Thanh toán tiền hàng thành công! Đơn hàng đang chuyển sang chặng giao hàng.'
                        : 'Lỗi thanh toán. Vui lòng kiểm tra số dư ví hoặc thử lại!'),
                    backgroundColor: ok ? Colors.green : Colors.red,
                  ),
                );
              }
            },
            child: const Text('Thanh toán ngay'),
          ),
        ],
      ),
    );
  }

  void _showPayInspectionFeeDialog(BuildContext context, InspectionOrderModel order) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.account_balance_wallet_outlined, color: Color(0xFF0D9488)),
            SizedBox(width: 8),
            Expanded(
              child: Text('Ký Quỹ Phí Kiểm Định'),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Bạn cần ký quỹ số tiền cọc kiểm định: ${_currencyFormat.format(order.buyerFeeShare)}'),
            const SizedBox(height: 8),
            const Text(
              'Tiền cọc sẽ được giữ an toàn tại SecondLife Escrow. KTV chỉ xuất phát khi hai bên đã hoàn tất ký quỹ.',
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
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF0D9488), foregroundColor: Colors.white),
            onPressed: () async {
              Navigator.pop(context);
              final ok = await ref.read(inspectionSubmissionNotifierProvider.notifier).payInspectionFee(order.id);
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(ok ? 'Ký quỹ phí kiểm định thành công!' : 'Lỗi ký quỹ. Vui lòng kiểm tra số dư ví!'),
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

  void _showVideoProofDialog(BuildContext context, String videoUrl) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.play_circle_outline, color: Color(0xFF0D9488)),
            SizedBox(width: 8),
            Expanded(
              child: Text('Video Bằng Chứng KĐ'),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Video quay cận cảnh bo mạch, pin và dán tem niêm phong bởi Kỹ thuật viên:'),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFF3F4F6),
                borderRadius: BorderRadius.circular(8),
              ),
              child: SelectableText(
                videoUrl,
                style: const TextStyle(fontSize: 12, color: Color(0xFF1D4ED8)),
              ),
            ),
            const SizedBox(height: 10),
            const Text(
              'Video được lưu trữ bảo mật 14 ngày trên hệ thống SecondLife để giải quyết khiếu nại.',
              style: TextStyle(fontSize: 11, color: Colors.grey),
            ),
          ],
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
          labelStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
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
                _buildStatusChip('Chờ xác nhận', OrderStatus.pending),
                const SizedBox(width: 8),
                _buildStatusChip('Chờ thanh toán (6h)', OrderStatus.pendingFinalPayment),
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
              await ref.read(buyerOrdersNotifierProvider.notifier).fetchOrders();
            },
            child: state.isLoading
                ? const Center(child: CircularProgressIndicator(color: AppColors.primary))
                : state.filteredOrders.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.receipt_long_outlined, size: 64, color: Colors.grey.shade400),
                            const SizedBox(height: 12),
                            Text(
                              'Bạn chưa có đơn hàng nào trong mục này',
                              style: TextStyle(color: Colors.grey.shade600, fontSize: 14),
                            ),
                          ],
                        ),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.all(16),
                        itemCount: state.filteredOrders.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 12),
                        itemBuilder: (context, index) {
                          final order = state.filteredOrders[index];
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
                  Icon(Icons.verified_user_outlined, size: 64, color: Colors.grey.shade400),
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

          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: orders.length,
            separatorBuilder: (_, _) => const SizedBox(height: 12),
            itemBuilder: (context, index) {
              final order = orders[index];
              return _buildInspectionOrderCard(context, order);
            },
          );
        },
        loading: () => const Center(child: CircularProgressIndicator(color: Color(0xFF0D9488))),
        error: (e, _) => Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text('Lỗi tải danh sách kiểm định: $e', style: const TextStyle(fontSize: 12, color: Colors.red)),
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: () => ref.invalidate(myBuyerInspectionOrdersProvider),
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
        statusBg = Colors.green.shade50;
        statusColor = Colors.green.shade800;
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
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Mã đơn: #${order.id.length > 8 ? order.id.substring(0, 8) : order.id}',
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Colors.grey),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: statusBg,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  order.status.label,
                  style: TextStyle(color: statusColor, fontSize: 11, fontWeight: FontWeight.bold),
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
                child: CachedNetworkImage(
                  imageUrl: order.postThumbnail ?? '',
                  width: 60,
                  height: 60,
                  fit: BoxFit.cover,
                  errorWidget: (_, __, ___) => Container(
                    width: 60,
                    height: 60,
                    color: Colors.grey.shade200,
                    child: const Icon(Icons.image, color: Colors.grey),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      order.postTitle,
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Người bán: ${order.sellerName}',
                      style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      order.formattedTotal,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                        color: AppColors.primary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          if (order.isPendingFinalPayment) ...[
            const SizedBox(height: 12),
            Container(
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
                    children: const [
                      Icon(Icons.timer_outlined, size: 16, color: Color(0xFFC2410C)),
                      SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'Kiểm định ĐẠT! Vui lòng thanh toán nốt tiền hàng trong 6 giờ.',
                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFFC2410C)),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    '• Nếu quá 6 giờ không xác nhận thanh toán nốt, đơn hàng sẽ hủy và tiền cọc kiểm định được chuyển cho Người bán.\n• Video quá trình kiểm định & dán tem niêm phong được lưu trữ 14 ngày.',
                    style: TextStyle(fontSize: 11, color: Color(0xFF9A3412)),
                  ),
                ],
              ),
            ),
          ],

          const Divider(height: 16),

          // Actions
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              if (order.hasInspection)
                OutlinedButton.icon(
                  icon: const Icon(Icons.qr_code, size: 16),
                  label: const Text('Tem niêm phong', style: TextStyle(fontSize: 12)),
                  style: OutlinedButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                  onPressed: () {
                    showModalBottomSheet(
                      context: context,
                      isScrollControlled: true,
                      shape: const RoundedRectangleBorder(
                        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
                      ),
                      builder: (_) => TamperSealLookupSheet(repository: ref.read(shipmentRepositoryProvider)),
                    );
                  },
                ),
              const SizedBox(width: 8),

              if (order.isPendingFinalPayment) ...[
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFE05638),
                    foregroundColor: Colors.white,
                    visualDensity: VisualDensity.compact,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                  onPressed: () => _showConfirmFinalPaymentDialog(context, order),
                  child: const Text('Thanh toán nốt (6h)', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                ),
                const SizedBox(width: 8),
              ],

              if (order.status == OrderStatus.shipping) ...[
                OutlinedButton.icon(
                  icon: const Icon(Icons.navigation_outlined, size: 16, color: Colors.orange),
                  label: const Text('Theo dõi', style: TextStyle(fontSize: 12, color: Colors.orange)),
                  style: OutlinedButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    side: const BorderSide(color: Colors.orange),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                  onPressed: () {
                    context.push('/shipments/tracking/${order.shipmentId ?? order.id}');
                  },
                ),
                const SizedBox(width: 8),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.green,
                    foregroundColor: Colors.white,
                    visualDensity: VisualDensity.compact,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                  onPressed: () => _showConfirmDeliveryDialog(context, order),
                  child: const Text('Đã nhận hàng', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                ),
              ],

              if (order.status == OrderStatus.pending)
                TextButton(
                  onPressed: () async {
                    final ok = await ref.read(buyerOrdersNotifierProvider.notifier).cancelOrder(order.id, reason: 'Người mua đổi ý');
                    if (context.mounted && ok) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Đã hủy đơn hàng thành công')),
                      );
                    }
                  },
                  child: const Text('Hủy đơn', style: TextStyle(color: Colors.red, fontSize: 12)),
                ),
            ],
          ),
        ],
      ),
    );
  }

  // Inspection Order Card Widget
  Widget _buildInspectionOrderCard(BuildContext context, InspectionOrderModel order) {
    Color statusBg = const Color(0xFFF3F4F6);
    Color statusColor = const Color(0xFF374151);

    switch (order.status) {
      case 'WAITING_SELLER_APPROVAL':
        statusBg = const Color(0xFFFEF3C7);
        statusColor = const Color(0xFF92400E);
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

    final needsFeePayment = order.status == 'WAITING_FEE_PAYMENT' && order.buyerPaidAt == null && order.buyerFeeShare > 0;
    final isPassedAndPendingFinal = order.status == 'PASSED' && order.finalPaymentPaidAt == null;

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
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Colors.grey),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: statusBg,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  order.statusLabel,
                  style: TextStyle(color: statusColor, fontSize: 11, fontWeight: FontWeight.bold),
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
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Người bán: ${order.sellerName}',
                      style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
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
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Icon(
                      order.orderType == InspectionOrderType.atHome ? Icons.home_repair_service_rounded : Icons.warehouse_rounded,
                      size: 16,
                      color: const Color(0xFF0F766E),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      order.orderType.label,
                      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Color(0xFF0F766E)),
                    ),
                  ],
                ),
                Text(
                  'Cọc KĐ bạn chịu: ${_currencyFormat.format(order.buyerFeeShare)}',
                  style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.black87),
                ),
              ],
            ),
          ),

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
                  const Icon(Icons.timer_outlined, size: 18, color: Color(0xFFC2410C)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Vui lòng ký quỹ ${_currencyFormat.format(order.buyerFeeShare)} tiền cọc kiểm định trong 6 giờ. Quá hạn đơn sẽ tự động hủy hoàn tiền.',
                      style: const TextStyle(fontSize: 11, color: Color(0xFF9A3412), height: 1.3),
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
                      const Icon(Icons.check_circle_outline, size: 18, color: Color(0xFF15803D)),
                      const SizedBox(width: 8),
                      Text(
                        'Kiểm định ĐẠT CHUẨN (${order.conditionGrade ?? 'Grade A'})!',
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF15803D)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Điểm đánh giá linh kiện: ${order.conditionScore ?? 95}/100. Vui lòng thanh toán nốt tiền mua sản phẩm (${_currencyFormat.format(order.postPrice)}) trong vòng 6 giờ.',
                    style: const TextStyle(fontSize: 11, color: Color(0xFF166534), height: 1.3),
                  ),
                ],
              ),
            ),
          ],

          const Divider(height: 16),

          // Actions for Inspection Order
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              if (order.videoProofUrl != null && order.videoProofUrl!.isNotEmpty) ...[
                OutlinedButton.icon(
                  icon: const Icon(Icons.play_circle_outline, size: 16, color: Color(0xFF0D9488)),
                  label: const Text('Xem Video KĐ', style: TextStyle(fontSize: 12, color: Color(0xFF0D9488))),
                  style: OutlinedButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    side: const BorderSide(color: Color(0xFF0D9488)),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                  onPressed: () => _showVideoProofDialog(context, order.videoProofUrl!),
                ),
                const SizedBox(width: 8),
              ],

              if (order.tamperSealId != null && order.tamperSealId!.isNotEmpty) ...[
                OutlinedButton.icon(
                  icon: const Icon(Icons.qr_code, size: 16),
                  label: const Text('Tem Niêm Phong', style: TextStyle(fontSize: 12)),
                  style: OutlinedButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                  onPressed: () {
                    showModalBottomSheet(
                      context: context,
                      isScrollControlled: true,
                      shape: const RoundedRectangleBorder(
                        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
                      ),
                      builder: (_) => TamperSealLookupSheet(repository: ref.read(shipmentRepositoryProvider)),
                    );
                  },
                ),
                const SizedBox(width: 8),
              ],

              if (needsFeePayment) ...[
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0D9488),
                    foregroundColor: Colors.white,
                    visualDensity: VisualDensity.compact,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                  onPressed: () => _showPayInspectionFeeDialog(context, order),
                  child: const Text('Ký Quỹ Phí KĐ', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                ),
              ],

              if (isPassedAndPendingFinal) ...[
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFE05638),
                    foregroundColor: Colors.white,
                    visualDensity: VisualDensity.compact,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                  onPressed: () => _showConfirmFinalPaymentDialog(context, order),
                  child: const Text('Thanh Toán Mua Hàng (6h)', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}
