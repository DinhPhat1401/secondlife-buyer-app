import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../../core/theme/app_colors.dart';
import '../../domain/order_review_models.dart';
import '../order_review_providers.dart';

void showSellerReviewsSheet(
  BuildContext context, {
  required String sellerId,
  required String sellerName,
}) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (_) => DraggableScrollableSheet(
      initialChildSize: 0.78,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      expand: false,
      builder: (_, scrollController) => _SellerReviewsSheetContent(
        sellerId: sellerId,
        sellerName: sellerName,
        scrollController: scrollController,
      ),
    ),
  );
}

class _SellerReviewsSheetContent extends ConsumerStatefulWidget {
  final String sellerId;
  final String sellerName;
  final ScrollController scrollController;

  const _SellerReviewsSheetContent({
    required this.sellerId,
    required this.sellerName,
    required this.scrollController,
  });

  @override
  ConsumerState<_SellerReviewsSheetContent> createState() =>
      _SellerReviewsSheetContentState();
}

class _SellerReviewsSheetContentState
    extends ConsumerState<_SellerReviewsSheetContent> {
  static const int _pageSize = 20;

  final List<OrderReviewModel> _extraReviews = [];
  int _loadedPage = 0;
  bool? _hasMoreOverride;
  bool _isLoadingMore = false;

  Future<void> _loadMoreReviews(List<OrderReviewModel> currentItems) async {
    if (_isLoadingMore) return;
    setState(() => _isLoadingMore = true);
    try {
      final nextPage = _loadedPage + 1;
      final pageResult = await ref
          .read(orderReviewRepositoryProvider)
          .getSellerReviewsPage(
            widget.sellerId,
            page: nextPage,
            size: _pageSize,
          );
      if (!mounted) return;
      final existingIds = currentItems.map((r) => r.id).toSet();
      final freshItems = pageResult.items
          .where((r) => r.id.isEmpty || !existingIds.contains(r.id))
          .toList(growable: false);
      setState(() {
        _extraReviews.addAll(freshItems);
        _loadedPage = pageResult.page;
        _hasMoreOverride = pageResult.hasMore && pageResult.items.isNotEmpty;
      });
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Không thể tải thêm đánh giá. Vui lòng thử lại.'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoadingMore = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final summaryAsync = ref.watch(sellerReviewSummaryProvider(widget.sellerId));
    final firstPageAsync = ref.watch(
      sellerReviewsPageProvider(widget.sellerId),
    );

    return Column(
      children: [
        const SizedBox(height: 10),
        Container(
          width: 40,
          height: 4,
          decoration: BoxDecoration(
            color: Colors.grey.shade300,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 10),
          child: Row(
            children: [
              const Icon(Icons.reviews_outlined, color: AppColors.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Đánh giá về ${widget.sellerName}',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              IconButton(
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close),
              ),
            ],
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: ListView(
            controller: widget.scrollController,
            padding: const EdgeInsets.all(16),
            children: [
              summaryAsync.when(
                data: (summary) => summary == null
                    ? const SizedBox.shrink()
                    : _buildSummaryCard(summary),
                loading: () => const Padding(
                  padding: EdgeInsets.all(16),
                  child: Center(child: CircularProgressIndicator()),
                ),
                error: (_, _) => const SizedBox.shrink(),
              ),
              const SizedBox(height: 14),
              firstPageAsync.when(
                loading: () => const Center(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: CircularProgressIndicator(),
                  ),
                ),
                error: (_, _) => const Center(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: Text('Không thể tải danh sách đánh giá.'),
                  ),
                ),
                data: (firstPage) {
                  final allReviews = [
                    ...firstPage.items,
                    ..._extraReviews,
                  ];
                  final hasMore = _hasMoreOverride ?? firstPage.hasMore;
                  if (allReviews.isEmpty) {
                    return const Padding(
                      padding: EdgeInsets.symmetric(vertical: 32),
                      child: Center(
                        child: Text(
                          'Người bán chưa có đánh giá nào từ người mua.',
                          style: TextStyle(color: AppColors.textMuted),
                        ),
                      ),
                    );
                  }
                  return Column(
                    children: [
                      ...allReviews.map(_buildReviewCard),
                      if (hasMore)
                        Padding(
                          padding: const EdgeInsets.only(top: 6, bottom: 12),
                          child: OutlinedButton.icon(
                            onPressed: _isLoadingMore
                                ? null
                                : () => _loadMoreReviews(allReviews),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppColors.primary,
                              side: BorderSide(
                                color: AppColors.primary.withValues(alpha: 0.4),
                              ),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 18,
                                vertical: 10,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                            icon: _isLoadingMore
                                ? const SizedBox(
                                    width: 14,
                                    height: 14,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: AppColors.primary,
                                    ),
                                  )
                                : const Icon(Icons.expand_more_rounded, size: 18),
                            label: Text(
                              _isLoadingMore
                                  ? 'Đang tải thêm...'
                                  : 'Xem thêm đánh giá',
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSummaryCard(SellerReviewSummaryModel summary) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFBEB),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFFDE68A)),
      ),
      child: Row(
        children: [
          Column(
            children: [
              Text(
                summary.averageRating.toStringAsFixed(1),
                style: const TextStyle(
                  fontSize: 32,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFFB45309),
                ),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: List.generate(
                  5,
                  (i) => Icon(
                    i < summary.averageRating.round()
                        ? Icons.star_rounded
                        : Icons.star_outline_rounded,
                    size: 16,
                    color: Colors.amber,
                  ),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '${summary.totalReviews} đánh giá',
                style: const TextStyle(
                  fontSize: 11.5,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
          const SizedBox(width: 20),
          Expanded(
            child: Column(
              children: [5, 4, 3, 2, 1].map((star) {
                final count = summary.ratingCounts[star] ?? 0;
                final ratio = summary.totalReviews > 0
                    ? count / summary.totalReviews
                    : 0.0;
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Row(
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            '$star',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(width: 2),
                          const Icon(
                            Icons.star_rounded,
                            size: 13,
                            color: Colors.amber,
                          ),
                        ],
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: ratio,
                            minHeight: 6,
                            backgroundColor: Colors.amber.withValues(alpha: 0.15),
                            color: Colors.amber,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      SizedBox(
                        width: 24,
                        child: Text(
                          '$count',
                          textAlign: TextAlign.end,
                          style: const TextStyle(
                            fontSize: 11,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildReviewCard(OrderReviewModel review) {
    final dateStr = review.createdAt != null
        ? DateFormat('dd/MM/yyyy HH:mm').format(review.createdAt!)
        : '';
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 16,
                backgroundColor: AppColors.primary.withValues(alpha: 0.1),
                backgroundImage:
                    review.buyerAvatar != null && review.buyerAvatar!.isNotEmpty
                    ? NetworkImage(review.buyerAvatar!)
                    : null,
                child: review.buyerAvatar == null || review.buyerAvatar!.isEmpty
                    ? Text(
                        review.buyerName.isNotEmpty
                            ? review.buyerName[0].toUpperCase()
                            : 'B',
                        style: const TextStyle(
                          color: AppColors.primary,
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                        ),
                      )
                    : null,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      review.buyerName,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                      ),
                    ),
                    if (dateStr.isNotEmpty)
                      Text(
                        dateStr,
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppColors.textMuted,
                        ),
                      ),
                  ],
                ),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: List.generate(
                  5,
                  (i) => Icon(
                    i < review.rating
                        ? Icons.star_rounded
                        : Icons.star_outline_rounded,
                    size: 15,
                    color: Colors.amber,
                  ),
                ),
              ),
            ],
          ),
          if (review.productTitle != null && review.productTitle!.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              'Sản phẩm: ${review.productTitle}',
              style: const TextStyle(
                fontSize: 11.5,
                color: AppColors.textSecondary,
                fontWeight: FontWeight.w500,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
          if (review.comment.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              review.comment,
              style: const TextStyle(fontSize: 13, height: 1.4),
            ),
          ],
          if (review.tags.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: review.tags
                  .map(
                    (tag) => Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF3F4F6),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        tag,
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ),
                  )
                  .toList(),
            ),
          ],
          if (review.photos.isNotEmpty) ...[
            const SizedBox(height: 8),
            SizedBox(
              height: 64,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: review.photos.length,
                separatorBuilder: (_, _) => const SizedBox(width: 6),
                itemBuilder: (_, idx) => ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Image.network(
                    review.photos[idx],
                    width: 64,
                    height: 64,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => Container(
                      width: 64,
                      height: 64,
                      color: Colors.grey.shade200,
                      child: const Icon(Icons.broken_image, size: 18),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
