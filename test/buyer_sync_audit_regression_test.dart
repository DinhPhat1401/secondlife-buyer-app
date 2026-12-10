import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:secondlife_app_buyer/features/notifications/domain/notification_models.dart';
import 'package:secondlife_app_buyer/features/policy/domain/policy_models.dart';
import 'package:secondlife_app_buyer/features/wallet/domain/wallet_models.dart';
import 'package:secondlife_app_buyer/features/wallet/presentation/wallet_providers.dart';
import 'package:secondlife_app_buyer/shared/widgets/sl_button.dart';

void main() {
  group('Buyer FE-Mobile Sync Regression Tests', () {
    test('Wallet WITHDRAW filter matches WalletTransactionType.withdrawal', () {
      final withdrawalTx = WalletTransactionModel.fromJson({
        'id': 'tx-wd-1',
        'type': 'WITHDRAW',
        'amount': -500000,
        'description': 'Rút tiền về ngân hàng',
        'createdAt': DateTime.now().toIso8601String(),
      });
      final depositTx = WalletTransactionModel.fromJson({
        'id': 'tx-dp-1',
        'type': 'DEPOSIT',
        'amount': 1000000,
        'description': 'Nạp tiền VietQR',
        'createdAt': DateTime.now().toIso8601String(),
      });

      final state = SellerWalletState(
        transactions: [withdrawalTx, depositTx],
        transactionTypeFilter: 'WITHDRAW',
      );

      expect(state.filteredTransactions.length, 1);
      expect(state.filteredTransactions.first.id, 'tx-wd-1');
    });

    test('PolicyLabels hides unknown raw enum codes behind Vietnamese fallbacks', () {
      expect(PolicyLabels.policyTypeLabel('UNKNOWN_NEW_POLICY'), 'Chính sách hệ thống');
      expect(PolicyLabels.audienceLabel('NEW_INTERNAL_ROLE'), 'Người dùng hệ thống');
      expect(PolicyLabels.statusLabel('PENDING_FUTURE_STATUS'), 'Đang cập nhật');
    });

    testWidgets('SlButton with icon and long text renders without overflow on narrow width', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 140,
                child: SlButton(
                  text: 'Nạp tiền VietQR siêu nhanh qua ngân hàng',
                  icon: const Icon(Icons.qr_code_2),
                  onPressed: () {},
                ),
              ),
            ),
          ),
        ),
      );

      expect(tester.takeException(), isNull);
    });

    test('formatVndAmountsInText formats raw VND numbers and converts createdAt to local', () {
      final n = NotificationModel.fromJson({
        'id': 'notif-b-1',
        'title': 'Hoàn tiền +940000.00 VND',
        'message': 'Đã hoàn 11550000 VND vào ví từ đơn 940,000.00 VNĐ (giữ 5000 đơn)',
        'createdAt': '2026-12-10T10:00:00Z',
      });
      expect(n.title, 'Hoàn tiền +940.000 VND');
      expect(
        n.body,
        'Đã hoàn 11.550.000 VND vào ví từ đơn 940.000 VNĐ (giữ 5000 đơn)',
      );
      expect(n.createdAt.isUtc, isFalse);
    });
  });
}
