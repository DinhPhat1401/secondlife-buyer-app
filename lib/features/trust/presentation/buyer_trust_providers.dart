import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../auth/presentation/auth_providers.dart';
import '../data/buyer_trust_repository.dart';
import '../domain/buyer_trust_models.dart';

final buyerTrustRepositoryProvider = Provider<BuyerTrustRepository>((ref) {
  final client = ref.watch(apiClientProvider);
  return BuyerTrustRepository(client: client);
});

final buyerTrustStatusProvider =
    FutureProvider.autoDispose<BuyerTrustStatusModel?>((ref) async {
      try {
        final repo = ref.watch(buyerTrustRepositoryProvider);
        return await repo.getMyTrustStatus();
      } catch (_) {
        // Non-blocking: backend enforces anti-spam rules on submit
        return null;
      }
    });
