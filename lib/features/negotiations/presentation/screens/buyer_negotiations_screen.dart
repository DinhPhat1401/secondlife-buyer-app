import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../shared/widgets/sl_badge.dart';
import '../../domain/negotiation_model.dart';
import '../negotiation_providers.dart';

class BuyerNegotiationsScreen extends ConsumerStatefulWidget {
  const BuyerNegotiationsScreen({super.key});

  @override
  ConsumerState<BuyerNegotiationsScreen> createState() => _BuyerNegotiationsScreenState();
}

class _BuyerNegotiationsScreenState extends ConsumerState<BuyerNegotiationsScreen> {
  String _activeFilter = 'ALL'; // ALL, PENDING, ACCEPTED, REJECTED, CANCELLED

  final NumberFormat _currencyFormatter = NumberFormat.currency(locale: 'vi_VN', symbol: 'đ');

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(buyerNegotiationsNotifierProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text(
          'Lịch Sử Trả Giá',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
        ),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Tải lại',
            onPressed: () =>
                ref.read(buyerNegotiationsNotifierProvider.notifier).fetchNegotiations(),
          ),
        ],
      ),
      body: Column(
        children: [
          _buildFilterChips(),
          Expanded(
            child: _buildBody(state),
          ),
        ],
      ),
    );
  }

  Widget _buildBody(NegotiationsState state) {
    if (state.isLoading) {
      return const Center(child: CircularProgressIndicator(color: AppColors.primary));
    }

    if (state.errorMessage != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline, size: 48, color: AppColors.error),
              const SizedBox(height: 12),
              Text(
                'Lỗi: ${state.errorMessage}',
                style: const TextStyle(color: AppColors.textSecondary),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary),
                onPressed: () =>
                    ref.read(buyerNegotiationsNotifierProvider.notifier).fetchNegotiations(),
                child: const Text('Thử lại', style: TextStyle(color: Colors.white)),
              ),
            ],
          ),
        ),
      );
    }

    final filtered = state.negotiations.where((item) {
      if (_activeFilter == 'ALL') return true;
      final effectiveStatus = item.isEffectivelyExpired
          ? 'EXPIRED'
          : item.status.toUpperCase();
      return effectiveStatus == _activeFilter;
    }).toList();

    if (filtered.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.handshake_outlined, size: 64, color: AppColors.textMuted.withValues(alpha: 0.5)),
              const SizedBox(height: 14),
              const Text(
                'Chưa có yêu cầu trả giá nào',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: AppColors.textPrimary),
              ),
              const SizedBox(height: 6),
              const Text(
                'Bạn có thể đề xuất giá mong muốn cho người bán khi xem chi tiết sản phẩm.',
                style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      );
    }

    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: () =>
          ref.read(buyerNegotiationsNotifierProvider.notifier).fetchNegotiations(),
      child: ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: filtered.length,
        separatorBuilder: (context, index) => const SizedBox(height: 12),
        itemBuilder: (context, index) {
          return _buildNegotiationCard(filtered[index]);
        },
      ),
    );
  }

  Widget _buildFilterChips() {
    final filters = [
      {'label': 'Tất cả', 'value': 'ALL'},
      {'label': 'Chờ phản hồi', 'value': 'PENDING'},
      {'label': 'Đã đồng ý', 'value': 'ACCEPTED'},
      {'label': 'Hoàn tất', 'value': 'COMPLETED'},
      {'label': 'Hết hạn', 'value': 'EXPIRED'},
      {'label': 'Đã từ chối', 'value': 'REJECTED'},
      {'label': 'Đã hủy', 'value': 'CANCELLED'},
    ];

    return Container(
      color: Colors.white,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: filters.map((f) {
            final isSelected = _activeFilter == f['value'];
            return Padding(
              padding: const EdgeInsets.only(right: 8),
              child: FilterChip(
                selected: isSelected,
                label: Text(f['label']!),
                labelStyle: TextStyle(
                  color: isSelected ? Colors.white : AppColors.textPrimary,
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                  fontSize: 13,
                ),
                backgroundColor: AppColors.background,
                selectedColor: AppColors.primary,
                checkmarkColor: Colors.white,
                onSelected: (_) => setState(() => _activeFilter = f['value']!),
              ),
            );
          }).toList(),
        ),
      ),
    );
  }

  Widget _buildNegotiationCard(NegotiationModel n) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.divider),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header: Image + Title + Seller + Status Badge
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: n.productImageUrl != null && n.productImageUrl!.isNotEmpty
                    ? Image.network(
                        n.productImageUrl!,
                        width: 60,
                        height: 60,
                        fit: BoxFit.cover,
                        errorBuilder: (context, error, stackTrace) => _buildPlaceholderImage(),
                      )
                    : _buildPlaceholderImage(),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      n.postTitle,
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        const Icon(Icons.storefront_outlined, size: 14, color: AppColors.textSecondary),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            n.sellerName,
                            style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              _buildStatusBadge(n.isEffectivelyExpired ? 'EXPIRED' : n.status),
            ],
          ),

          const Divider(height: 20),

          // Price Comparison Row
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (n.originalPrice != null) ...[
                Flexible(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Giá niêm yết:', style: TextStyle(fontSize: 12, color: AppColors.textMuted)),
                      Text(
                        _currencyFormatter.format(n.originalPrice),
                        style: const TextStyle(
                          fontSize: 14,
                          decoration: TextDecoration.lineThrough,
                          color: AppColors.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
              ],
              Flexible(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      n.isSellerProposed ? 'Người bán đề xuất:' : 'Giá bạn đề xuất:',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.primary,
                      ),
                    ),
                    Wrap(
                      alignment: WrapAlignment.end,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        Text(
                          _currencyFormatter.format(n.offeredPrice),
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                            color: AppColors.primary,
                          ),
                        ),
                        if (n.discountPercentage != null)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: AppColors.errorLight,
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              '-${n.discountPercentage!.toStringAsFixed(0)}%',
                              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.error),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),

          // Expiry time info
          if (n.expiredAtLocal != null) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                Icon(
                  Icons.schedule_outlined,
                  size: 14,
                  color: n.isEffectivelyExpired
                      ? AppColors.error
                      : AppColors.textMuted,
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    n.isEffectivelyExpired
                        ? 'Đã hết hạn lúc: ${DateFormat('dd/MM/yyyy HH:mm').format(n.expiredAtLocal!)}'
                        : 'Hiệu lực đến: ${DateFormat('dd/MM/yyyy HH:mm').format(n.expiredAtLocal!)}',
                    style: TextStyle(
                      fontSize: 11.5,
                      color: n.isEffectivelyExpired
                          ? AppColors.error
                          : AppColors.textSecondary,
                      fontWeight: n.isEffectivelyExpired
                          ? FontWeight.w600
                          : FontWeight.normal,
                    ),
                  ),
                ),
              ],
            ),
          ],

          // Status & Actions
          if (n.isPending && !n.isEffectivelyExpired) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFFFFBEB),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFFFDE68A)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.hourglass_top_rounded, color: Color(0xFFD97706), size: 16),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      n.isSellerProposed
                          ? 'Người bán đã đề xuất mức giá mới, đang chờ bạn phản hồi'
                          : 'Đang chờ người bán phản hồi đề xuất của bạn...',
                      style: const TextStyle(fontSize: 12, color: Color(0xFF92400E)),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            if (n.isSellerProposed)
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF059669),
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                        padding: const EdgeInsets.symmetric(vertical: 10),
                      ),
                      icon: const Icon(Icons.check_rounded, size: 16),
                      label: const Text('Chấp nhận', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                      onPressed: () => _handleRespondSellerOffer(n, true),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFFE11D48),
                        side: const BorderSide(color: Color(0xFFE11D48)),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                        padding: const EdgeInsets.symmetric(vertical: 10),
                      ),
                      icon: const Icon(Icons.close_rounded, size: 16),
                      label: const Text('Từ chối', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                      onPressed: () => _handleRespondSellerOffer(n, false),
                    ),
                  ),
                ],
              )
            else
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.error,
                        side: const BorderSide(color: AppColors.error),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                        padding: const EdgeInsets.symmetric(vertical: 10),
                      ),
                      onPressed: () => _handleCancel(n.id),
                      child: const Text('Hủy đề xuất', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.primary,
                        side: const BorderSide(color: AppColors.primary),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                        padding: const EdgeInsets.symmetric(vertical: 10),
                      ),
                      icon: const Icon(Icons.chat_bubble_outline_rounded, size: 16),
                      label: const Text('Nhắn tin', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                      onPressed: () => context.push('/chat?postId=${n.postId}'),
                    ),
                  ),
                ],
              ),
          ] else if (n.isAccepted && !n.isEffectivelyExpired) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.successLight,
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Row(
                children: [
                  Icon(Icons.check_circle_rounded, color: AppColors.success, size: 18),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Chưa giữ hàng · Ai thanh toán trước được hàng. Người bán đã đồng ý mức giá này, bạn có thể đặt mua ngay bây giờ.',
                      style: TextStyle(fontSize: 12, color: AppColors.success, fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  flex: 2,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      padding: const EdgeInsets.symmetric(vertical: 11),
                    ),
                    icon: const Icon(Icons.shopping_bag_outlined, size: 18),
                    label: const Text('Mua ngay giá này', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                    onPressed: () => context.push('/checkout?postId=${n.postId}&negotiationId=${n.id}'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.primary,
                      side: const BorderSide(color: AppColors.primary),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      padding: const EdgeInsets.symmetric(vertical: 11),
                    ),
                    icon: const Icon(Icons.chat_bubble_outline_rounded, size: 16),
                    label: const Text('Chat', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                    onPressed: () => context.push('/chat?postId=${n.postId}'),
                  ),
                ),
              ],
            ),
          ] else if (n.isCompleted) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFF0FDFA),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFF99F6E4)),
              ),
              child: const Row(
                children: [
                  Icon(Icons.verified_rounded, color: Color(0xFF0F766E), size: 18),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Bạn đã hoàn tất đặt mua sản phẩm theo mức giá thương lượng này.',
                      style: TextStyle(fontSize: 12, color: Color(0xFF0F766E), fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                style: TextButton.styleFrom(foregroundColor: AppColors.primary),
                icon: const Icon(Icons.receipt_long_outlined, size: 16),
                label: const Text('Xem đơn mua', style: TextStyle(fontSize: 13)),
                onPressed: () => context.go('/orders'),
              ),
            ),
          ] else if (n.isEffectivelyExpired) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFF3F4F6),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFFD1D5DB)),
              ),
              child: const Row(
                children: [
                  Icon(Icons.timer_off_outlined, color: Color(0xFF4B5563), size: 18),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Đề xuất trả giá này đã hết hạn hiệu lực. Bạn có thể xem lại sản phẩm hoặc gửi đề xuất mới.',
                      style: TextStyle(fontSize: 12, color: Color(0xFF4B5563)),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                style: TextButton.styleFrom(foregroundColor: AppColors.primary),
                icon: const Icon(Icons.visibility_outlined, size: 16),
                label: const Text('Xem sản phẩm', style: TextStyle(fontSize: 13)),
                onPressed: () => context.push('/products/${n.postId}'),
              ),
            ),
          ] else if (n.isRejected) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.errorLight,
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Row(
                children: [
                  Icon(Icons.cancel_outlined, color: AppColors.error, size: 18),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Người bán đã từ chối mức giá này.',
                      style: TextStyle(fontSize: 12, color: AppColors.error, fontWeight: FontWeight.w500),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.textPrimary,
                      side: const BorderSide(color: AppColors.divider),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      padding: const EdgeInsets.symmetric(vertical: 10),
                    ),
                    onPressed: () => context.push('/products/${n.postId}'),
                    child: const Text('Xem sản phẩm', style: TextStyle(fontSize: 13)),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.primary,
                      side: const BorderSide(color: AppColors.primary),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      padding: const EdgeInsets.symmetric(vertical: 10),
                    ),
                    icon: const Icon(Icons.chat_bubble_outline_rounded, size: 16),
                    label: const Text('Thương lượng lại', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                    onPressed: () => context.push('/chat?postId=${n.postId}'),
                  ),
                ),
              ],
            ),
          ] else ...[
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                style: TextButton.styleFrom(foregroundColor: AppColors.primary),
                icon: const Icon(Icons.visibility_outlined, size: 16),
                label: const Text('Xem sản phẩm', style: TextStyle(fontSize: 13)),
                onPressed: () => context.push('/products/${n.postId}'),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildPlaceholderImage() {
    return Container(
      width: 60,
      height: 60,
      color: AppColors.divider,
      child: const Icon(Icons.kitchen_outlined, color: AppColors.textMuted, size: 28),
    );
  }

  Widget _buildStatusBadge(String status) {
    switch (status.toUpperCase()) {
      case 'PENDING':
        return SlBadge.warning('Chờ phản hồi');
      case 'ACCEPTED':
        return SlBadge.success('Đã đồng ý');
      case 'REJECTED':
        return SlBadge.error('Đã từ chối');
      case 'CANCELLED':
      case 'CANCELED':
        return SlBadge.neutral('Đã hủy');
      case 'COMPLETED':
        return SlBadge.success('Hoàn tất');
      case 'EXPIRED':
        return SlBadge.neutral('Hết hạn');
      default:
        return SlBadge.neutral('Đang xử lý');
    }
  }

  Future<void> _handleRespondSellerOffer(NegotiationModel n, bool accept) async {
    final notifier = ref.read(buyerNegotiationsNotifierProvider.notifier);
    final success = accept
        ? await notifier.acceptOffer(n.id)
        : await notifier.rejectOffer(n.id);
    if (mounted) {
      if (success) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              accept
                  ? 'Đã chấp nhận mức giá đề xuất!'
                  : 'Đã từ chối mức giá đề xuất.',
            ),
            backgroundColor: accept ? AppColors.success : AppColors.textSecondary,
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Không thể phản hồi đề xuất giá. Vui lòng thử lại!'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    }
  }

  Future<void> _handleCancel(String id) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hủy đề xuất trả giá?'),
        content: const Text('Bạn có chắc chắn muốn hủy yêu cầu thương lượng mức giá này không?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Không')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Hủy đề xuất', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      final success = await ref.read(buyerNegotiationsNotifierProvider.notifier).cancelOffer(id);
      if (mounted) {
        if (success) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Đã hủy đề xuất giá thành công!'), backgroundColor: AppColors.textSecondary),
          );
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Không thể hủy đề xuất giá. Vui lòng thử lại!'), backgroundColor: AppColors.error),
          );
        }
      }
    }
  }
}
