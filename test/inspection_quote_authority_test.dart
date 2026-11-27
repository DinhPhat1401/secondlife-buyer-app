import 'package:flutter_test/flutter_test.dart';
import 'package:secondlife_app_buyer/features/inspection/domain/inspection_models.dart';

void main() {
  group('Inspection quote authority', () {
    test('keeps center fees unavailable until the backend returns a quote', () {
      final quote = InspectionQuoteModel.fromJson({
        'postId': 'post-1',
        'baseInspectionFee': 120000,
        'travelFeeOneWay': 25000,
        'travelFeeRoundTrip': 50000,
        'atHomeTotalFee': 170000,
        'atHomeSplitOptions': {
          'SPLIT_50_50': 85000,
          'BUYER_PAYS': 170000,
          'SELLER_PAYS': 0,
        },
        'shippingToCenterFee': null,
        'returnShippingReserveFee': null,
        'atCenterTotalFee': null,
      });

      expect(quote.baseInspectionFee, 120000);
      expect(quote.atHomeTotalFee, 170000);
      expect(quote.shippingToCenterFee, 0);
      expect(quote.returnShippingReserveFee, 0);
      expect(quote.atCenterTotalFee, 0);
      expect(quote.isQuoteValidForAtCenter, isFalse);
    });

    test('rejects a response that omits required server quote totals', () {
      expect(
        () => InspectionQuoteModel.fromJson({'postId': 'post-1'}),
        throwsFormatException,
      );
    });
  });
}
