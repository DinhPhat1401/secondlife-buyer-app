import 'dart:convert';

import 'package:uuid/uuid.dart';

/// Reuses one idempotency key for retries of the same checkout payload.
class CheckoutRequestIds {
  final Map<String, String> _idsByPayload = {};

  String forOrder({
    required String postId,
    required String shippingQuoteId,
    required String? negotiationId,
    required String paymentMethod,
  }) {
    final fingerprint = jsonEncode([
      postId,
      shippingQuoteId,
      negotiationId ?? '',
      paymentMethod,
    ]);
    return _idsByPayload.putIfAbsent(fingerprint, const Uuid().v4);
  }

  void clear() => _idsByPayload.clear();
}
