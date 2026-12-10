import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/address_formatter.dart';
import '../../../auth/presentation/auth_providers.dart';
import '../../../catalog/presentation/catalog_providers.dart';
import '../../../negotiations/presentation/widgets/make_offer_dialog.dart';
import '../../../reviews/presentation/order_review_providers.dart';
import '../../../reviews/presentation/widgets/seller_reviews_sheet.dart';
import '../../../shipments/data/shipment_repository.dart';
import '../../../shipments/presentation/widgets/tamper_seal_lookup_sheet.dart';
import '../../domain/marketplace_models.dart';
import '../marketplace_providers.dart';

class ProductDetailScreen extends ConsumerStatefulWidget {
  final String postId;

  const ProductDetailScreen({super.key, required this.postId});

  @override
  ConsumerState<ProductDetailScreen> createState() =>
      _ProductDetailScreenState();
}

class _ProductDetailScreenState extends ConsumerState<ProductDetailScreen> {
  int _currentImageIndex = 0;

  @override
  Widget build(BuildContext context) {
    final productAsync = ref.watch(postDetailProvider(widget.postId));

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: const Text('Chi Tiết Sản Phẩm'),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black87,
        elevation: 0.5,
        actions: [
          IconButton(
            icon: const Icon(Icons.share_outlined),
            tooltip: 'Chia sẻ liên kết sản phẩm',
            onPressed: () {
              final shareUrl = 'https://secondlife.vn/products/${widget.postId}';
              Clipboard.setData(ClipboardData(text: shareUrl));
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('Đã sao chép liên kết sản phẩm: $shareUrl'),
                ),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.flag_outlined),
            tooltip: 'Báo cáo vi phạm',
            onPressed: () => context.push('/disputes?postId=${widget.postId}'),
          ),
        ],
      ),
      body: productAsync.when(
        data: (product) => _buildContent(context, product),
        loading: () => const Center(
          child: CircularProgressIndicator(color: AppColors.primary),
        ),
        error: (e, _) => Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text('Lỗi tải sản phẩm: $e'),
              const SizedBox(height: 12),
              ElevatedButton(
                onPressed: () =>
                    ref.invalidate(postDetailProvider(widget.postId)),
                child: const Text('Thử lại'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _listingStatusLabel(String status) {
    switch (status.toUpperCase()) {
      case 'SOLD':
        return 'Đã bán';
      case 'INACTIVE':
        return 'Tạm ngừng bán';
      case 'RETURNING':
        return 'Đang hoàn hàng về người bán';
      case 'RESERVED':
      case 'PENDING':
      case 'PENDING_ORDER':
        return 'Đang được giữ hàng';
      case 'HIDDEN':
      case 'ARCHIVED':
      case 'DELETED':
        return 'Tin đã ẩn';
      default:
        return 'Không còn mở bán';
    }
  }

  Widget _buildContent(BuildContext context, MarketplaceProductModel product) {
    final authState = ref.watch(authNotifierProvider);
    final isAuthenticated = authState.isAuthenticated;
    final currentUser = authState.user;
    final isOwnListing =
        currentUser != null &&
        currentUser.id.isNotEmpty &&
        currentUser.id == product.sellerId;
    final isListingActive = product.status.toUpperCase() == 'ACTIVE';
    final canTransact = isListingActive && !isOwnListing;

    final validImages = product.imageUrls
        .where((u) => u.trim().isNotEmpty)
        .toList();
    if (validImages.isEmpty && product.primaryImage.isNotEmpty) {
      validImages.add(product.primaryImage);
    }

    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Image gallery
                Stack(
                  children: [
                    SizedBox(
                      height: 320,
                      child: validImages.isNotEmpty
                          ? PageView.builder(
                              itemCount: validImages.length,
                              onPageChanged: (idx) =>
                                  setState(() => _currentImageIndex = idx),
                              itemBuilder: (context, idx) {
                                return CachedNetworkImage(
                                  imageUrl: validImages[idx],
                                  fit: BoxFit.cover,
                                  placeholder: (_, __) =>
                                      Container(color: Colors.grey.shade200),
                                  errorWidget: (_, __, ___) => Container(
                                    color: Colors.grey.shade200,
                                    child: const Icon(
                                      Icons.broken_image,
                                      size: 64,
                                      color: Colors.grey,
                                    ),
                                  ),
                                );
                              },
                            )
                          : Container(
                              color: Colors.grey.shade200,
                              child: const Icon(
                                Icons.inventory_2_outlined,
                                size: 64,
                                color: Colors.grey,
                              ),
                            ),
                    ),
                    if (validImages.length > 1)
                      Positioned(
                        bottom: 12,
                        right: 16,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black.withOpacity(0.6),
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Text(
                            '${_currentImageIndex + 1}/${validImages.length}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),

                // Price & Title Section
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            product.formattedPrice,
                            style: const TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.bold,
                              color: AppColors.primary,
                            ),
                          ),
                          if (product.formattedOriginalPrice != null)
                            Text(
                              product.formattedOriginalPrice!,
                              style: TextStyle(
                                fontSize: 14,
                                color: Colors.grey.shade500,
                                decoration: TextDecoration.lineThrough,
                              ),
                            ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF1F5F9),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(
                                color: const Color(0xFFCBD5E1),
                              ),
                            ),
                            child: Text(
                              product.conditionLabel,
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF334155),
                              ),
                            ),
                          ),
                          if (product.isPreInspected)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: product.isWithinInspectionCooldown
                                    ? const Color(0xFFCCFBF1)
                                    : const Color(0xFFF1F5F9),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.verified_rounded,
                                    size: 13,
                                    color: product.isWithinInspectionCooldown
                                        ? const Color(0xFF0F766E)
                                        : const Color(0xFF475569),
                                  ),
                                  const SizedBox(width: 4),
                                  Flexible(
                                    child: Text(
                                      product.isWithinInspectionCooldown
                                          ? (product.formattedInspectedDate != null
                                                ? 'Đã kiểm định ${product.formattedInspectedDate} · Bảo chứng 60 ngày'
                                                : 'Đã kiểm định · Bảo chứng 60 ngày')
                                          : 'Đã kiểm định (quá 60 ngày)',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.bold,
                                        color: product.isWithinInspectionCooldown
                                            ? const Color(0xFF0F766E)
                                            : const Color(0xFF475569),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          if (!isListingActive)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: product.isPaused
                                    ? const Color(0xFFFEF3C7)
                                    : const Color(0xFFFEE2E2),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                _listingStatusLabel(product.status),
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.bold,
                                  color: product.isPaused
                                      ? const Color(0xFF92400E)
                                      : const Color(0xFFB91C1C),
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text(
                        product.title,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF1E293B),
                          height: 1.3,
                        ),
                      ),
                      const SizedBox(height: 10),
                      _buildListingMetadataChips(context, product),
                      if (product.isPaused) ...[
                        const SizedBox(height: 12),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFFFBEB),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: const Color(0xFFFDE68A)),
                          ),
                          child: const Row(
                            children: [
                              Icon(
                                Icons.pause_circle_outline_rounded,
                                color: Color(0xFFB45309),
                                size: 22,
                              ),
                              SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Sản phẩm đang tạm ngừng bán',
                                      style: TextStyle(
                                        color: Color(0xFF92400E),
                                        fontWeight: FontWeight.bold,
                                        fontSize: 13,
                                      ),
                                    ),
                                    SizedBox(height: 2),
                                    Text(
                                      'Người bán đang tạm ẩn sản phẩm này. Bạn không thể mua, trả giá hoặc yêu cầu kiểm định lúc này.',
                                      style: TextStyle(
                                        color: Color(0xFFB45309),
                                        fontSize: 11.5,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: 12),

                      // Escrow protection banner
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF0FDF4),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: const Color(0xFFDCFCE7)),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.shield_outlined,
                              color: Color(0xFF16A34A),
                              size: 22,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Bảo Vệ Thanh Toán Escrow 48H',
                                    style: TextStyle(
                                      color: Color(0xFF166534),
                                      fontWeight: FontWeight.bold,
                                      fontSize: 12,
                                    ),
                                  ),
                                  Text(
                                    'Tiền chỉ được giải ngân cho người bán sau khi bạn nhận và kiểm tra máy.',
                                    style: TextStyle(
                                      color: Colors.green.shade700,
                                      fontSize: 11,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),

                      // Pre-listing verified inspection badge OR generic inspection add-on banner
                      if (product.isPreInspected)
                        _buildPreInspectedCard(
                          context,
                          product,
                          canTransact: canTransact,
                          isAuthenticated: isAuthenticated,
                        )
                      else if (!product.isPaused)
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF0FDFA),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: const Color(0xFFCCFBF1)),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.verified_user_outlined,
                                color: Color(0xFF0F766E),
                                size: 22,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        const Expanded(
                                          child: Text(
                                            'Hỗ Trợ Kiểm Định Kỹ Thuật',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              color: Color(0xFF0F766E),
                                              fontWeight: FontWeight.bold,
                                              fontSize: 12,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 6),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 5,
                                            vertical: 1,
                                          ),
                                          decoration: BoxDecoration(
                                            color: const Color(0xFFFEF3C7),
                                            borderRadius: BorderRadius.circular(
                                              4,
                                            ),
                                          ),
                                          child: const Text(
                                            'Tại nhà / Trung tâm kiểm định',
                                            style: TextStyle(
                                              fontSize: 9,
                                              fontWeight: FontWeight.bold,
                                              color: Color(0xFF92400E),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    Text(
                                      'Kỹ thuật viên kiểm tra bo mạch, quay video test và dán tem niêm phong. Tùy chọn khi bấm Mua Ngay.',
                                      style: TextStyle(
                                        color: Colors.teal.shade800,
                                        fontSize: 11,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      if (product.hasShippingPackage) ...[
                        const SizedBox(height: 8),
                        _buildShippingPackageCard(product),
                      ],
                    ],
                  ),
                ),

                const Divider(
                  height: 1,
                  thickness: 8,
                  color: Color(0xFFF3F4F6),
                ),

                // Seller Card
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 24,
                        backgroundColor: AppColors.primary.withOpacity(0.12),
                        backgroundImage: product.sellerAvatar != null
                            ? NetworkImage(product.sellerAvatar!)
                            : null,
                        child: product.sellerAvatar == null
                            ? const Icon(Icons.person, color: AppColors.primary)
                            : null,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              product.sellerName,
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Consumer(
                              builder: (ctx, ref, _) {
                                final summaryAsync = ref.watch(
                                  sellerReviewSummaryProvider(product.sellerId),
                                );
                                return summaryAsync.when(
                                  data: (summary) {
                                    if (summary == null ||
                                        summary.totalReviews == 0) {
                                      return InkWell(
                                        onTap: () => showSellerReviewsSheet(
                                          context,
                                          sellerId: product.sellerId,
                                          sellerName: product.sellerName,
                                        ),
                                        child: Text(
                                          'Chưa có đánh giá • Xem hồ sơ',
                                          style: TextStyle(
                                            fontSize: 11.5,
                                            color: Colors.grey.shade600,
                                          ),
                                        ),
                                      );
                                    }
                                    return InkWell(
                                      onTap: () => showSellerReviewsSheet(
                                        context,
                                        sellerId: product.sellerId,
                                        sellerName: product.sellerName,
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          const Icon(
                                            Icons.star_rounded,
                                            size: 15,
                                            color: Colors.amber,
                                          ),
                                          const SizedBox(width: 3),
                                          Text(
                                            '${summary.averageRating.toStringAsFixed(1)} (${summary.totalReviews} đánh giá)',
                                            style: const TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w600,
                                              color: Color(0xFFB45309),
                                            ),
                                          ),
                                          const SizedBox(width: 2),
                                          const Icon(
                                            Icons.chevron_right,
                                            size: 14,
                                            color: Color(0xFFB45309),
                                          ),
                                        ],
                                      ),
                                    );
                                  },
                                  loading: () => const SizedBox.shrink(),
                                  error: (_, _) => const SizedBox.shrink(),
                                );
                              },
                            ),
                            const SizedBox(height: 4),
                            Row(
                              children: [
                                const Icon(
                                  Icons.location_on_outlined,
                                  size: 14,
                                  color: AppColors.textSecondary,
                                ),
                                const SizedBox(width: 4),
                                Expanded(
                                  child: Text(
                                    AddressFormatter.formatProvinceOnly(
                                      product.sellerAddress,
                                    ),
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: Colors.grey.shade600,
                                      fontWeight: FontWeight.w500,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      if (!isOwnListing)
                        OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            side: const BorderSide(color: AppColors.primary),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 6,
                            ),
                          ),
                          onPressed: () {
                            if (!isAuthenticated) {
                              context.push('/login');
                              return;
                            }
                            // Navigate to Chat
                            context.push('/chat?postId=${product.id}');
                          },
                          child: const Text(
                            'Chat ngay',
                            style: TextStyle(
                              color: AppColors.primary,
                              fontSize: 12,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),

                const Divider(
                  height: 1,
                  thickness: 8,
                  color: Color(0xFFF3F4F6),
                ),

                // Description
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Mô Tả Sản Phẩm',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 12),
                      if (product.description.trim().isNotEmpty)
                        MarkdownBody(
                          data: product.description,
                          selectable: true,
                          styleSheet:
                              MarkdownStyleSheet.fromTheme(
                                Theme.of(context),
                              ).copyWith(
                                p: TextStyle(
                                  fontSize: 14,
                                  color: Colors.grey.shade800,
                                  height: 1.55,
                                ),
                                h1: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFF1E293B),
                                  height: 1.4,
                                ),
                                h2: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFF1E293B),
                                  height: 1.35,
                                ),
                                h3: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFF1E293B),
                                  height: 1.3,
                                ),
                                strong: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF1E293B),
                                ),
                                listBullet: TextStyle(
                                  fontSize: 14,
                                  color: Colors.grey.shade800,
                                ),
                                code: const TextStyle(
                                  backgroundColor: Color(0xFFF1F5F9),
                                  fontSize: 13,
                                  color: AppColors.primary,
                                  fontFamily: 'monospace',
                                ),
                                codeblockDecoration: BoxDecoration(
                                  color: const Color(0xFFF8FAFC),
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: const Color(0xFFE2E8F0),
                                  ),
                                ),
                                blockquoteDecoration: BoxDecoration(
                                  color: const Color(0xFFFFF7ED),
                                  borderRadius: BorderRadius.circular(6),
                                  border: const Border(
                                    left: BorderSide(
                                      color: AppColors.primary,
                                      width: 4,
                                    ),
                                  ),
                                ),
                              ),
                        )
                      else
                        Text(
                          'Người bán chưa cung cấp mô tả chi tiết cho sản phẩm này.',
                          style: TextStyle(
                            fontSize: 14,
                            color: Colors.grey.shade600,
                            fontStyle: FontStyle.italic,
                          ),
                        ),
                      const SizedBox(height: 24),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),

        // Bottom CTA Sticky Bar
        Container(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          decoration: BoxDecoration(
            color: Colors.white,
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.08),
                blurRadius: 10,
                offset: const Offset(0, -4),
              ),
            ],
          ),
          child: SafeArea(
            top: false,
            child: !canTransact
                ? Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: product.isPaused
                          ? const Color(0xFFFFFBEB)
                          : const Color(0xFFF1F5F9),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: product.isPaused
                            ? const Color(0xFFFDE68A)
                            : const Color(0xFFCBD5E1),
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (product.isPaused) ...[
                          const Icon(
                            Icons.pause_circle_outline_rounded,
                            size: 18,
                            color: Color(0xFFB45309),
                          ),
                          const SizedBox(width: 8),
                        ],
                        Expanded(
                          child: Text(
                            isOwnListing
                                ? 'Đây là sản phẩm do chính bạn đăng bán. Bạn không thể tự mua hoặc trả giá.'
                                : product.isPaused
                                    ? 'Sản phẩm đang tạm ngừng bán'
                                    : 'Sản phẩm hiện ${_listingStatusLabel(product.status).toLowerCase()} và không thể đặt mua.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: product.isPaused
                                  ? const Color(0xFF92400E)
                                  : const Color(0xFF475569),
                            ),
                          ),
                        ),
                      ],
                    ),
                  )
                : Row(
                    children: [
                      // Chat button
                      IconButton(
                        style: IconButton.styleFrom(
                          backgroundColor: const Color(0xFFF3F4F6),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        icon: const Icon(
                          Icons.chat_bubble_outline_rounded,
                          color: AppColors.primary,
                        ),
                        onPressed: () {
                          if (!isAuthenticated) {
                            context.push('/login');
                            return;
                          }
                          context.push('/chat?postId=${product.id}');
                        },
                      ),
                      const SizedBox(width: 8),

                      // Make Offer button
                      Expanded(
                        flex: 2,
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            side: const BorderSide(
                              color: AppColors.primary,
                              width: 1.5,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          onPressed: () {
                            if (!isAuthenticated) {
                              context.push('/login');
                              return;
                            }
                            showDialog(
                              context: context,
                              builder: (_) => MakeOfferDialog(
                                postId: product.id,
                                productTitle: product.title,
                                originalPrice: product.price,
                              ),
                            );
                          },
                          child: const Text(
                            'Trả Giá',
                            style: TextStyle(
                              color: AppColors.primary,
                              fontWeight: FontWeight.bold,
                              fontSize: 15,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),

                      // Buy Now button
                      Expanded(
                        flex: 3,
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            backgroundColor: AppColors.primary,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          onPressed: () {
                            if (!isAuthenticated) {
                              context.push('/login');
                              return;
                            }
                            context.push('/checkout?postId=${product.id}');
                          },
                          child: const Text(
                            'Mua Ngay',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 15,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
          ),
        ),
      ],
    );
  }

  Widget _buildListingMetadataChips(
    BuildContext context,
    MarketplaceProductModel product,
  ) {
    final categories = ref.watch(categoriesProvider).asData?.value ?? const [];
    String? resolvedCategoryName = product.categoryName;
    if ((resolvedCategoryName == null || resolvedCategoryName.isEmpty) &&
        product.categoryId != null) {
      for (final c in categories) {
        if (c.id == product.categoryId) {
          resolvedCategoryName = c.name;
          break;
        }
      }
    }

    final chips = <(IconData, String)>[];
    if (product.brand != null && product.brand!.isNotEmpty) {
      chips.add((Icons.branding_watermark_outlined, 'Hãng: ${product.brand}'));
    }
    if (product.model != null && product.model!.isNotEmpty) {
      chips.add((Icons.devices_other_outlined, 'Model: ${product.model}'));
    }
    if (resolvedCategoryName != null && resolvedCategoryName.isNotEmpty) {
      chips.add((Icons.category_outlined, resolvedCategoryName));
    }
    if (product.itemName != null && product.itemName!.isNotEmpty) {
      chips.add((Icons.label_outline_rounded, product.itemName!));
    }

    if (chips.isEmpty) return const SizedBox.shrink();

    return Wrap(
      spacing: 8,
      runSpacing: 6,
      children: chips
          .map(
            (chip) => Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(chip.$1, size: 13, color: const Color(0xFF475569)),
                  const SizedBox(width: 4),
                  Flexible(
                    child: Text(
                      chip.$2,
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: Color(0xFF334155),
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          )
          .toList(),
    );
  }

  Widget _buildPreInspectedCard(
    BuildContext context,
    MarketplaceProductModel product, {
    required bool canTransact,
    required bool isAuthenticated,
  }) {
    final withinCooldown = product.isWithinInspectionCooldown;
    final canReinspect =
        !withinCooldown && !product.isSold && canTransact && product.canRequestReinspection;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: withinCooldown
            ? const Color(0xFFF0FDFA)
            : const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: withinCooldown
              ? const Color(0xFF5EEAD4)
              : const Color(0xFFCBD5E1),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.verified_rounded,
                color: withinCooldown
                    ? const Color(0xFF0F766E)
                    : const Color(0xFF475569),
                size: 22,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      withinCooldown
                          ? 'Đã Kiểm Định Kỹ Thuật Trước Khi Đăng Bán'
                          : 'Đã kiểm định trước đó (quá 60 ngày)',
                      style: TextStyle(
                        color: withinCooldown
                            ? const Color(0xFF0F766E)
                            : const Color(0xFF334155),
                        fontWeight: FontWeight.bold,
                        fontSize: 12.5,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      withinCooldown
                          ? (product.formattedInspectedDate != null
                                ? 'Đã kiểm định ${product.formattedInspectedDate} · Bảo chứng 60 ngày'
                                : 'Bảo chứng chất lượng 60 ngày')
                          : 'Đã quá thời hạn bảo chứng 60 ngày — có thể yêu cầu kiểm định lại.',
                      style: TextStyle(
                        color: withinCooldown
                            ? const Color(0xFF115E59)
                            : const Color(0xFF64748B),
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              _infoBadge(product.inspectionMethodLabel, const Color(0xFF0F766E)),
              if (product.conditionGrade != null &&
                  product.conditionGrade!.isNotEmpty)
                _infoBadge(
                  'Xếp hạng: ${product.conditionGrade}',
                  const Color(0xFF1D4ED8),
                ),
              if (product.conditionScore != null)
                _infoBadge(
                  'Điểm: ${product.conditionScore!.toStringAsFixed(0)}/100',
                  const Color(0xFF047857),
                ),
            ],
          ),
          if (product.tamperSealId != null &&
              product.tamperSealId!.isNotEmpty) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Mã tem niêm phong: ${product.tamperSealId}',
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF134E4A),
                    ),
                  ),
                ),
                TextButton.icon(
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    foregroundColor: const Color(0xFF0F766E),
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
                        initialSealId: product.tamperSealId,
                      ),
                    );
                  },
                  icon: const Icon(Icons.qr_code_scanner_rounded, size: 15),
                  label: const Text(
                    'Tra cứu tem',
                    style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
          ],
          if (canReinspect) ...[
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFF0F766E),
                  side: const BorderSide(color: Color(0xFF0D9488)),
                  backgroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                icon: const Icon(Icons.verified_user_outlined, size: 16),
                label: const Text(
                  'Yêu cầu kiểm định lại',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                ),
                onPressed: () => _showReinspectionConfirmDialog(
                  context,
                  product,
                  isAuthenticated: isAuthenticated,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _showReinspectionConfirmDialog(
    BuildContext context,
    MarketplaceProductModel product, {
    required bool isAuthenticated,
  }) async {
    final inspectedStr = product.formattedInspectedDate;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.verified_user_outlined, color: Color(0xFF0F766E)),
            SizedBox(width: 8),
            Expanded(child: Text('Yêu cầu kiểm định lại')),
          ],
        ),
        content: SingleChildScrollView(
          child: Text(
            inspectedStr != null
                ? 'Lần kiểm định trước của sản phẩm (ngày $inspectedStr) đã quá thời hạn bảo chứng 60 ngày. Bạn có muốn chuyển sang trang đặt hàng để đăng ký kiểm định kỹ thuật lại không?'
                : 'Lần kiểm định trước của sản phẩm đã quá thời hạn bảo chứng 60 ngày. Bạn có muốn chuyển sang trang đặt hàng để đăng ký kiểm định kỹ thuật lại không?',
            style: const TextStyle(fontSize: 13.5, height: 1.4),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Để sau'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFF0D9488),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Tiếp tục kiểm định'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    if (!isAuthenticated) {
      context.push('/login');
      return;
    }
    context.push('/checkout?postId=${product.id}');
  }

  Widget _infoBadge(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }

  Widget _buildShippingPackageCard(MarketplaceProductModel product) {
    final parts = <String>[];
    if (product.formattedWeight.isNotEmpty) {
      parts.add('Khối lượng: ${product.formattedWeight}');
    }
    if (product.formattedDimensions.isNotEmpty) {
      parts.add('Kích thước: ${product.formattedDimensions}');
    }
    if (parts.isEmpty) return const SizedBox.shrink();

    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.inventory_2_outlined,
            size: 18,
            color: Color(0xFF475569),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Kiện hàng vận chuyển • ${parts.join(' • ')}',
              style: const TextStyle(
                fontSize: 11.5,
                color: Color(0xFF334155),
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
