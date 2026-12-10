import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../features/auth/presentation/auth_providers.dart';
import '../../features/auth/presentation/login_screen.dart';
import '../../features/auth/presentation/register_screen.dart';
import '../../features/auth/presentation/verify_email_screen.dart';
import '../../features/auth/presentation/password_recovery_screen.dart';
import '../../features/splash/presentation/splash_screen.dart';
import '../../features/checkout/presentation/screens/checkout_screen.dart';
import '../../features/checkout/presentation/screens/order_bank_transfer_screen.dart';
import '../../features/checkout/presentation/screens/delivery_address_picker_screen.dart';
import '../../features/checkout/domain/checkout_models.dart';
import '../../features/dashboard/presentation/buyer_main_screen.dart';
import '../../features/marketplace/presentation/screens/product_detail_screen.dart';
import '../../features/notifications/presentation/screens/notification_center_screen.dart';
import '../../features/shipments/domain/shipment_models.dart';
import '../../features/shipments/presentation/screens/shipment_tracking_screen.dart';
import '../../features/wallet/presentation/screens/buyer_wallet_screen.dart';
import '../../features/wallet/presentation/screens/withdrawal_history_screen.dart';
import '../../features/chat/domain/chat_models.dart';
import '../../features/chat/presentation/screens/chat_inbox_screen.dart';
import '../../features/chat/presentation/screens/chat_conversation_screen.dart';
import '../../features/chat/presentation/screens/chat_post_resolver_screen.dart';
import '../../features/inspection/domain/inspection_models.dart';
import '../../features/negotiations/presentation/screens/buyer_negotiations_screen.dart';
import '../../features/policy/domain/policy_models.dart';
import '../../features/policy/presentation/terms_of_service_screen.dart';
import '../../features/reports/presentation/buyer_disputes_screen.dart';

class RouterNotifier extends ChangeNotifier {
  final Ref _ref;

  RouterNotifier(this._ref) {
    _ref.listen<AuthState>(authNotifierProvider, (_, _) => notifyListeners());
  }

  String? redirect(BuildContext context, GoRouterState state) {
    if (state.matchedLocation == '/splash') {
      return null;
    }

    final authState = _ref.read(authNotifierProvider);
    final isAuth = authState.isAuthenticated;
    final user = authState.user;
    final isUnauthorized = state.matchedLocation == '/unauthorized';
    final isVerifyEmail = state.matchedLocation == '/verify-email';
    final isLoggingIn =
        state.matchedLocation == '/login' ||
        state.matchedLocation == '/register' ||
        state.matchedLocation == '/forgot-password';

    // Public marketplace browsing & Terms of Service are permitted without login
    final isPublicRoute =
        state.matchedLocation == '/' ||
        state.matchedLocation == '/home' ||
        state.matchedLocation == '/marketplace' ||
        state.matchedLocation == '/search' ||
        state.matchedLocation == '/terms-of-service' ||
        state.matchedLocation.startsWith('/products/') ||
        state.matchedLocation.startsWith('/posts/');

    if (!isAuth && !isLoggingIn && !isVerifyEmail && !isPublicRoute) {
      return '/login';
    }

    if (isUnauthorized) return null;

    if (isVerifyEmail) {
      if (isAuth && (user?.emailVerified ?? false)) {
        return (user?.isBuyer ?? false) ? '/home' : '/unauthorized';
      }
      return null;
    }

    if (isAuth && !isLoggingIn && !isPublicRoute && !(user?.isBuyer ?? false)) {
      return '/unauthorized';
    }

    if (isAuth && isLoggingIn) {
      if (state.matchedLocation == '/register' &&
          user != null &&
          !user.emailVerified) {
        return null;
      }
      return (user?.isBuyer ?? false) ? '/home' : '/unauthorized';
    }

    return null;
  }
}

final rootNavigatorKey = GlobalKey<NavigatorState>();

final routerNotifierProvider = Provider<RouterNotifier>((ref) {
  return RouterNotifier(ref);
});

final routerProvider = Provider<GoRouter>((ref) {
  final notifier = ref.watch(routerNotifierProvider);

  return GoRouter(
    navigatorKey: rootNavigatorKey,
    initialLocation: '/splash',
    refreshListenable: notifier,
    redirect: notifier.redirect,
    errorBuilder: (context, state) => Scaffold(
      appBar: AppBar(title: const Text('Không tìm thấy trang')),
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.explore_off_outlined,
                  size: 56,
                  color: Colors.grey,
                ),
                const SizedBox(height: 12),
                const Text(
                  'Đường dẫn không tồn tại hoặc đã thay đổi.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                Text(
                  state.uri.toString(),
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 12, color: Colors.grey),
                ),
                const SizedBox(height: 20),
                FilledButton.icon(
                  onPressed: () => context.go('/home'),
                  icon: const Icon(Icons.home_outlined),
                  label: const Text('Về trang chủ'),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
    routes: [
      GoRoute(
        path: '/splash',
        builder: (context, state) => const SplashScreen(),
      ),
      GoRoute(path: '/login', builder: (context, state) => const LoginScreen()),
      GoRoute(
        path: '/register',
        builder: (context, state) => const RegisterScreen(),
      ),
      GoRoute(
        path: '/verify-email',
        builder: (context, state) {
          final extraEmail = state.extra as String?;
          final email = (extraEmail != null && extraEmail.trim().isNotEmpty)
              ? extraEmail.trim()
              : (ref.read(authNotifierProvider).user?.email ?? '');
          return VerifyEmailScreen(email: email);
        },
      ),
      GoRoute(
        path: '/forgot-password',
        builder: (context, state) => const PasswordRecoveryScreen(),
      ),
      GoRoute(
        path: '/terms-of-service',
        builder: (context, state) {
          final policy = state.extra is PolicyVersionModel
              ? state.extra as PolicyVersionModel
              : null;
          return TermsOfServiceScreen(initialPolicy: policy);
        },
      ),
      GoRoute(
        path: '/unauthorized',
        builder: (context, state) => Scaffold(
          appBar: AppBar(title: const Text('Không có quyền truy cập')),
          body: SafeArea(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.lock_person_outlined,
                      size: 56,
                      color: Colors.orange,
                    ),
                    const SizedBox(height: 14),
                    const Text(
                      'Tài khoản này không có quyền sử dụng ứng dụng người mua.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 20),
                    Wrap(
                      spacing: 12,
                      runSpacing: 8,
                      alignment: WrapAlignment.center,
                      children: [
                        OutlinedButton.icon(
                          onPressed: () => context.go('/home'),
                          icon: const Icon(Icons.arrow_back),
                          label: const Text('Về trang chủ'),
                        ),
                        FilledButton.icon(
                          onPressed: () async {
                            await ref
                                .read(authNotifierProvider.notifier)
                                .logout();
                            if (context.mounted) {
                              context.go('/login');
                            }
                          },
                          icon: const Icon(Icons.logout),
                          label: const Text('Đăng xuất'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
      GoRoute(
        path: '/disputes',
        builder: (context, state) => BuyerDisputesScreen(
          initialOrderId: state.uri.queryParameters['orderId'],
          initialPostId: state.uri.queryParameters['postId'],
          initialReportId: state.uri.queryParameters['reportId'],
        ),
      ),
      GoRoute(
        path: '/reports',
        builder: (context, state) => const BuyerDisputesScreen(),
      ),
      GoRoute(
        path: '/reports/:reportId',
        builder: (context, state) => BuyerDisputesScreen(
          initialReportId: state.pathParameters['reportId'],
        ),
      ),

      // Main Navigation Tabs
      GoRoute(
        path: '/',
        redirect: (_, _) => '/home',
      ),
      GoRoute(
        path: '/home',
        builder: (context, state) => const BuyerMainScreen(initialIndex: 0),
      ),
      GoRoute(
        path: '/marketplace',
        builder: (context, state) => const BuyerMainScreen(initialIndex: 0),
      ),
      GoRoute(
        path: '/search',
        builder: (context, state) => const BuyerMainScreen(initialIndex: 1),
      ),
      GoRoute(
        path: '/orders',
        builder: (context, state) {
          final extra = state.extra as Map<String, dynamic>?;
          final tab = extra?['tab'] as int? ?? 0;
          return BuyerMainScreen(initialIndex: 2, initialOrderTab: tab);
        },
      ),
      GoRoute(
        path: '/buyer/orders/:orderId',
        builder: (context, state) => BuyerMainScreen(
          initialIndex: 2,
          initialOrderTab: 0,
          initialOrderId: state.pathParameters['orderId'],
        ),
      ),
      GoRoute(
        path: '/orders/:orderId',
        builder: (context, state) => BuyerMainScreen(
          initialIndex: 2,
          initialOrderTab: 0,
          initialOrderId: state.pathParameters['orderId'],
        ),
      ),
      GoRoute(
        path: '/inspection-orders',
        builder: (context, state) =>
            const BuyerMainScreen(initialIndex: 2, initialOrderTab: 1),
      ),
      GoRoute(
        path: '/buyer/inspections/:inspectionId',
        builder: (context, state) => BuyerMainScreen(
          initialIndex: 2,
          initialOrderTab: 1,
          initialInspectionId: state.pathParameters['inspectionId'],
        ),
      ),
      GoRoute(
        path: '/buyer/inspections/:inspectionId/decision',
        builder: (context, state) => BuyerMainScreen(
          initialIndex: 2,
          initialOrderTab: 1,
          initialInspectionId: state.pathParameters['inspectionId'],
        ),
      ),
      GoRoute(
        path: '/profile',
        builder: (context, state) => const BuyerMainScreen(initialIndex: 3),
      ),
      GoRoute(
        path: '/profile/security',
        builder: (context, state) =>
            const BuyerMainScreen(initialIndex: 3, openSecurityDialog: true),
      ),

      // Sub-screens
      GoRoute(
        path: '/products/:id',
        builder: (context, state) {
          final id = state.pathParameters['id']!;
          return ProductDetailScreen(postId: id);
        },
      ),
      GoRoute(
        path: '/posts/:id',
        builder: (context, state) {
          final id = state.pathParameters['id']!;
          return ProductDetailScreen(postId: id);
        },
      ),
      GoRoute(
        path: '/checkout',
        builder: (context, state) {
          final postId = state.uri.queryParameters['postId'] ?? '';
          final negotiationId = state.uri.queryParameters['negotiationId'];
          return CheckoutScreen(postId: postId, negotiationId: negotiationId);
        },
      ),
      GoRoute(
        path: '/checkout/address',
        builder: (context, state) {
          final address = state.extra;
          if (address is! DeliveryAddressModel) {
            return const BuyerMainScreen(initialIndex: 0);
          }
          return DeliveryAddressPickerScreen(initialAddress: address);
        },
      ),
      GoRoute(
        path: '/order-bank-transfer/:id',
        builder: (context, state) {
          final id = state.pathParameters['id']!;
          return OrderBankTransferScreen(orderId: id);
        },
      ),
      GoRoute(
        path: '/wallet',
        builder: (context, state) => const BuyerWalletScreen(),
      ),
      GoRoute(
        path: '/wallet/withdrawals',
        builder: (context, state) => const WithdrawalHistoryScreen(),
      ),
      GoRoute(
        path: '/wallet/withdrawals/:id',
        builder: (context, state) => WithdrawalHistoryScreen(
          initialWithdrawalId: state.pathParameters['id'],
        ),
      ),
      GoRoute(
        path: '/notifications',
        builder: (context, state) => const NotificationCenterScreen(),
      ),
      GoRoute(
        path: '/negotiations',
        builder: (context, state) => const BuyerNegotiationsScreen(),
      ),
      GoRoute(
        path: '/shipments/tracking/:id',
        builder: (context, state) {
          final id = state.pathParameters['id']!;
          final extra = state.extra is ShipmentTrackingModel
              ? state.extra as ShipmentTrackingModel
              : null;
          return ShipmentTrackingScreen(
            shipmentId: id,
            initialShipment: extra,
          );
        },
      ),
      GoRoute(
        path: '/chat',
        builder: (context, state) {
          final postId = state.uri.queryParameters['postId'];
          final roomId = state.uri.queryParameters['roomId'];
          return ChatPostResolverScreen(
            postId: postId,
            roomId: roomId,
            initialInspectionDraft: state.extra is InspectionProposalDraft
                ? state.extra as InspectionProposalDraft
                : null,
          );
        },
      ),
      GoRoute(
        path: '/chats',
        builder: (context, state) => const ChatInboxScreen(),
      ),
      GoRoute(
        path: '/chats/:id',
        builder: (context, state) {
          final id = state.pathParameters['id'] ?? '';
          final room = state.extra as ChatRoomModel?;
          return ChatConversationScreen(roomId: id, room: room);
        },
      ),
    ],
  );
});
