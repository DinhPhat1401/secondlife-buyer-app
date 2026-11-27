import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:secondlife_app_buyer/features/wallet/domain/wallet_models.dart';
import 'package:secondlife_app_buyer/features/wallet/presentation/wallet_providers.dart';
import 'package:secondlife_app_buyer/features/wallet/presentation/widgets/saved_bank_accounts_sheet.dart';
import 'package:secondlife_app_buyer/features/wallet/presentation/widgets/withdrawal_request_sheet.dart';

class _TestWalletNotifier extends SellerWalletNotifier {
  @override
  SellerWalletState build() {
    return SellerWalletState(
      wallet: SellerWalletModel(
        id: 'w-buyer-1',
        userId: 'u-buyer-1',
        balance: 500000,
        pendingBalance: 100000,
        updatedAt: DateTime(2026, 11, 27),
      ),
      savedBankAccounts: const [
        SavedBankAccountModel(
          id: 'bank-1',
          bankCode: 'VCB',
          bankName: 'Vietcombank',
          accountNumber: '0123456789',
          accountHolderName: 'NGUYEN VAN BUYER',
          isPrimary: true,
        ),
      ],
      bankAccountHistory: [
        BankAccountHistoryModel(
          id: 'hist-1',
          action: 'REPLACED',
          previousBankCode: 'ACB',
          previousBankName: 'ACB',
          previousAccountNumber: '99887766',
          previousAccountHolderName: 'NGUYEN VAN BUYER',
          bankCode: 'VCB',
          bankName: 'Vietcombank',
          accountNumber: '0123456789',
          accountHolderName: 'NGUYEN VAN BUYER',
          createdAt: DateTime(2026, 11, 27, 10, 0),
        ),
      ],
      defaultBankAccountId: 'bank-1',
    );
  }
}

void main() {
  group('Buyer Wallet & Manual Withdrawal Spec Parity', () {
    test('Maps all 10 withdrawal statuses and 7 dispute types per spec', () {
      expect(
        WithdrawalStatus.fromCode('PENDING'),
        WithdrawalStatus.pendingReview,
      );
      expect(
        WithdrawalStatus.fromCode('PROCESSING'),
        WithdrawalStatus.processing,
      );
      expect(
        WithdrawalStatus.fromCode('TRANSFERRED_AWAITING_REVIEW'),
        WithdrawalStatus.awaitingReview,
      );
      expect(WithdrawalStatus.fromCode('DISPUTED'), WithdrawalStatus.disputed);
      expect(
        WithdrawalStatus.fromCode('DISPUTE_PROCESSING'),
        WithdrawalStatus.disputeProcessing,
      );
      expect(
        WithdrawalStatus.fromCode('DISPUTE_RESOLVED'),
        WithdrawalStatus.disputeResolved,
      );
      expect(
        WithdrawalStatus.fromCode('COMPLETED'),
        WithdrawalStatus.completed,
      );
      expect(WithdrawalStatus.fromCode('REJECTED'), WithdrawalStatus.rejected);
      expect(
        WithdrawalStatus.fromCode('CANCELLED'),
        WithdrawalStatus.cancelled,
      );
      expect(
        WithdrawalStatus.fromCode('TRANSFER_FAILED'),
        WithdrawalStatus.transferFailed,
      );
      expect(kWithdrawalDisputeTypes.length, 7);
      expect(
        kWithdrawalDisputeTypes.containsKey('INCORRECT_TRANSACTION_INFO'),
        isTrue,
      );
      expect(kWithdrawalDisputeTypes.containsKey('INVALID_EVIDENCE'), isTrue);
    });

    testWidgets(
      'WithdrawalRequestSheet locks saved bank card by default and opens searchable bank picker on edit',
      (tester) async {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              sellerWalletNotifierProvider.overrideWith(
                _TestWalletNotifier.new,
              ),
            ],
            child: const MaterialApp(
              home: Scaffold(
                body: WithdrawalRequestSheet(availableBalance: 500000),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Đã khóa bảo vệ'), findsOneWidget);
        expect(find.textContaining('0123456789'), findsOneWidget);

        await tester.enterText(find.byType(TextFormField).first, '200000');
        await tester.pump();
        expect(find.text('Số dư khả dụng dự kiến còn lại:'), findsOneWidget);
        expect(find.textContaining('300.000'), findsOneWidget);

        await tester.tap(find.text('500k'));
        await tester.pump();
        expect(find.text('500000'), findsOneWidget);

        // Tap top-right edit icon to unlock and open searchable bank picker
        await tester.ensureVisible(find.byIcon(Icons.edit_outlined));
        await tester.tap(find.byIcon(Icons.edit_outlined));
        await tester.pumpAndSettle();
        expect(find.text('Chỉnh Sửa / Lưu Tài Khoản Mới'), findsOneWidget);

        await tester.ensureVisible(find.byIcon(Icons.search));
        await tester.tap(find.byIcon(Icons.search));
        await tester.pumpAndSettle();
        expect(find.text('Tìm & Chọn Ngân Hàng Nhận Tiền'), findsOneWidget);

        await tester.enterText(find.byType(TextField).last, 'TPBank');
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(ListTile, 'TPBank'));
        await tester.pumpAndSettle();

        // Parent sheet remains open with TPBank selected
        expect(find.textContaining('TPBank · 970423'), findsOneWidget);
      },
    );

    testWidgets(
      'SavedBankAccountsSheet shows locked card, edit icon, and old bank history trace',
      (tester) async {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              sellerWalletNotifierProvider.overrideWith(
                _TestWalletNotifier.new,
              ),
            ],
            child: const MaterialApp(
              home: Scaffold(body: SavedBankAccountsSheet()),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Tài Khoản Ngân Hàng Nhận Tiền'), findsOneWidget);
        expect(find.text('Đang khóa bảo vệ'), findsOneWidget);
        expect(find.text('STK: 0123456789'), findsOneWidget);

        await tester.tap(find.textContaining('Xem lịch sử tài khoản ngân hàng cũ'));
        await tester.pumpAndSettle();
        expect(find.textContaining('99887766'), findsOneWidget);
      },
    );
  });
}
