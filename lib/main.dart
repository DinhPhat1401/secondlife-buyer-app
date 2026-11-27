import 'features/shipments/data/shipment_repository.dart';
import 'features/inspection/presentation/inspection_providers.dart';
import 'package:secondlife_realtime/secondlife_realtime.dart';
import 'core/storage/secure_storage_service.dart';
import 'features/auth/presentation/auth_providers.dart';
import 'features/orders/presentation/buyer_order_providers.dart';
import 'features/wallet/presentation/wallet_providers.dart';
import 'features/chat/presentation/chat_providers.dart';
import 'features/notifications/presentation/notification_providers.dart';
import 'features/marketplace/presentation/marketplace_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'core/config/app_config.dart';
import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await AppConfig.init();
  runApp(
    const ProviderScope(
      child: SecondLifeBuyerApp(),
    ),
  );
}

class SecondLifeBuyerApp extends ConsumerWidget {
  const SecondLifeBuyerApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(routerProvider);

    final account = ref.watch(authNotifierProvider.select((s) => s.isAuthenticated ? s.user?.id : null));
    final container = ProviderScope.containerOf(context, listen: false);
    return RealtimeSession(account: account, origin: AppConfig.baseUrl,
      revalidate: () async { await ref.read(apiClientProvider).dio.get('/api/v1/users/me'); },
      readToken: SecureStorageService().getAccessToken,
      refresh: (changes) async {
        bool needs(String kind) => changes.contains('RESUME') || changes.contains(kind);
        final jobs = <Future<void>>[];
        if (needs('NOTIFICATIONS') && container.exists(notificationNotifierProvider)) jobs.add(ref.read(notificationNotifierProvider.notifier).loadData());
        if (needs('WALLET') && container.exists(sellerWalletNotifierProvider)) jobs.add(ref.read(sellerWalletNotifierProvider.notifier).loadWalletData());
        if (needs('INSPECTION')) {
          ref.invalidate(myBuyerInspectionOrdersProvider);
          ref.invalidate(inspectionReturnFeeProvider);
        }
        if (needs('SHIPMENT')) {
          ref.invalidate(orderShipmentsProvider);
          ref.invalidate(inspectionOrderShipmentsProvider);
        }
        if (needs('ORDER') || needs('INSPECTION') || needs('SHIPMENT')) {
          if (container.exists(buyerOrdersNotifierProvider)) jobs.add(ref.read(buyerOrdersNotifierProvider.notifier).fetchOrders());
        }
        if (needs('LISTING')) {
          ref.invalidate(marketplacePostsProvider); ref.invalidate(postDetailProvider);
        }
        if (needs('CHAT')) {
          if (container.exists(chatRoomsNotifierProvider)) jobs.add(ref.read(chatRoomsNotifierProvider.notifier).fetchRooms());
          if (container.exists(chatMessagesNotifierProvider)) {
            final room = ref.read(chatMessagesNotifierProvider).currentRoomId;
            if (room != null) jobs.add(ref.read(chatMessagesNotifierProvider.notifier).fetchMessages(room));
          }
        }
        await Future.wait(jobs);
      },
      child: MaterialApp.router(
      title: AppConfig.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      routerConfig: router,
    ));
  }
}
