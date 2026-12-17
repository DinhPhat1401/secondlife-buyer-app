import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:secondlife_app_buyer/features/inspection/domain/inspection_models.dart';
import 'package:secondlife_app_buyer/features/trust/domain/buyer_trust_models.dart';
import 'package:secondlife_app_buyer/features/trust/presentation/widgets/buyer_trust_status_banner.dart';

void main() {
  group('BuyerTrustStatusModel', () {
    test('parses JSON and maps riskLevel to Vietnamese labels without raw enums', () {
      final normal = BuyerTrustStatusModel.fromJson({
        'userId': 'u-1',
        'trustScore': 95,
        'riskLevel': 'NORMAL',
        'fraudFlagged': false,
        'cooldownActive': false,
        'violationsLast24h': 0,
        'activePendingBankTransferOrders': 1,
        'maxPendingBankTransferOrders': 2,
        'activeUnpaidInspectionRequests': 0,
        'maxUnpaidInspectionRequests': 3,
        'activeUnpaidAcceptedNegotiations': 1,
        'maxUnpaidAcceptedNegotiations': 3,
      });
      expect(normal.riskLevelLabel, 'Bình thường');
      expect(normal.isVietQrBlocked, isFalse);

      final watch = BuyerTrustStatusModel.fromJson({
        'userId': 'u-2',
        'trustScore': 68,
        'riskLevel': 'WATCH',
        'fraudFlagged': false,
        'cooldownActive': false,
        'violationsLast24h': 2,
        'activePendingBankTransferOrders': 2,
        'maxPendingBankTransferOrders': 2,
        'activeUnpaidInspectionRequests': 1,
        'maxUnpaidInspectionRequests': 3,
        'activeUnpaidAcceptedNegotiations': 0,
        'maxUnpaidAcceptedNegotiations': 3,
      });
      expect(watch.riskLevelLabel, 'Cần theo dõi');
      expect(watch.isVietQrBlocked, isTrue);

      final highRisk = BuyerTrustStatusModel.fromJson({
        'userId': 'u-3',
        'trustScore': 35,
        'riskLevel': 'HIGH_RISK',
        'fraudFlagged': true,
        'cooldownActive': true,
        'cooldownUntil': '2026-12-17T12:00:00Z',
        'cooldownReason': 'Quá hạn thanh toán 3 lần trong 24 giờ.',
        'violationsLast24h': 3,
        'activePendingBankTransferOrders': 0,
        'maxPendingBankTransferOrders': 2,
        'activeUnpaidInspectionRequests': 0,
        'maxUnpaidInspectionRequests': 3,
        'activeUnpaidAcceptedNegotiations': 0,
        'maxUnpaidAcceptedNegotiations': 3,
      });
      expect(highRisk.riskLevelLabel, 'Rủi ro cao');
      expect(highRisk.isVietQrBlocked, isTrue);
    });
  });

  group('InspectionProposalContextModel', () {
    test('parses proposal context flags and competing counts accurately', () {
      final ctx = InspectionProposalContextModel.fromJson({
        'postId': 'post-1',
        'otherPendingProposalsCount': 2,
        'buyerActiveInspectionCount': 1,
        'maxActiveBuyerInspectionRequests': 3,
        'buyerAlreadyProposedOnPost': false,
        'inspectionSupported': false,
        'itemName': 'Giỏ đựng đồ giặt',
      });
      expect(ctx.postId, 'post-1');
      expect(ctx.otherPendingProposalsCount, 2);
      expect(ctx.buyerAlreadyProposedOnPost, isFalse);
      expect(ctx.inspectionSupported, isFalse);
      expect(ctx.itemName, 'Giỏ đựng đồ giặt');

      final defaults = InspectionProposalContextModel.fromJson({});
      expect(defaults.inspectionSupported, isTrue);
      expect(defaults.otherPendingProposalsCount, 0);
    });
  });

  group('BuyerTrustStatusBanner overflow & parity checks', () {
    final cooldownStatus = BuyerTrustStatusModel.fromJson({
      'userId': 'u-3',
      'trustScore': 40,
      'riskLevel': 'HIGH_RISK',
      'fraudFlagged': true,
      'cooldownActive': true,
      'cooldownUntil': '2026-12-17T12:00:00Z',
      'cooldownReason': 'Tự động hạn chế do quá hạn thanh toán nhiều lần.',
      'violationsLast24h': 3,
      'activePendingBankTransferOrders': 2,
      'maxPendingBankTransferOrders': 2,
      'activeUnpaidInspectionRequests': 3,
      'maxUnpaidInspectionRequests': 3,
      'activeUnpaidAcceptedNegotiations': 3,
      'maxUnpaidAcceptedNegotiations': 3,
    });

    for (final size in const [Size(360, 800), Size(390, 844)]) {
      testWidgets(
        'renders cooldown banner without overflow at ${size.width.toInt()}x${size.height.toInt()}',
        (tester) async {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(() {
            tester.view.resetPhysicalSize();
            tester.view.resetDevicePixelRatio();
          });

          await tester.pumpWidget(
            MaterialApp(
              home: Scaffold(
                body: SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: BuyerTrustStatusBanner(status: cooldownStatus),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);
          expect(find.textContaining('Tài khoản đang tạm hạn chế đến'), findsOneWidget);
          expect(find.textContaining('Vẫn có thể mua ngay bằng Ví SecondLife.'), findsOneWidget);
          expect(find.text('Đơn VietQR chờ: 2/2'), findsOneWidget);
          expect(find.text('Kiểm định chờ phí: 3/3'), findsOneWidget);
          expect(find.text('Chốt giá chờ mua: 3/3'), findsOneWidget);
          expect(find.text('Rủi ro cao'), findsOneWidget);
          expect(
            find.text('Bài đăng chỉ được giữ chỗ khi thanh toán thành công hoặc đóng phí kiểm định vào Escrow.'),
            findsOneWidget,
          );
          // Ensure no raw English enum leaked to UI
          expect(find.text('HIGH_RISK'), findsNothing);
        },
      );
    }
  });
}
