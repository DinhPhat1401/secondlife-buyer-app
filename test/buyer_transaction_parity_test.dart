import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:secondlife_app_buyer/core/network/api_client.dart';
import 'package:secondlife_app_buyer/core/network/error_handler.dart';
import 'package:secondlife_app_buyer/features/auth/presentation/auth_providers.dart';
import 'package:secondlife_app_buyer/features/checkout/domain/checkout_models.dart';
import 'package:secondlife_app_buyer/features/marketplace/domain/marketplace_models.dart';
import 'package:secondlife_app_buyer/features/notifications/data/notification_repository.dart';
import 'package:secondlife_app_buyer/features/notifications/domain/notification_models.dart';
import 'package:secondlife_app_buyer/features/notifications/presentation/notification_providers.dart';
import 'package:secondlife_app_buyer/features/orders/domain/order_models.dart';
import 'package:secondlife_app_buyer/features/reports/presentation/buyer_disputes_screen.dart';
import 'package:secondlife_app_buyer/features/shipments/data/shipment_repository.dart';
import 'package:secondlife_app_buyer/features/shipments/domain/tamper_seal_model.dart';
import 'package:secondlife_app_buyer/features/shipments/presentation/widgets/tamper_seal_lookup_sheet.dart';
import 'package:secondlife_app_buyer/features/wallet/domain/wallet_models.dart';
import 'package:secondlife_app_buyer/features/wallet/presentation/widgets/vietqr_deposit_sheet.dart';
import 'package:secondlife_app_buyer/shared/widgets/inspection_deadline_countdown.dart';

class _IdleAuthNotifier extends AuthNotifier {
  @override
  AuthState build() => const AuthState(status: AuthStatus.unauthenticated);
}

class _FailingShipmentRepo extends ShipmentRepository {
  _FailingShipmentRepo() : super(client: ApiClient());

  @override
  Future<TamperSealModel?> verifyTamperSeal(String sealId) async {
    throw AppException(message: 'Không tìm thấy tem niêm phong $sealId');
  }
}

class _FakeNotificationRepo extends NotificationRepository {
  _FakeNotificationRepo() : super(client: ApiClient());
  int markReadCalls = 0;

  @override
  Future<int> getUnreadCount() async => 1;

  @override
  Future<List<NotificationModel>> getNotifications({
    int page = 0,
    int size = 20,
    bool? unreadOnly,
    String? type,
  }) async => [
    NotificationModel(
      id: 'n-read',
      title: 'Đã đọc',
      body: 'Tin đã đọc',
      type: NotificationType.order,
      isRead: true,
      createdAt: DateTime(2026, 11, 20),
    ),
    NotificationModel(
      id: 'n-unread',
      title: 'Chưa đọc',
      body: 'Tin chưa đọc',
      type: NotificationType.order,
      isRead: false,
      createdAt: DateTime(2026, 11, 21),
    ),
  ];

  @override
  Future<bool> markAsRead(String id) async {
    markReadCalls++;
    return true;
  }

  @override
  Future<bool> deleteNotification(String id) async => true;
}

void main() {
  group('Buyer Transaction Parity Unit Tests (TXN-01..TXN-12)', () {
    test('WalletTransactionType correctly classifies debit vs credit types', () {
      expect(WalletTransactionType.fromCode('PAYMENT').isCredit, isFalse);
      expect(WalletTransactionType.fromCode('WITHDRAW').isCredit, isFalse);
      expect(
        WalletTransactionType.fromCode('RETURN_SHIPPING_FEE').isCredit,
        isFalse,
      );
      expect(WalletTransactionType.fromCode('DEPOSIT').isCredit, isTrue);
      expect(WalletTransactionType.fromCode('REFUND').isCredit, isTrue);
      expect(
        WalletTransactionType.fromCode('SHIPPING_REIMBURSE').isCredit,
        isTrue,
      );
    });

    test('OrderBankPaymentResponse preserves remainingAmount == 0 when fully paid', () {
      final paid = OrderBankPaymentResponse.fromJson({
        'orderId': 'ord-1',
        'status': 'PAID',
        'totalAmount': 500000,
        'receivedAmount': 500000,
        'remainingAmount': 0,
        'transferContent': 'SCL123456',
        'bankName': 'MB',
        'bankAccountNumber': '0123456789',
        'bankAccountName': 'SECONDLIFE',
        'expiresAt': '2026-11-28T10:00:00Z',
      });
      expect(paid.remainingAmount, 0);
      expect(paid.isPaid, isTrue);
    });

    test('DeliveryAddressModel.isValid requires name, phone, address and coords', () {
      final missingName = DeliveryAddressModel(
        name: '',
        phone: '0901234567',
        address: '123 Lê Lợi, Q1, TP.HCM',
        latitude: 10.77,
        longitude: 106.70,
      );
      expect(missingName.isValid, isFalse);

      final valid = DeliveryAddressModel(
        name: 'Nguyễn Văn A',
        phone: '0901234567',
        address: '123 Lê Lợi, Q1, TP.HCM',
        latitude: 10.77,
        longitude: 106.70,
      );
      expect(valid.isValid, isTrue);
    });

    test('MarketplaceFilterModel.copyWith(clearCategory: true) resets categoryId', () {
      const initial = MarketplaceFilterModel(categoryId: 'cat-1');
      final cleared = initial.copyWith(clearCategory: true);
      expect(cleared.categoryId, isNull);
    });

    test('BuyerOrderModel guards canConfirmDelivered on dispute/completed and blocks canCancel on inspection', () {
      final disputedOrder = BuyerOrderModel.fromJson({
        'id': 'ord-disp',
        'postId': 'post-1',
        'postTitle': 'Máy xay sinh tố',
        'status': 'DELIVERED',
        'escrowStatus': 'FROZEN',
        'hasActiveDispute': true,
        'finalPrice': 400000,
      });
      expect(disputedOrder.canConfirmDelivered, isFalse);

      final inspectedPaidOrder = BuyerOrderModel.fromJson({
        'id': 'ord-insp',
        'postId': 'post-1',
        'postTitle': 'Máy xay sinh tố',
        'status': 'PROCESSING',
        'escrowStatus': 'HELD',
        'hasInspection': true,
        'inspectionOrderType': 'AT_CENTER',
        'finalPrice': 400000,
      });
      expect(inspectedPaidOrder.canCancel, isFalse);

      final deliveredOrder = BuyerOrderModel.fromJson({
        'id': 'ord-deliv',
        'postId': 'post-1',
        'postTitle': 'Máy xay sinh tố',
        'status': 'DELIVERED',
        'escrowStatus': 'HELD',
        'finalPrice': 400000,
      });
      expect(deliveredOrder.canConfirmDelivered, isTrue);
    });

    test('AppException.fromDio preserves backend 403 message and maps 413/422/503 safely', () {
      DioException makeErr(int status, dynamic data) => DioException(
        requestOptions: RequestOptions(path: '/api/v1/orders'),
        response: Response(
          requestOptions: RequestOptions(path: '/api/v1/orders'),
          statusCode: status,
          data: data,
        ),
        type: DioExceptionType.badResponse,
      );

      final e403 = AppException.fromDio(
        makeErr(403, {'message': 'Tài khoản bị hạn chế giao dịch', 'code': 4031}),
      );
      expect(e403.message, 'Tài khoản bị hạn chế giao dịch');
      expect(e403.errorCode, '4031');
      expect(AppException.fromDio(makeErr(413, null)).statusCode, 413);
      expect(AppException.fromDio(makeErr(422, null)).statusCode, 422);
      expect(AppException.fromDio(makeErr(503, null)).statusCode, 503);
    });

    test('NotificationNotifier.markAsRead skips already-read items & delete handles empty list', () async {
      final repo = _FakeNotificationRepo();
      final container = ProviderContainer(
        overrides: [
          authNotifierProvider.overrideWith(_IdleAuthNotifier.new),
          notificationRepositoryProvider.overrideWithValue(repo),
        ],
      );
      addTearDown(container.dispose);

      final notifier = container.read(notificationNotifierProvider.notifier);
      await notifier.loadData();
      expect(container.read(notificationNotifierProvider).unreadCount, 1);

      await notifier.markAsRead('n-read');
      expect(repo.markReadCalls, 0);
      expect(container.read(notificationNotifierProvider).unreadCount, 1);

      await notifier.markAsRead('n-unread');
      expect(repo.markReadCalls, 1);
      expect(container.read(notificationNotifierProvider).unreadCount, 0);

      await notifier.deleteNotification('non-existent');
      expect(container.read(notificationNotifierProvider).notifications.length, 2);
    });
  });

  group('Buyer Transaction Parity Widget & Responsive Tests (360x800 & 390x844)', () {
    testWidgets('InspectionDeadlineCountdown displays hours modulo 24 when > 1 day', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: InspectionDeadlineCountdown(
              deadline: DateTime.now().add(const Duration(days: 1, hours: 6, minutes: 5)),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.textContaining('1 ngày 06:'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('TamperSealLookupSheet handles 404/network error cleanly without infinite spinner', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: TamperSealLookupSheet(
              repository: _FailingShipmentRepo(),
              initialSealId: 'SL-SEAL-404',
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.textContaining('SL-SEAL-404'), findsWidgets);
      expect(tester.takeException(), isNull);
    });

    testWidgets('VietQrDepositSheet & BuyerDisputesScreen render with zero overflow at 360x800 and 390x844', (
      tester,
    ) async {
      const sizes = [Size(360, 800), Size(390, 844)];
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      for (final size in sizes) {
        tester.view.physicalSize = size;
        await tester.pumpWidget(
          const ProviderScope(
            child: MaterialApp(home: Scaffold(body: VietQrDepositSheet())),
          ),
        );
        await tester.pump(const Duration(milliseconds: 100));
        expect(tester.takeException(), isNull, reason: 'VietQr @ $size');

        await tester.pumpWidget(
          const ProviderScope(
            child: MaterialApp(home: BuyerDisputesScreen()),
          ),
        );
        await tester.pump(const Duration(milliseconds: 100));
        expect(tester.takeException(), isNull, reason: 'Disputes @ $size');

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
      }
    });
  });
}
