import 'package:flutter_test/flutter_test.dart';
import 'package:secondlife_app_buyer/features/checkout/domain/checkout_request_ids.dart';

void main() {
  group('CheckoutRequestIds', () {
    test('reuses the same key for an identical retry payload', () {
      final ids = CheckoutRequestIds();

      final first = ids.forOrder(
        postId: 'post-1',
        shippingQuoteId: 'quote-1',
        negotiationId: null,
        paymentMethod: 'WALLET',
      );
      final retry = ids.forOrder(
        postId: 'post-1',
        shippingQuoteId: 'quote-1',
        negotiationId: null,
        paymentMethod: 'WALLET',
      );

      expect(retry, first);
    });

    test('uses a different key when checkout payload changes', () {
      final ids = CheckoutRequestIds();
      final first = ids.forOrder(
        postId: 'post-1',
        shippingQuoteId: 'quote-1',
        negotiationId: null,
        paymentMethod: 'WALLET',
      );
      final changed = ids.forOrder(
        postId: 'post-1',
        shippingQuoteId: 'quote-2',
        negotiationId: null,
        paymentMethod: 'WALLET',
      );

      expect(changed, isNot(first));
    });

    test('clears keys after a successful order', () {
      final ids = CheckoutRequestIds();
      final first = ids.forOrder(
        postId: 'post-1',
        shippingQuoteId: 'quote-1',
        negotiationId: null,
        paymentMethod: 'WALLET',
      );
      ids.clear();
      final nextOrder = ids.forOrder(
        postId: 'post-1',
        shippingQuoteId: 'quote-1',
        negotiationId: null,
        paymentMethod: 'WALLET',
      );

      expect(nextOrder, isNot(first));
    });
  });
}
