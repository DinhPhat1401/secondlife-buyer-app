import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:secondlife_app_buyer/core/network/api_client.dart';
import 'package:secondlife_app_buyer/core/router/app_router.dart';
import 'package:secondlife_app_buyer/features/auth/domain/user_model.dart';
import 'package:secondlife_app_buyer/features/auth/presentation/auth_providers.dart';
import 'package:secondlife_app_buyer/features/catalog/presentation/catalog_providers.dart';
import 'package:secondlife_app_buyer/features/chat/domain/chat_models.dart';
import 'package:secondlife_app_buyer/features/chat/presentation/chat_providers.dart';
import 'package:secondlife_app_buyer/features/chat/presentation/screens/chat_conversation_screen.dart';
import 'package:secondlife_app_buyer/features/checkout/domain/checkout_models.dart';
import 'package:secondlife_app_buyer/features/checkout/presentation/checkout_providers.dart';
import 'package:secondlife_app_buyer/features/dashboard/presentation/buyer_main_screen.dart';
import 'package:secondlife_app_buyer/features/inspection/presentation/inspection_providers.dart';
import 'package:secondlife_app_buyer/features/marketplace/data/marketplace_repository.dart';
import 'package:secondlife_app_buyer/features/marketplace/domain/marketplace_models.dart';
import 'package:secondlife_app_buyer/features/marketplace/presentation/marketplace_providers.dart';
import 'package:secondlife_app_buyer/features/marketplace/presentation/screens/product_detail_screen.dart';
import 'package:secondlife_app_buyer/features/marketplace/presentation/screens/search_filter_screen.dart';
import 'package:secondlife_app_buyer/features/notifications/domain/notification_models.dart';
import 'package:secondlife_app_buyer/features/notifications/presentation/notification_providers.dart';
import 'package:secondlife_app_buyer/features/notifications/presentation/screens/notification_center_screen.dart';
import 'package:secondlife_app_buyer/features/orders/domain/order_models.dart';
import 'package:secondlife_app_buyer/features/orders/presentation/buyer_order_providers.dart';
import 'package:secondlife_app_buyer/features/policy/data/policy_repository.dart';
import 'package:secondlife_app_buyer/features/reports/domain/user_report_model.dart';
import 'package:secondlife_app_buyer/features/reports/presentation/buyer_disputes_screen.dart';
import 'package:secondlife_app_buyer/features/reports/presentation/report_providers.dart';
import 'package:secondlife_app_buyer/features/reviews/presentation/order_review_providers.dart';
import 'package:secondlife_app_buyer/features/wallet/domain/wallet_models.dart';
import 'package:secondlife_app_buyer/features/wallet/presentation/screens/buyer_wallet_screen.dart';
import 'package:secondlife_app_buyer/features/wallet/presentation/wallet_providers.dart';

class _FixedAuthNotifier extends AuthNotifier {
  final AuthState fixedState;
  _FixedAuthNotifier(this.fixedState);

  @override
  AuthState build() => fixedState;
}

class _NoopPolicyConsentNotifier extends PolicyConsentNotifier {
  @override
  PolicyConsentState build() => const PolicyConsentState();

  @override
  Future<void> checkPendingConsent({bool force = false}) async {}
}

class _NoopDeliveryAddressNotifier extends SelectedDeliveryAddressNotifier {
  @override
  DeliveryAddressModel build() => DeliveryAddressModel(
    name: '',
    phone: '',
    latitude: 0,
    longitude: 0,
    address: '',
  );
}

class _SpyMarketplaceRepository extends MarketplaceRepository {
  _SpyMarketplaceRepository() : super(ApiClient());

  final List<MarketplaceFilterModel> recordedFilters = [];

  @override
  Future<MarketplacePageResult> searchMarketplacePosts(
    MarketplaceFilterModel filter,
  ) async {
    recordedFilters.add(filter);
    return MarketplacePageResult(
      items: [
        MarketplaceProductModel(
          id: 'p-1',
          postId: 'p-1',
          sellerId: 's-1',
          sellerName: 'Shop A',
          title: 'Tủ lạnh Inverter Panasonic',
          brand: 'Panasonic',
          description: 'Còn mới 95%',
          price: 2500000,
          status: 'ACTIVE',
          isInspected: true,
          conditionGrade: 'A',
          tamperSealId: 'SL-SEAL-999',
        ),
      ],
      page: filter.page,
      totalPages: 2,
      totalElements: 2,
      hasMore: filter.page == 0,
    );
  }
}

class _FakeBuyerOrdersNotifier extends BuyerOrdersNotifier {
  @override
  BuyerOrdersState build() => const BuyerOrdersState();

  @override
  Future<void> fetchOrders({String? query}) async {}
}

class _FakeChatRoomsNotifier extends ChatRoomsNotifier {
  final List<ChatRoomModel> initialRooms;
  _FakeChatRoomsNotifier(this.initialRooms);

  @override
  ChatRoomsState build() => ChatRoomsState(rooms: initialRooms);

  @override
  Future<void> fetchRooms() async {}
}

class _FakeWalletNotifier extends SellerWalletNotifier {
  int loadMoreTxCalls = 0;
  int loadMoreWdCalls = 0;

  @override
  SellerWalletState build() => SellerWalletState(
    wallet: SellerWalletModel(
      id: 'w-1',
      userId: 'u-1',
      balance: 1200000,
      updatedAt: DateTime(2026, 11, 28),
    ),
    transactions: [
      WalletTransactionModel(
        id: 'tx-1',
        amount: 500000,
        type: WalletTransactionType.deposit,
        description: 'Nạp tiền VietQR',
        createdAt: DateTime(2026, 11, 28, 10, 0),
      ),
      WalletTransactionModel(
        id: 'tx-2',
        amount: 200000,
        type: WalletTransactionType.payment,
        description: 'Thanh toán đơn hàng',
        createdAt: DateTime(2026, 11, 28, 11, 0),
      ),
    ],
    txHasMore: true,
    withdrawals: const [],
    wdHasMore: false,
  );

  @override
  Future<void> loadWalletData() async {}

  @override
  Future<void> setTransactionTypeFilter(String type) async {
    state = state.copyWith(transactionTypeFilter: type);
  }

  @override
  Future<void> loadMoreTransactions() async {
    loadMoreTxCalls++;
    state = state.copyWith(txHasMore: false);
  }

  @override
  Future<void> loadMoreWithdrawals() async {
    loadMoreWdCalls++;
    state = state.copyWith(wdHasMore: false);
  }
}

UserModel _makeUser({
  required List<String> roles,
  bool emailVerified = false,
  String id = 'u-1',
}) {
  return UserModel(
    id: id,
    email: 'buyer@secondlife.vn',
    fullName: 'Nguyen Van Buyer',
    accountStatus: 'ACTIVE',
    emailVerified: emailVerified,
    roles: roles,
    permissions: const [],
  );
}

void main() {
  group('Part A.1 — Router /verify-email & Buyer role gating', () {
    testWidgets(
      'Authenticated unverified buyer can open /verify-email without bouncing to /home',
      (tester) async {
        final container = ProviderContainer(
          overrides: [
            authNotifierProvider.overrideWith(
              () => _FixedAuthNotifier(
                AuthState(
                  status: AuthStatus.authenticated,
                  user: _makeUser(roles: ['ROLE_BUYER'], emailVerified: false),
                ),
              ),
            ),
            policyConsentNotifierProvider.overrideWith(
              _NoopPolicyConsentNotifier.new,
            ),
          ],
        );
        addTearDown(container.dispose);

        final router = container.read(routerProvider);
        router.go('/verify-email');

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp.router(routerConfig: router),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        expect(
          router.routerDelegate.currentConfiguration.uri.path,
          '/verify-email',
        );
        expect(find.text('Xác thực Email'), findsOneWidget);
      },
    );

    testWidgets(
      'Authenticated verified buyer visiting /verify-email redirects to /home',
      (tester) async {
        final container = ProviderContainer(
          overrides: [
            authNotifierProvider.overrideWith(
              () => _FixedAuthNotifier(
                AuthState(
                  status: AuthStatus.authenticated,
                  user: _makeUser(roles: ['ROLE_BUYER'], emailVerified: true),
                ),
              ),
            ),
            policyConsentNotifierProvider.overrideWith(
              _NoopPolicyConsentNotifier.new,
            ),
            marketplacePostsProvider.overrideWith((ref) async => const []),
            categoriesProvider.overrideWith((ref) async => const []),
            buyerOrdersNotifierProvider.overrideWith(
              _FakeBuyerOrdersNotifier.new,
            ),
            myBuyerInspectionOrdersProvider.overrideWith(
              (ref) async => const [],
            ),
            sellerWalletNotifierProvider.overrideWith(_FakeWalletNotifier.new),
            unreadNotificationCountProvider.overrideWith((ref) => 0),
            chatRoomsNotifierProvider.overrideWith(
              () => _FakeChatRoomsNotifier(const []),
            ),
            selectedDeliveryAddressProvider.overrideWith(
              _NoopDeliveryAddressNotifier.new,
            ),
          ],
        );
        addTearDown(container.dispose);

        final router = container.read(routerProvider);
        router.go('/verify-email');

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp.router(routerConfig: router),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        expect(router.routerDelegate.currentConfiguration.uri.path, '/home');
      },
    );

    testWidgets(
      'Non-buyer role (INSPECTOR) is blocked from Buyer tabs in BuyerMainScreen',
      (tester) async {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              authNotifierProvider.overrideWith(
                () => _FixedAuthNotifier(
                  AuthState(
                    status: AuthStatus.authenticated,
                    user: _makeUser(
                      roles: ['ROLE_INSPECTOR'],
                      emailVerified: true,
                    ),
                  ),
                ),
              ),
              policyConsentNotifierProvider.overrideWith(
                _NoopPolicyConsentNotifier.new,
              ),
              marketplacePostsProvider.overrideWith((ref) async => const []),
              categoriesProvider.overrideWith((ref) async => const []),
              unreadNotificationCountProvider.overrideWith((ref) => 0),
              chatRoomsNotifierProvider.overrideWith(
                () => _FakeChatRoomsNotifier(const []),
              ),
              selectedDeliveryAddressProvider.overrideWith(
                _NoopDeliveryAddressNotifier.new,
              ),
            ],
            child: const MaterialApp(home: BuyerMainScreen(initialIndex: 2)),
          ),
        );
        await tester.pump();

        expect(
          find.text('Không có quyền truy cập khu vực Người mua'),
          findsOneWidget,
        );
      },
    );
  });

  group('Part A.2 & A.3 — Server search debounce, query params & pre-inspected detail', () {
    test('MarketplaceFilterModel serializes exact BE /posts/search query params', () {
      const filter = MarketplaceFilterModel(
        keyword: '  tủ lạnh  ',
        categoryId: 'cat-1',
        condition: 'LIKE_NEW',
        minPrice: 1000000,
        maxPrice: 3000000,
        inspected: true,
        sort: 'priceAsc',
        page: 2,
        size: 20,
      );
      final params = filter.toSearchQueryParams();
      expect(params['q'], 'tủ lạnh');
      expect(params['categoryId'], 'cat-1');
      expect(params['condition'], 'LIKE_NEW');
      expect(params['minPrice'], 1000000);
      expect(params['maxPrice'], 3000000);
      expect(params['inspected'], isTrue);
      expect(params['sort'], 'priceAsc');
      expect(params['page'], 2);
      expect(params['size'], 20);
    });

    testWidgets('SearchFilterScreen debounces typing by 350ms before hitting server', (
      tester,
    ) async {
      final spyRepo = _SpyMarketplaceRepository();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            marketplaceRepositoryProvider.overrideWithValue(spyRepo),
            categoriesProvider.overrideWith((ref) async => const []),
          ],
          child: const MaterialApp(home: SearchFilterScreen()),
        ),
      );
      await tester.pumpAndSettle();

      final initialCalls = spyRepo.recordedFilters.length;
      expect(initialCalls, 1);

      final field = find.byType(TextField).first;
      await tester.enterText(field, 't');
      await tester.pump(const Duration(milliseconds: 100));
      await tester.enterText(field, 'tủ');
      await tester.pump(const Duration(milliseconds: 100));
      await tester.enterText(field, 'tủ lạnh');
      await tester.pump(const Duration(milliseconds: 200));

      // Still within debounce window -> no extra request yet
      expect(spyRepo.recordedFilters.length, initialCalls);

      // Advance past 350ms debounce
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pumpAndSettle();

      expect(spyRepo.recordedFilters.length, initialCalls + 1);
      expect(spyRepo.recordedFilters.last.keyword, 'tủ lạnh');
    });

    testWidgets(
      'ProductDetailScreen shows verified pre-inspection badge & metadata when pre-inspected',
      (tester) async {
        final product = MarketplaceProductModel.fromJson({
          'id': 'post-pre-1',
          'postId': 'post-pre-1',
          'sellerId': 'seller-1',
          'sellerName': 'Shop Gia Dụng',
          'title': 'Máy giặt LG Inverter 9kg',
          'brand': 'LG',
          'model': 'FV1409S4W',
          'description': 'Hoạt động êm ái',
          'itemCondition': 'LIKE_NEW',
          'price': 4200000,
          'originalPrice': 6500000,
          'status': 'ACTIVE',
          'shippingWeight': 15000,
          'shippingLength': 60,
          'shippingWidth': 55,
          'shippingHeight': 85,
          'isInspected': true,
          'inspectionMethod': 'AT_CENTER',
          'conditionGrade': 'A',
          'tamperSealId': 'SL-SEAL-778899',
        });

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              postDetailProvider('post-pre-1').overrideWith((ref) async => product),
              categoriesProvider.overrideWith((ref) async => const []),
              sellerReviewSummaryProvider('seller-1').overrideWith(
                (ref) async => null,
              ),
              authNotifierProvider.overrideWith(
                () => _FixedAuthNotifier(
                  const AuthState(status: AuthStatus.unauthenticated),
                ),
              ),
            ],
            child: const MaterialApp(
              home: ProductDetailScreen(postId: 'post-pre-1'),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.text('Đã Kiểm Định Kỹ Thuật Trước Khi Đăng Bán'),
          findsOneWidget,
        );
        expect(find.text('Hỗ Trợ Kiểm Định Kỹ Thuật (KTV)'), findsNothing);
        expect(find.textContaining('SL-SEAL-778899'), findsOneWidget);
        expect(find.text('Hãng: LG'), findsOneWidget);
        expect(find.text('Model: FV1409S4W'), findsOneWidget);
        expect(find.textContaining('15 kg'), findsOneWidget);
      },
    );
  });

  group('Part A.5 — BuyerOrderModel canConfirmDelivered & 48h Escrow', () {
    test('canConfirmDelivered is false during SHIPPING and true only on DELIVERED HELD', () {
      final shippingOrder = BuyerOrderModel.fromJson({
        'id': 'ord-ship',
        'postTitle': 'Máy lọc nước',
        'status': 'SHIPPING',
        'escrowStatus': 'HELD',
        'finalPrice': 1500000,
      });
      expect(shippingOrder.canConfirmDelivered, isFalse);

      final deliveredAt = DateTime.now().subtract(const Duration(hours: 2));
      final deliveredOrder = BuyerOrderModel.fromJson({
        'id': 'ord-deliv',
        'postTitle': 'Máy lọc nước',
        'status': 'DELIVERED',
        'escrowStatus': 'HELD',
        'shippingDeliveredAt': deliveredAt.toUtc().toIso8601String(),
        'finalPrice': 1500000,
      });
      expect(deliveredOrder.canConfirmDelivered, isTrue);
      expect(deliveredOrder.escrowAutoReleaseAt, isNotNull);
      expect(
        deliveredOrder.escrowAutoReleaseAt!
            .difference(deliveredAt.toLocal())
            .inHours,
        48,
      );

      final completedOrder = BuyerOrderModel.fromJson({
        'id': 'ord-done',
        'postTitle': 'Máy lọc nước',
        'status': 'COMPLETED',
        'escrowStatus': 'RELEASED',
        'finalPrice': 1500000,
      });
      expect(completedOrder.canConfirmDelivered, isFalse);
    });
  });

  group('Part A.6 — BuyerDisputesScreen initialReportId & return shipment CTA', () {
    testWidgets(
      'BuyerDisputesScreen honors initialReportId and shows create return shipment CTA',
      (tester) async {
        final report = UserReportModel(
          id: 'rep-target-01',
          requestId: 'req-1',
          orderId: 'ord-123',
          reasonCode: 'RETURN_NOT_AS_DESCRIBED',
          description: 'Máy bị lỗi nguồn không khởi động được',
          evidenceUrls: const [],
          status: 'CONFIRMED',
          responsibleParty: 'SELLER',
          resolutionAction: 'RETURN_AND_REFUND',
          decisionReason: 'Chấp nhận hoàn hàng và hoàn tiền',
          createdAt: DateTime(2026, 11, 25),
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              buyerReportsProvider.overrideWith((ref) async => [report]),
              buyerOrdersNotifierProvider.overrideWith(
                _FakeBuyerOrdersNotifier.new,
              ),
            ],
            child: const MaterialApp(
              home: BuyerDisputesScreen(initialReportId: 'rep-target-01'),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Auto-opened timeline dialog for initialReportId
        expect(find.text('Tiến trình khiếu nại'), findsOneWidget);
        expect(find.text('Mã hồ sơ: rep-target-01'), findsOneWidget);
        expect(find.text('Tạo vận đơn hoàn hàng'), findsWidgets);
      },
    );
  });

  group('Part A.7 — BuyerWalletScreen filters & pagination', () {
    testWidgets(
      'BuyerWalletScreen filters transactions by type and triggers load more pagination',
      (tester) async {
        tester.view.physicalSize = const Size(420, 1000);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final fakeWallet = _FakeWalletNotifier();

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              sellerWalletNotifierProvider.overrideWith(() => fakeWallet),
            ],
            child: const MaterialApp(home: BuyerWalletScreen()),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Nạp tiền VietQR'), findsWidgets);
        expect(find.text('Thanh toán đơn hàng'), findsOneWidget);
        expect(find.text('Tải thêm'), findsOneWidget);

        // Filter to DEPOSIT only
        await tester.tap(find.widgetWithText(ChoiceChip, 'Nạp tiền'));
        await tester.pumpAndSettle();

        expect(find.text('Thanh toán đơn hàng'), findsNothing);

        // Trigger load more
        await tester.ensureVisible(find.text('Tải thêm'));
        await tester.tap(find.text('Tải thêm'));
        await tester.pumpAndSettle();
        expect(fakeWallet.loadMoreTxCalls, 1);
      },
    );
  });

  group('Part A.8 — Chat unread count & message bubble alignment', () {
    test('ChatRoomsState tracks unread count and ChatConversationScreen aligns by currentUserId', () {
      final room1 = ChatRoomModel(
        id: 'room-1',
        postId: 'p-1',
        buyerId: 'buyer-1',
        sellerId: 'seller-1',
        buyerName: 'Buyer',
        sellerName: 'Seller A',
        lastMessage: 'Xin chào',
        updatedAt: '2026-11-28T10:00:00Z',
      );
      final room2 = ChatRoomModel(
        id: 'room-2',
        postId: 'p-2',
        buyerId: 'buyer-1',
        sellerId: 'seller-2',
        buyerName: 'Buyer',
        sellerName: 'Seller B',
        lastMessage: 'Còn hàng bạn nhé',
        updatedAt: '2026-11-28T12:00:00Z',
      );

      final state = ChatRoomsState(
        rooms: [room1, room2],
        lastReadByRoomId: {'room-1': DateTime.utc(2026, 11, 28, 11, 0)},
      );

      expect(state.isRoomUnread(room1), isFalse);
      expect(state.isRoomUnread(room2), isTrue);
      expect(state.unreadCount, 1);

      final msgFromBuyer = ChatMessageModel(
        id: 'm1',
        conversationId: 'room-1',
        senderId: 'buyer-1',
        messageContent: 'Hello',
        sentAt: '2026-11-28T10:00:00Z',
      );
      final msgFromOther = ChatMessageModel(
        id: 'm2',
        conversationId: 'room-1',
        senderId: 'seller-1',
        messageContent: 'Hi',
        sentAt: '2026-11-28T10:01:00Z',
      );

      expect(ChatConversationScreen.isOwnMessage(msgFromBuyer, 'buyer-1'), isTrue);
      expect(ChatConversationScreen.isOwnMessage(msgFromOther, 'buyer-1'), isFalse);
      // Even if buyer-1 is in room.buyerId, another logged-in user does NOT treat buyer-1 as own message
      expect(ChatConversationScreen.isOwnMessage(msgFromBuyer, 'seller-1'), isFalse);
    });
  });

  group('Part A.9 — Notification deep-link resolver', () {
    test('Preserves /wallet/withdrawals/:id and /reports/:id routes', () {
      final withdrawalNotif = NotificationModel(
        id: 'n-wd',
        title: 'Rút tiền',
        body: 'Đã chuyển khoản',
        type: NotificationType.wallet,
        targetUrl: '/wallet/withdrawals/wd-42',
        createdAt: DateTime.utc(2026, 11, 28, 10, 0),
      );
      expect(
        resolveBuyerNotificationRoute(withdrawalNotif),
        '/wallet/withdrawals/wd-42',
      );

      final reportNotif = NotificationModel(
        id: 'n-rep',
        title: 'Khiếu nại',
        body: 'Đã cập nhật kết quả',
        type: NotificationType.report,
        targetUrl: '/reports/rep-99',
        createdAt: DateTime.utc(2026, 11, 28, 10, 0),
      );
      expect(resolveBuyerNotificationRoute(reportNotif), '/reports/rep-99');

      final fallbackReportNotif = NotificationModel(
        id: 'n-rep-2',
        title: 'Khiếu nại',
        body: 'Đã cập nhật',
        type: NotificationType.report,
        referenceId: 'rep-100',
        createdAt: DateTime.utc(2026, 11, 28, 10, 0),
      );
      expect(
        resolveBuyerNotificationRoute(fallbackReportNotif),
        '/reports/rep-100',
      );

      final securityNotif = NotificationModel(
        id: 'n-sec',
        title: 'Bảo mật',
        body: 'Đổi mật khẩu',
        type: NotificationType.system,
        targetUrl: '/profile/security',
        createdAt: DateTime.utc(2026, 11, 28, 10, 0),
      );
      expect(
        resolveBuyerNotificationRoute(securityNotif),
        '/profile/security',
      );
    });
  });
}
