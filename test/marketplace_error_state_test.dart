import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:secondlife_app_buyer/features/auth/presentation/auth_providers.dart';
import 'package:secondlife_app_buyer/features/catalog/presentation/catalog_providers.dart';
import 'package:secondlife_app_buyer/features/checkout/domain/checkout_models.dart';
import 'package:secondlife_app_buyer/features/checkout/presentation/checkout_providers.dart';
import 'package:secondlife_app_buyer/features/marketplace/presentation/marketplace_providers.dart';
import 'package:secondlife_app_buyer/features/marketplace/presentation/screens/home_screen.dart';
import 'package:secondlife_app_buyer/features/notifications/presentation/notification_providers.dart';

class _UnauthenticatedAuthNotifier extends AuthNotifier {
  @override
  AuthState build() => const AuthState(status: AuthStatus.unauthenticated);
}

class _EmptyDeliveryAddressNotifier extends SelectedDeliveryAddressNotifier {
  @override
  DeliveryAddressModel build() => DeliveryAddressModel(
    name: '',
    phone: '',
    latitude: 0,
    longitude: 0,
    address: '',
  );
}

void main() {
  testWidgets('Marketplace error hides technical backend details', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 800);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authNotifierProvider.overrideWith(
            _UnauthenticatedAuthNotifier.new,
          ),
          selectedDeliveryAddressProvider.overrideWith(
            _EmptyDeliveryAddressNotifier.new,
          ),
          marketplacePostsProvider.overrideWith(
            (ref) async => throw StateError(
              'ERR_NGROK_3200 private-tunnel.example is offline',
            ),
          ),
          categoriesProvider.overrideWith((ref) async => []),
          unreadNotificationCountProvider.overrideWith((ref) => 0),
        ],
        child: const MaterialApp(home: HomeScreen()),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('Không thể tải danh sách sản phẩm'), findsOneWidget);
    expect(find.text('Vui lòng kiểm tra kết nối mạng rồi thử lại.'), findsOneWidget);
    expect(find.text('Thử lại'), findsOneWidget);
    expect(find.textContaining('ERR_NGROK_3200'), findsNothing);
    expect(find.textContaining('private-tunnel.example'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
