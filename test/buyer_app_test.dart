import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:secondlife_app_buyer/features/catalog/presentation/catalog_providers.dart';
import 'package:secondlife_app_buyer/features/checkout/domain/checkout_models.dart';
import 'package:secondlife_app_buyer/features/dashboard/presentation/buyer_main_screen.dart';
import 'package:secondlife_app_buyer/features/marketplace/domain/marketplace_models.dart';
import 'package:secondlife_app_buyer/features/marketplace/presentation/marketplace_providers.dart';
import 'package:secondlife_app_buyer/features/notifications/presentation/notification_providers.dart';
import 'package:secondlife_app_buyer/features/orders/domain/order_models.dart';
import 'package:secondlife_app_buyer/features/orders/presentation/buyer_order_providers.dart';
import 'package:secondlife_app_buyer/features/inspection/presentation/inspection_providers.dart';
import 'package:secondlife_app_buyer/features/auth/presentation/password_recovery_screen.dart';
import 'package:secondlife_app_buyer/features/auth/presentation/change_password_dialog.dart';
import 'package:secondlife_app_buyer/features/reports/presentation/buyer_disputes_screen.dart';
import 'package:secondlife_app_buyer/features/reports/presentation/report_providers.dart';
import 'package:secondlife_app_buyer/features/wallet/domain/wallet_models.dart';
import 'package:secondlife_app_buyer/features/wallet/presentation/wallet_providers.dart';

class MockBuyerOrdersNotifier extends BuyerOrdersNotifier {
  @override
  BuyerOrdersState build() =>
      const BuyerOrdersState(isLoading: false, orders: []);

  @override
  Future<void> fetchOrders({String? query}) async {}
}

class MockSellerWalletNotifier extends SellerWalletNotifier {
  @override
  SellerWalletState build() => SellerWalletState(
    isLoading: false,
    wallet: SellerWalletModel(
      id: 'w-1',
      userId: 'u-1',
      balance: 2500000,
      updatedAt: DateTime.now(),
    ),
  );
}

void main() {
  group('Buyer Marketplace Models Tests', () {
    test('Parses MarketplaceProductModel from JSON correctly', () {
      final json = {
        'id': 'post-101',
        'postId': 'post-101',
        'sellerId': 'seller-202',
        'sellerName': 'Trần Văn An',
        'sellerAddress': 'Đống Đa, Hà Nội',
        'title': 'Nồi cơm điện tử Cuckoo 1.8L',
        'description': 'Nồi cơm còn rất mới, nấu cơm dẻo và giữ nhiệt 24h.',
        'itemCondition': 'LIKE_NEW',
        'price': 1200000,
        'status': 'ACTIVE',
        'imageUrls': [
          'https://example.com/img1.jpg',
          'https://example.com/img2.jpg',
        ],
        'publishedAt': '2026-10-15T08:00:00Z',
      };

      final product = MarketplaceProductModel.fromJson(json);

      expect(product.id, 'post-101');
      expect(product.sellerName, 'Trần Văn An');
      expect(product.price, 1200000);
      expect(product.conditionLabel, 'Như mới');
      expect(product.primaryImage, 'https://example.com/img1.jpg');
      expect(product.formattedPrice, contains('1.200.000'));
    });

    test('MarketplaceFilterModel copyWith updates criteria properly', () {
      const filter = MarketplaceFilterModel(categoryId: 'cat-1');
      final updated = filter.copyWith(minPrice: 500000, maxPrice: 2000000);

      expect(updated.categoryId, 'cat-1');
      expect(updated.minPrice, 500000);
      expect(updated.maxPrice, 2000000);
    });
  });

  group('Buyer Checkout Models Tests', () {
    test('Parses ShippingQuoteModel and calculates formatted amounts', () {
      final json = {
        'quoteId': 'quote-777',
        'shippingFee': 45000,
        'productPrice': 1200000,
        'totalPayable': 1245000,
        'provider': 'Lalamove',
        'serviceType': 'MOTORCYCLE',
      };

      final quote = ShippingQuoteModel.fromJson(json);

      expect(quote.quoteId, 'quote-777');
      expect(quote.shippingFee, 45000);
      expect(quote.productPrice, 1200000);
      expect(quote.totalPayable, 1245000);
      expect(quote.provider, 'Lalamove');
      expect(quote.formattedTotalPayable, contains('1.245.000'));
    });

    test('CreateOrderRequestModel converts to JSON with requestId', () {
      final req = CreateOrderRequestModel(
        postId: 'post-101',
        shippingQuoteId: 'quote-777',
        requestId: 'req-uuid-1234',
        negotiationId: 'neg-555',
      );

      final json = req.toJson();

      expect(json['postId'], 'post-101');
      expect(json['shippingQuoteId'], 'quote-777');
      expect(json['requestId'], 'req-uuid-1234');
      expect(json['negotiationId'], 'neg-555');
    });
  });

  group('Buyer Orders Models Tests', () {
    test('Maps OrderStatus and determines buyer actions', () {
      final orderShipping = BuyerOrderModel(
        id: 'ord-1',
        postTitle: 'Tủ lạnh mini',
        sellerId: 's-1',
        sellerName: 'Shop A',
        deliveryAddress: 'Hà Nội',
        itemPrice: 1500000,
        shippingFee: 50000,
        totalAmount: 1550000,
        status: OrderStatus.shipping,
        rawStatus: 'SHIPPING',
        escrowStatus: 'HELD',
      );

      // Delivery confirmation is only allowed once carrier marks order DELIVERED
      expect(orderShipping.canConfirmDelivered, isFalse);
      expect(orderShipping.canCancel, isFalse);

      final orderDelivered = BuyerOrderModel(
        id: 'ord-1b',
        postTitle: 'Tủ lạnh mini',
        sellerId: 's-1',
        sellerName: 'Shop A',
        deliveryAddress: 'Hà Nội',
        itemPrice: 1500000,
        shippingFee: 50000,
        totalAmount: 1550000,
        status: OrderStatus.delivered,
        rawStatus: 'DELIVERED',
        escrowStatus: 'HELD',
      );

      expect(orderDelivered.canConfirmDelivered, isTrue);
      expect(orderDelivered.canCancel, isFalse);

      final orderPending = BuyerOrderModel(
        id: 'ord-2',
        postTitle: 'Quạt đứng',
        sellerId: 's-1',
        sellerName: 'Shop A',
        deliveryAddress: 'Hà Nội',
        itemPrice: 300000,
        totalAmount: 330000,
        status: OrderStatus.pending,
      );

      expect(orderPending.canCancel, isTrue);
      expect(orderPending.canConfirmDelivered, isFalse);
    });
  });

  group('Buyer UI Smoke Tests', () {
    testWidgets('Password recovery shows the Web required fields', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        const ProviderScope(child: MaterialApp(home: PasswordRecoveryScreen())),
      );

      expect(find.text('Địa chỉ Email tài khoản *'), findsOneWidget);
      expect(find.text('Mã xác thực OTP (6 chữ số) *'), findsOneWidget);
      expect(find.text('Mật khẩu mới *'), findsOneWidget);
      expect(find.text('Nhập lại mật khẩu mới *'), findsOneWidget);
      expect(find.text('Gửi mã OTP'), findsOneWidget);
      expect(find.text('Xác nhận đổi mật khẩu'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Change password exposes the Web request fields', (
      tester,
    ) async {
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(home: Scaffold(body: ChangePasswordDialog())),
        ),
      );
      expect(find.text('Mật khẩu hiện tại *'), findsOneWidget);
      expect(find.text('Mật khẩu mới *'), findsOneWidget);
      expect(find.text('Xác nhận mật khẩu mới *'), findsOneWidget);
      expect(find.text('Cập nhật mật khẩu'), findsOneWidget);
    });

    testWidgets('Buyer disputes has an empty state and create action', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            buyerReportsProvider.overrideWith((ref) async => []),
            buyerOrdersNotifierProvider.overrideWith(
              MockBuyerOrdersNotifier.new,
            ),
          ],
          child: const MaterialApp(home: BuyerDisputesScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Khiếu nại của tôi'), findsOneWidget);
      expect(find.text('Bạn chưa có khiếu nại nào.'), findsOneWidget);
      expect(find.text('Tạo khiếu nại'), findsOneWidget);

      await tester.tap(find.byType(FloatingActionButton));
      await tester.pumpAndSettle();
      expect(find.text('Báo cáo & khiếu nại'), findsOneWidget);
      expect(find.text('Chọn đơn hàng cần khiếu nại *'), findsOneWidget);
      expect(find.text('Lý do khiếu nại *'), findsOneWidget);
      expect(find.text('Chi tiết sự việc *'), findsOneWidget);
      expect(find.text('Thêm ảnh bằng chứng (tùy chọn)'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Buyer dispute creation adapts to supported viewports', (
      tester,
    ) async {
      const viewports = <Size>[
        Size(360, 800),
        Size(390, 844),
        Size(600, 900),
        Size(768, 1024),
        Size(1024, 768),
        Size(1366, 768),
        Size(1440, 900),
        Size(1920, 1080),
      ];
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      for (final viewport in viewports) {
        tester.view.physicalSize = viewport;
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              buyerReportsProvider.overrideWith((ref) async => []),
              buyerOrdersNotifierProvider.overrideWith(
                MockBuyerOrdersNotifier.new,
              ),
            ],
            child: const MaterialApp(home: BuyerDisputesScreen()),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byType(FloatingActionButton));
        await tester.pumpAndSettle();

        expect(
          find.text('Chọn đơn hàng cần khiếu nại *'),
          findsOneWidget,
          reason: 'The form should remain available at $viewport.',
        );
        expect(
          tester.takeException(),
          isNull,
          reason: 'The dispute flow overflowed at $viewport.',
        );
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
      }
    });

    testWidgets('Renders BuyerMainScreen with all 4 navigation tabs', (
      tester,
    ) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            marketplacePostsProvider.overrideWith((ref) => Future.value([])),
            categoriesProvider.overrideWith((ref) => Future.value([])),
            buyerOrdersNotifierProvider.overrideWith(
              MockBuyerOrdersNotifier.new,
            ),
            myBuyerInspectionOrdersProvider.overrideWith(
              (ref) => Future.value([]),
            ),
            sellerWalletNotifierProvider.overrideWith(
              MockSellerWalletNotifier.new,
            ),
            unreadNotificationCountProvider.overrideWith((ref) => 0),
          ],
          child: const MaterialApp(home: BuyerMainScreen()),
        ),
      );

      await tester.pump();

      expect(find.text('Khám phá'), findsOneWidget);
      expect(find.text('Tìm kiếm'), findsOneWidget);
      expect(find.text('Đơn mua'), findsOneWidget);
      expect(find.text('Tài khoản'), findsOneWidget);
    });
  });
}
