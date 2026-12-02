import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:secondlife_app_buyer/features/inspection/domain/inspection_models.dart';
import 'package:secondlife_app_buyer/features/inspection/presentation/inspection_providers.dart';
import 'package:secondlife_app_buyer/features/inspection/presentation/widgets/inspection_return_fee_card.dart';
import 'package:secondlife_app_buyer/features/wallet/domain/wallet_models.dart';
import 'package:secondlife_app_buyer/features/wallet/presentation/wallet_providers.dart';

class _FakeWalletNotifier extends SellerWalletNotifier {
  final double balance;
  _FakeWalletNotifier(this.balance);

  @override
  SellerWalletState build() => SellerWalletState(
    wallet: SellerWalletModel(
      id: 'w-buyer',
      userId: 'u-buyer',
      balance: balance,
      updatedAt: DateTime(2026, 11, 27),
    ),
  );
}

class _FakeSubmissionNotifier extends InspectionSubmissionNotifier {
  double? lastPaidAmount;

  @override
  InspectionSubmissionState build() => const InspectionSubmissionState();

  @override
  Future<InspectionReturnFeeModel?> payReturnFee(
    String orderId, {
    required double maxAmount,
  }) async {
    lastPaidAmount = maxAmount;
    return const InspectionReturnFeeModel(
      reserveFee: 50000,
      quotedFee: 85000,
      actualFee: 90000,
      buyer: InspectionReturnFeeShareModel(
        percent: 50,
        collected: 20000,
        outstanding: 0,
      ),
      seller: InspectionReturnFeeShareModel(
        percent: 50,
        collected: 20000,
        outstanding: 0,
      ),
    );
  }
}

void main() {
  test('Parses InspectionReturnFeeModel from wrapped BE ApiResponse', () {
    final parsed = InspectionReturnFeeModel.tryFromJson({
      'success': true,
      'data': {
        'reserveFee': 50000,
        'quotedFee': 85000,
        'actualFee': 90000,
        'buyer': {'percent': 50, 'collected': 5000, 'outstanding': 15000},
        'seller': {'percent': 50, 'collected': 20000, 'outstanding': 0},
      },
    });

    expect(parsed, isNotNull);
    expect(parsed!.hasAnyAdjustment, isTrue);
    expect(parsed.reserveFee, 50000);
    expect(parsed.quotedFee, 85000);
    expect(parsed.actualFee, 90000);
    expect(parsed.buyer.percent, 50);
    expect(parsed.buyer.outstanding, 15000);
    expect(parsed.seller.collected, 20000);
  });

  testWidgets(
    'Buyer InspectionReturnFeeCard renders debt, top-up button, and pays from wallet',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(360, 800);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final submissionNotifier = _FakeSubmissionNotifier();
      final order = InspectionOrderModel(
        id: 'insp-return-01',
        postId: 'post-1',
        postTitle: 'Máy giặt cửa ngang Toshiba',
        postPrice: 4500000,
        buyerId: 'b-1',
        buyerName: 'Người mua A',
        sellerId: 's-1',
        sellerName: 'Người bán B',
        orderType: InspectionOrderType.atCenter,
        feePayer: InspectionFeePayer.split5050,
        status: 'FAILED',
        createdAt: DateTime(2026, 11, 27),
      );

      const initialFee = InspectionReturnFeeModel(
        reserveFee: 50000,
        quotedFee: 85000,
        actualFee: 90000,
        buyer: InspectionReturnFeeShareModel(
          percent: 50,
          collected: 0,
          outstanding: 20000,
        ),
        seller: InspectionReturnFeeShareModel(
          percent: 50,
          collected: 20000,
          outstanding: 0,
        ),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            inspectionReturnFeeProvider('insp-return-01').overrideWith(
              (ref) async => initialFee,
            ),
            sellerWalletNotifierProvider.overrideWith(
              () => _FakeWalletNotifier(10000),
            ),
            inspectionSubmissionNotifierProvider.overrideWith(
              () => submissionNotifier,
            ),
          ],
          child: MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: InspectionReturnFeeCard(order: order),
              ),
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(
        find.text('Đối Soát & Công Nợ Cước Hoàn Từ Trung Tâm Kiểm Định'),
        findsOneWidget,
      );
      expect(find.text('Nạp thêm vào ví'), findsOneWidget);
      expect(find.textContaining('Nộp thêm từ ví'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.tap(find.textContaining('Nộp thêm từ ví'));
      await tester.pumpAndSettle();

      // Confirm mandatory payment dialog before debiting wallet
      expect(find.text('Xác nhận nộp bổ sung cước hoàn'), findsOneWidget);
      await tester.tap(find.text('Xác nhận nộp'));
      await tester.pumpAndSettle();

      expect(submissionNotifier.lastPaidAmount, 20000);
      expect(find.text('Đã hoàn tất phần cước của bạn'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
