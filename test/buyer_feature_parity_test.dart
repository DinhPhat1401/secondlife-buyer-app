import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:secondlife_app_buyer/features/auth/domain/user_model.dart';
import 'package:secondlife_app_buyer/features/auth/presentation/auth_providers.dart';
import 'package:secondlife_app_buyer/features/checkout/data/checkout_repository.dart';
import 'package:secondlife_app_buyer/features/checkout/domain/checkout_models.dart';
import 'package:secondlife_app_buyer/features/checkout/presentation/checkout_providers.dart';
import 'package:secondlife_app_buyer/features/profile/presentation/screens/buyer_profile_screen.dart';
import 'package:secondlife_app_buyer/features/profile/presentation/widgets/edit_buyer_profile_sheet.dart';
import 'package:secondlife_app_buyer/features/profile/presentation/widgets/saved_addresses_sheet.dart';
import 'package:secondlife_app_buyer/features/wallet/domain/wallet_models.dart';
import 'package:secondlife_app_buyer/features/wallet/presentation/wallet_providers.dart';
import 'package:secondlife_app_buyer/core/network/api_client.dart';

class _SignedInBuyerAuthNotifier extends AuthNotifier {
  @override
  AuthState build() => AuthState(
    status: AuthStatus.authenticated,
    user: UserModel(
      id: 'buyer-1',
      email: 'buyer@secondlife.vn',
      fullName: 'Nguyễn Minh Quân',
      phone: '0901234567',
      accountStatus: 'ACTIVE',
      emailVerified: false,
      roles: ['BUYER'],
      permissions: const [],
    ),
  );
}

class _StubWalletNotifier extends SellerWalletNotifier {
  @override
  SellerWalletState build() => SellerWalletState(
    isLoading: false,
    wallet: SellerWalletModel(
      id: 'w-1',
      userId: 'buyer-1',
      balance: 1500000,
      updatedAt: DateTime(2026, 11, 28),
    ),
  );
}

class _FakeAddressRepo extends CheckoutRepository {
  _FakeAddressRepo() : super(ApiClient());

  @override
  Future<List<({String id, DeliveryAddressModel address, bool isDefault})>>
  getDeliveryAddresses() async => [
    (
      id: 'addr-1',
      address: DeliveryAddressModel(
        name: 'Nguyễn Minh Quân',
        phone: '0901234567',
        address: '123 Lê Lợi, Quận 1, TP. Hồ Chí Minh',
        latitude: 10.7769,
        longitude: 106.7009,
      ),
      isDefault: true,
    ),
  ];
}

void main() {
  group('Buyer Feature Parity Tests (MFP-01..MFP-05, MFP-10)', () {
    testWidgets('BuyerProfileScreen shows edit profile, address book and unverified email action at 360x800 & 390x844', (
      tester,
    ) async {
      const sizes = [Size(360, 800), Size(390, 844)];
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      for (final size in sizes) {
        tester.view.physicalSize = size;
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              authNotifierProvider.overrideWith(_SignedInBuyerAuthNotifier.new),
              sellerWalletNotifierProvider.overrideWith(_StubWalletNotifier.new),
            ],
            child: const MaterialApp(home: BuyerProfileScreen()),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Sổ địa chỉ nhận hàng'), findsOneWidget);
        expect(find.text('Xác thực địa chỉ email'), findsOneWidget);
        expect(find.text('Chưa xác thực Email'), findsOneWidget);
        expect(tester.takeException(), isNull, reason: 'Profile @ $size');
      }
    });

    testWidgets('EditBuyerProfileSheet & SavedAddressesSheet render cleanly at 360x800 & 390x844', (
      tester,
    ) async {
      final user = UserModel(
        id: 'buyer-1',
        email: 'buyer@secondlife.vn',
        fullName: 'Nguyễn Minh Quân',
        phone: '0901234567',
        accountStatus: 'ACTIVE',
        emailVerified: true,
        roles: ['BUYER'],
        permissions: const [],
      );
      const sizes = [Size(360, 800), Size(390, 844)];
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      for (final size in sizes) {
        tester.view.physicalSize = size;
        await tester.pumpWidget(
          ProviderScope(
            key: UniqueKey(),
            overrides: [
              authNotifierProvider.overrideWith(_SignedInBuyerAuthNotifier.new),
            ],
            child: MaterialApp(
              home: Scaffold(body: EditBuyerProfileSheet(user: user)),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Chỉnh Sửa Hồ Sơ Cá Nhân'), findsOneWidget);
        expect(tester.takeException(), isNull, reason: 'EditProfile @ $size');

        await tester.pumpWidget(
          ProviderScope(
            key: UniqueKey(),
            overrides: [
              checkoutRepositoryProvider.overrideWithValue(_FakeAddressRepo()),
            ],
            child: const MaterialApp(
              home: Scaffold(body: SavedAddressesSheet()),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Sổ Địa Chỉ Nhận Hàng'), findsOneWidget);
        expect(find.text('Mặc định'), findsOneWidget);
        expect(tester.takeException(), isNull, reason: 'Addresses @ $size');
      }
    });
  });
}
