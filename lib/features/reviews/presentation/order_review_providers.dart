import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../auth/presentation/auth_providers.dart';
import '../data/order_review_repository.dart';
import '../domain/order_review_models.dart';

final orderReviewRepositoryProvider = Provider<OrderReviewRepository>((ref) {
  return OrderReviewRepository(ref.watch(apiClientProvider));
});

final orderReviewProvider = FutureProvider.autoDispose
    .family<OrderReviewModel?, String>((ref, orderId) {
      return ref.watch(orderReviewRepositoryProvider).getOrderReview(orderId);
    });

final sellerReviewSummaryProvider = FutureProvider.autoDispose
    .family<SellerReviewSummaryModel?, String>((ref, sellerId) {
      return ref
          .watch(orderReviewRepositoryProvider)
          .getSellerSummary(sellerId);
    });

final sellerReviewsProvider = FutureProvider.autoDispose
    .family<List<OrderReviewModel>, String>((ref, sellerId) {
      return ref
          .watch(orderReviewRepositoryProvider)
          .getSellerReviews(sellerId);
    });

final sellerReviewsPageProvider = FutureProvider.autoDispose
    .family<OrderReviewPageModel, String>((ref, sellerId) {
      return ref
          .watch(orderReviewRepositoryProvider)
          .getSellerReviewsPage(sellerId, page: 0, size: 20);
    });

final postReviewsProvider = FutureProvider.autoDispose
    .family<List<OrderReviewModel>, String>((ref, postId) {
      return ref.watch(orderReviewRepositoryProvider).getPostReviews(postId);
    });
