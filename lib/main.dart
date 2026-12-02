import 'dart:async';
import 'package:dio/dio.dart';
import 'core/network/api_client.dart';
import 'core/network/error_handler.dart';
import 'features/policy/data/policy_repository.dart';
import 'features/policy/presentation/policy_reacceptance_dialog.dart';
import 'features/shipments/data/shipment_repository.dart';
import 'features/inspection/presentation/inspection_providers.dart';
import 'package:secondlife_realtime/secondlife_realtime.dart';
import 'features/auth/presentation/auth_providers.dart';
import 'features/checkout/presentation/checkout_providers.dart';
import 'features/negotiations/presentation/negotiation_providers.dart';
import 'features/orders/presentation/buyer_order_providers.dart';
import 'features/reports/presentation/report_providers.dart';
import 'features/reviews/presentation/order_review_providers.dart';
import 'features/wallet/presentation/wallet_providers.dart';
import 'features/chat/presentation/chat_providers.dart';
import 'features/notifications/presentation/notification_providers.dart';
import 'features/marketplace/presentation/marketplace_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'core/config/app_config.dart';
import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';

/// Never retry 4xx client/auth errors (401/403/400/404/422/428) in Riverpod 3 so
/// an expired session or policy gate never causes a retry storm.
Duration? buyerProviderRetryPolicy(int retryCount, Object error) {
  int? statusCode;
  if (error is AppException) {
    statusCode = error.statusCode;
  } else if (error is DioException) {
    statusCode = error.response?.statusCode;
  }
  if (statusCode != null && statusCode >= 400 && statusCode < 500) {
    return null;
  }
  if (retryCount >= 2) return null;
  return Duration(milliseconds: 500 * (1 << retryCount));
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await AppConfig.init();
  runApp(
    ProviderScope(
      retry: buyerProviderRetryPolicy,
      child: const SecondLifeBuyerApp(),
    ),
  );
}

class SecondLifeBuyerApp extends ConsumerStatefulWidget {
  const SecondLifeBuyerApp({super.key});

  @override
  ConsumerState<SecondLifeBuyerApp> createState() => _SecondLifeBuyerAppState();
}

class _SecondLifeBuyerAppState extends ConsumerState<SecondLifeBuyerApp>
    with WidgetsBindingObserver {
  StreamSubscription<void>? _policyRequiredSub;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _bindPolicyStream(ref.read(apiClientProvider));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (ref.read(authNotifierProvider).isAuthenticated) {
        ref.read(policyConsentNotifierProvider.notifier).checkPendingConsent();
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _policyRequiredSub?.cancel();
    super.dispose();
  }

  void _bindPolicyStream(ApiClient client) {
    _policyRequiredSub?.cancel();
    _policyRequiredSub = client.onPolicyAcceptanceRequired.listen((_) {
      if (!mounted) return;
      if (!ref.read(authNotifierProvider).isAuthenticated) return;
      ref
          .read(policyConsentNotifierProvider.notifier)
          .checkPendingConsent(force: true);
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        mounted &&
        ref.read(authNotifierProvider).isAuthenticated) {
      ref.read(policyConsentNotifierProvider.notifier).checkPendingConsent();
    }
  }

  void _maybePresentConsentDialog() {
    if (!mounted) return;
    if (!ref.read(authNotifierProvider).isAuthenticated) return;
    final consentState = ref.read(policyConsentNotifierProvider);
    if (!consentState.requiresBlockingModal) return;
    if (PolicyReacceptanceDialog.isShowing) return;

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      if (!ref.read(authNotifierProvider).isAuthenticated) return;
      if (!ref.read(policyConsentNotifierProvider).requiresBlockingModal) {
        return;
      }
      final navContext = rootNavigatorKey.currentContext;
      if (navContext == null || !navContext.mounted) return;
      await PolicyReacceptanceDialog.show(navContext);
    });
  }

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(routerProvider);

    ref.listen<ApiClient>(apiClientProvider, (_, next) {
      _bindPolicyStream(next);
    });

    ref.listen<AuthState>(authNotifierProvider, (previous, next) {
      final wasAuth = previous?.isAuthenticated == true;
      if (!wasAuth && next.isAuthenticated) {
        ref
            .read(policyConsentNotifierProvider.notifier)
            .checkPendingConsent(force: true);
      } else if (wasAuth && !next.isAuthenticated) {
        ref.read(policyConsentNotifierProvider.notifier).reset();
      }
    });

    ref.listen<PolicyConsentState>(policyConsentNotifierProvider, (_, next) {
      if (next.requiresBlockingModal) {
        _maybePresentConsentDialog();
      }
    });

    final account = ref.watch(
      authNotifierProvider.select((s) => s.isAuthenticated ? s.user?.id : null),
    );
    final container = ProviderScope.containerOf(context, listen: false);
    return RealtimeSession(
      account: account,
      origin: AppConfig.baseUrl,
      revalidate: () async {
        await ref.read(apiClientProvider).dio.get('/api/v1/users/me');
      },
      readToken: ref.read(secureStorageProvider).getAccessToken,
      refresh: (changes) async {
        if (!ref.read(authNotifierProvider).isAuthenticated) return;
        bool needs(String kind) =>
            changes.contains('RESUME') || changes.contains(kind);
        final jobs = <Future<void>>[];
        if (changes.contains('RESUME')) {
          jobs.add(
            ref
                .read(policyConsentNotifierProvider.notifier)
                .checkPendingConsent(),
          );
        }
        if (needs('NOTIFICATIONS') &&
            container.exists(notificationNotifierProvider)) {
          jobs.add(ref.read(notificationNotifierProvider.notifier).loadData());
        }
        if ((needs('WALLET') || needs('WITHDRAWAL')) &&
            container.exists(sellerWalletNotifierProvider)) {
          jobs.add(
            ref.read(sellerWalletNotifierProvider.notifier).loadWalletData(),
          );
        }
        if (needs('ORDER') || needs('WALLET')) {
          ref.invalidate(orderBankPaymentProvider);
          ref.invalidate(orderReviewProvider);
          ref.invalidate(sellerReviewsProvider);
          ref.invalidate(sellerReviewSummaryProvider);
        }
        if (needs('NEGOTIATION') &&
            container.exists(buyerNegotiationsNotifierProvider)) {
          jobs.add(
            ref
                .read(buyerNegotiationsNotifierProvider.notifier)
                .fetchNegotiations(),
          );
        }
        if ((needs('REPORT') || needs('DISPUTE')) &&
            container.exists(buyerReportsProvider)) {
          ref.invalidate(buyerReportsProvider);
        }
        if (needs('INSPECTION') &&
            container.exists(myBuyerInspectionOrdersProvider)) {
          ref.invalidate(myBuyerInspectionOrdersProvider);
          ref.invalidate(inspectionReturnFeeProvider);
        }
        if (needs('SHIPMENT') || needs('ORDER')) {
          ref.invalidate(orderShipmentsProvider);
          ref.invalidate(inspectionOrderShipmentsProvider);
          ref.invalidate(shipmentTrackingBundleProvider);
        }
        if (needs('ORDER') || needs('INSPECTION') || needs('SHIPMENT')) {
          if (container.exists(buyerOrdersNotifierProvider)) {
            jobs.add(
              ref.read(buyerOrdersNotifierProvider.notifier).fetchOrders(),
            );
          }
        }
        if (needs('LISTING')) {
          ref.invalidate(marketplacePostsProvider);
          ref.invalidate(postDetailProvider);
        }
        if (needs('CHAT')) {
          if (container.exists(chatRoomsNotifierProvider)) {
            jobs.add(ref.read(chatRoomsNotifierProvider.notifier).fetchRooms());
          }
          if (container.exists(chatMessagesNotifierProvider)) {
            final room = ref.read(chatMessagesNotifierProvider).currentRoomId;
            if (room != null) {
              jobs.add(
                ref
                    .read(chatMessagesNotifierProvider.notifier)
                    .fetchMessages(room),
              );
            }
          }
        }
        await Future.wait(jobs);
      },
      child: MaterialApp.router(
        title: AppConfig.appName,
        debugShowCheckedModeBanner: false,
        theme: AppTheme.lightTheme,
        routerConfig: router,
      ),
    );
  }
}
