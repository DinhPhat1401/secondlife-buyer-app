import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:secondlife_app_buyer/features/wallet/domain/wallet_models.dart';
import 'package:secondlife_app_buyer/features/wallet/presentation/screens/buyer_wallet_screen.dart';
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
      withdrawals: [
        WalletWithdrawalModel(
          id: 'wd-awaiting-1',
          requestCode: 'SLWD-AAA111',
          amount: 200000,
          bankCode: 'VCB',
          bankName: 'Vietcombank',
          accountNumber: '0123456789',
          accountHolderName: 'NGUYEN VAN BUYER',
          status: WithdrawalStatus.awaitingReview,
          createdAt: DateTime(2026, 11, 27, 9, 0),
          disputeDeadline: DateTime.now().add(const Duration(hours: 40)),
          remainingDisputeSeconds: 40 * 3600,
          fetchedAt: DateTime.now(),
        ),
        WalletWithdrawalModel(
          id: 'wd-completed-1',
          requestCode: 'SLWD-CCC333',
          amount: 150000,
          bankCode: 'VCB',
          bankName: 'Vietcombank',
          accountNumber: '0123456789',
          accountHolderName: 'NGUYEN VAN BUYER',
          status: WithdrawalStatus.completed,
          createdAt: DateTime(2026, 11, 25, 9, 0),
          completedAt: DateTime(2026, 11, 27, 9, 0),
        ),
      ],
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

    test('Parses server-synced remainingDisputeSeconds, dispute evidence, outcomes, and exception fields', () {
      final model = WalletWithdrawalModel.fromJson({
        'id': 'wd-json-1',
        'amount': 350000,
        'bankCode': 'VCB',
        'bankName': 'Vietcombank',
        'accountNumber': '0123456789',
        'accountHolderName': 'NGUYEN VAN BUYER',
        'status': 'TRANSFERRED_AWAITING_REVIEW',
        'createdAt': '2026-11-27T08:00:00Z',
        'remainingDisputeSeconds': 7200,
        'disputeEvidenceUrls': ['https://cdn.example.com/u1.png'],
        'disputeResolutionOutcome': 'RESOLVED_REFUND_TO_WALLET',
        'exceptionReason': 'Tra soát sau 48h',
        'exceptionEvidenceUrls': ['https://cdn.example.com/e1.png'],
      });
      expect(model.isWithin48hReview, isTrue);
      expect(model.disputeEvidenceUrls, ['https://cdn.example.com/u1.png']);
      expect(
        kWithdrawalResolutionOutcomes[model.disputeResolutionOutcome],
        contains('Hoàn tiền'),
      );
      expect(model.exceptionEvidenceUrls, ['https://cdn.example.com/e1.png']);
    });

    testWidgets(
      'BuyerWalletScreen 360x800 renders dispute validation + photo picker and post-48h exception dialog without overflow',
      (tester) async {
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              sellerWalletNotifierProvider.overrideWith(
                _TestWalletNotifier.new,
              ),
            ],
            child: const MaterialApp(
              home: BuyerWalletScreen(initialWithdrawalId: 'wd-awaiting-1'),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Báo cáo vấn đề'), findsOneWidget);

        // Open dispute dialog and verify empty validation + photo picker button
        await tester.ensureVisible(find.text('Báo cáo vấn đề'));
        await tester.tap(find.text('Báo cáo vấn đề'));
        await tester.pumpAndSettle();
        expect(find.text('Thêm ảnh'), findsOneWidget);
        await tester.tap(find.text('Gửi báo cáo'));
        await tester.pumpAndSettle();
        expect(find.text('Vui lòng nhập mô tả chi tiết vấn đề.'), findsOneWidget);
        await tester.tap(find.text('Đóng'));
        await tester.pumpAndSettle();

        // Scroll withdrawal list to COMPLETED item and open post-48h exception dialog
        await tester.drag(find.byType(ListView).first, const Offset(0, -320));
        await tester.pumpAndSettle();
        expect(find.text('Hỗ trợ ngoại lệ'), findsOneWidget);
        await tester.ensureVisible(find.text('Hỗ trợ ngoại lệ'));
        await tester.tap(find.text('Hỗ trợ ngoại lệ'));
        await tester.pumpAndSettle();
        expect(find.text('Yêu Cầu Hỗ Trợ Ngoại Lệ'), findsOneWidget);
        expect(find.text('Thêm ảnh'), findsOneWidget);
        await tester.tap(find.text('Gửi yêu cầu'));
        await tester.pumpAndSettle();
        expect(
          find.text('Vui lòng nhập lý do cần hỗ trợ ngoại lệ.'),
          findsOneWidget,
        );
        await tester.tap(find.text('Đóng'));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
      },
    );
  });
}
