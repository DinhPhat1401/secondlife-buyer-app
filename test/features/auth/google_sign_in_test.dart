import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:secondlife_app_buyer/core/config/app_config.dart';
import 'package:secondlife_app_buyer/core/network/api_client.dart';
import 'package:secondlife_app_buyer/core/network/error_handler.dart';
import 'package:secondlife_app_buyer/core/storage/secure_storage_service.dart';
import 'package:secondlife_app_buyer/features/auth/data/auth_repository.dart';
import 'package:secondlife_app_buyer/features/auth/data/google_auth_service.dart';
import 'package:secondlife_app_buyer/features/auth/domain/user_model.dart';
import 'package:secondlife_app_buyer/features/auth/presentation/auth_providers.dart';
import 'package:secondlife_app_buyer/features/auth/presentation/login_screen.dart';
import 'package:secondlife_app_buyer/features/auth/presentation/widgets/google_sign_in_button.dart';
import 'package:secondlife_app_buyer/features/policy/data/policy_repository.dart';
import 'package:secondlife_app_buyer/features/policy/domain/policy_models.dart';

class _FakeGoogleAuthService extends GoogleAuthService {
  GoogleSignInOutcome outcome;
  int signInCalls = 0;
  int signOutCalls = 0;

  _FakeGoogleAuthService({
    this.outcome = const GoogleSignInOutcome.success('fake-google-id-token'),
  });

  @override
  Future<GoogleSignInOutcome> signInAndGetIdToken() async {
    signInCalls++;
    return outcome;
  }

  @override
  Future<void> signOut() async {
    signOutCalls++;
  }
}

class _FakePolicyRepository extends PolicyRepository {
  PolicyVersionModel activePolicy;

  _FakePolicyRepository({required this.activePolicy})
    : super(client: ApiClient());

  @override
  Future<PolicyVersionModel> getCurrentPolicy({
    String type = 'TERMS_OF_SERVICE',
    String? audience,
    String language = 'vi',
    bool forceRefresh = false,
  }) async {
    return activePolicy;
  }
}

class _FakeAuthRepository extends AuthRepository {
  final List<Map<String, dynamic>> googleLoginCalls = [];
  AppException? googleLoginError;
  UserModel googleLoginUser;

  _FakeAuthRepository({
    required super.client,
    required super.storage,
    required super.googleAuthService,
    required this.googleLoginUser,
  });

  @override
  Future<UserModel?> getCurrentUser() async => null;

  @override
  Future<UserModel> loginWithGoogle({
    required String idToken,
    required bool acceptTerms,
    required String acceptedPolicyVersionId,
  }) async {
    googleLoginCalls.add({
      'idToken': idToken,
      'acceptTerms': acceptTerms,
      'acceptedPolicyVersionId': acceptedPolicyVersionId,
    });
    if (googleLoginError != null) {
      throw googleLoginError!;
    }
    return googleLoginUser;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final samplePolicy = PolicyVersionModel(
    id: 'policy-v1',
    policyType: 'TERMS_OF_SERVICE',
    title: 'Điều khoản sử dụng và Quy chế hoạt động SecondLife',
    version: '1.0.0',
    contentMarkdown: '# Điều khoản\nNội dung điều khoản.',
    contentHash: 'hash-v1',
    status: 'ACTIVE',
    requiresReacceptance: false,
  );

  final sampleUser = UserModel(
    id: 'user-google-1',
    email: 'buyer@gmail.com',
    fullName: 'Google Buyer',
    accountStatus: 'ACTIVE',
    emailVerified: true,
    roles: const ['BUYER'],
    permissions: const [],
  );

  group('AuthRepository Google Sign-In unit tests', () {
    late HttpServer server;
    late SecureStorageService storage;
    late ApiClient client;
    late _FakeGoogleAuthService fakeGoogleAuth;
    Map<String, dynamic>? capturedRequestBody;
    String? capturedPath;
    String? capturedMethod;

    setUp(() async {
      HttpOverrides.global = null;
      FlutterSecureStorage.setMockInitialValues({});
      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      await AppConfig.setCustomBaseUrl('http://127.0.0.1:${server.port}');
      storage = SecureStorageService();
      client = ApiClient(storageService: storage);
      fakeGoogleAuth = _FakeGoogleAuthService();
      capturedRequestBody = null;
      capturedPath = null;
      capturedMethod = null;

      server.listen((request) async {
        capturedPath = request.uri.path;
        capturedMethod = request.method;
        final bodyText = await utf8.decoder.bind(request).join();
        if (bodyText.isNotEmpty) {
          capturedRequestBody = jsonDecode(bodyText) as Map<String, dynamic>;
        }
        request.response.headers.contentType = ContentType.json;
        if (request.uri.path == '/api/auth/google') {
          request.response.statusCode = 200;
          request.response.write(
            jsonEncode({
              'success': true,
              'data': {
                'accessToken': 'sl-access-jwt',
                'refreshToken': 'sl-refresh-jwt',
                'id': 'user-google-1',
                'email': 'buyer@gmail.com',
                'fullName': 'Google Buyer',
                'roles': ['BUYER'],
              },
            }),
          );
        } else if (request.uri.path == '/api/auth/logout') {
          request.response.statusCode = 200;
          request.response.write(jsonEncode({'success': true}));
        } else {
          request.response.statusCode = 404;
          request.response.write(jsonEncode({'message': 'Not found'}));
        }
        await request.response.close();
      });
    });

    tearDown(() async {
      client.dispose();
      await server.close(force: true);
    });

    test(
      'loginWithGoogle sends exact payload to /api/auth/google and persists SecondLife JWTs & user',
      () async {
        final repo = AuthRepository(
          client: client,
          storage: storage,
          googleAuthService: fakeGoogleAuth,
        );

        final user = await repo.loginWithGoogle(
          idToken: 'google-id-token-123',
          acceptTerms: true,
          acceptedPolicyVersionId: 'policy-v1',
        );

        expect(capturedMethod, 'POST');
        expect(capturedPath, '/api/auth/google');
        expect(capturedRequestBody, {
          'idToken': 'google-id-token-123',
          'acceptTerms': true,
          'acceptedPolicyVersionId': 'policy-v1',
          'acceptanceSource': 'MOBILE_BUYER',
        });

        expect(user.id, 'user-google-1');
        expect(user.email, 'buyer@gmail.com');
        expect(user.fullName, 'Google Buyer');

        expect(await storage.getAccessToken(), 'sl-access-jwt');
        expect(await storage.getRefreshToken(), 'sl-refresh-jwt');
        final savedUser = await storage.getUser();
        expect(savedUser?['id'], 'user-google-1');
        expect(savedUser?['email'], 'buyer@gmail.com');
      },
    );

    test(
      'logout clears SecondLife session and calls googleAuthService.signOut()',
      () async {
        await storage.saveTokens(
          accessToken: 'sl-access-jwt',
          refreshToken: 'sl-refresh-jwt',
        );
        await storage.saveUser(sampleUser.toJson());

        final repo = AuthRepository(
          client: client,
          storage: storage,
          googleAuthService: fakeGoogleAuth,
        );

        await repo.logout();

        expect(await storage.getAccessToken(), isNull);
        expect(await storage.getRefreshToken(), isNull);
        expect(await storage.getUser(), isNull);
        expect(fakeGoogleAuth.signOutCalls, 1);
      },
    );
  });

  group('LoginScreen Google Sign-In widget tests', () {
    Widget buildTestApp({
      required _FakeGoogleAuthService fakeGoogleAuth,
      required _FakeAuthRepository fakeAuthRepo,
      required _FakePolicyRepository fakePolicyRepo,
    }) {
      final router = GoRouter(
        initialLocation: '/login',
        routes: [
          GoRoute(
            path: '/login',
            builder: (context, state) => const LoginScreen(),
          ),
          GoRoute(
            path: '/home',
            builder: (context, state) =>
                const Scaffold(body: Center(child: Text('HOME_SCREEN'))),
          ),
          GoRoute(
            path: '/terms-of-service',
            builder: (context, state) =>
                const Scaffold(body: Center(child: Text('TERMS_SCREEN'))),
          ),
        ],
      );

      return ProviderScope(
        overrides: [
          googleAuthServiceProvider.overrideWithValue(fakeGoogleAuth),
          authRepositoryProvider.overrideWithValue(fakeAuthRepo),
          policyRepositoryProvider.overrideWithValue(fakePolicyRepo),
        ],
        child: MaterialApp.router(routerConfig: router),
      );
    }

    setUp(() {
      FlutterSecureStorage.setMockInitialValues({});
    });

    testWidgets(
      'renders Google Sign-In button and cancel does not show error',
      (tester) async {
        final fakeGoogle = _FakeGoogleAuthService(
          outcome: const GoogleSignInOutcome.cancelled(),
        );
        final storage = SecureStorageService();
        final client = ApiClient(storageService: storage);
        addTearDown(client.dispose);

        final fakeAuthRepo = _FakeAuthRepository(
          client: client,
          storage: storage,
          googleAuthService: fakeGoogle,
          googleLoginUser: sampleUser,
        );
        final fakePolicyRepo = _FakePolicyRepository(
          activePolicy: samplePolicy,
        );

        await tester.pumpWidget(
          buildTestApp(
            fakeGoogleAuth: fakeGoogle,
            fakeAuthRepo: fakeAuthRepo,
            fakePolicyRepo: fakePolicyRepo,
          ),
        );
        await tester.pumpAndSettle();

        final googleButton = find.byType(GoogleSignInButton);
        expect(googleButton, findsOneWidget);
        expect(find.text('Tiếp tục với Google'), findsOneWidget);

        await tester.ensureVisible(googleButton);
        await tester.tap(googleButton);
        await tester.pumpAndSettle();

        expect(fakeGoogle.signInCalls, 1);
        expect(fakeAuthRepo.googleLoginCalls, isEmpty);
        expect(find.byType(SnackBar), findsNothing);
        expect(find.text('HOME_SCREEN'), findsNothing);
      },
    );

    testWidgets(
      'unchecked terms opens consent sheet with disabled confirm until checked, then submits and navigates to /home',
      (tester) async {
        final fakeGoogle = _FakeGoogleAuthService(
          outcome: const GoogleSignInOutcome.success('id-token-xyz'),
        );
        final storage = SecureStorageService();
        final client = ApiClient(storageService: storage);
        addTearDown(client.dispose);

        final fakeAuthRepo = _FakeAuthRepository(
          client: client,
          storage: storage,
          googleAuthService: fakeGoogle,
          googleLoginUser: sampleUser,
        );
        final fakePolicyRepo = _FakePolicyRepository(
          activePolicy: samplePolicy,
        );

        await tester.pumpWidget(
          buildTestApp(
            fakeGoogleAuth: fakeGoogle,
            fakeAuthRepo: fakeAuthRepo,
            fakePolicyRepo: fakePolicyRepo,
          ),
        );
        await tester.pumpAndSettle();

        final googleButton = find.byType(GoogleSignInButton);
        await tester.ensureVisible(googleButton);
        await tester.tap(googleButton);
        await tester.pumpAndSettle();

        // Consent bottom sheet should be visible
        final confirmButtonFinder = find.widgetWithText(
          ElevatedButton,
          'Xác nhận & Tiếp tục',
        );
        expect(confirmButtonFinder, findsOneWidget);
        expect(
          tester.widget<ElevatedButton>(confirmButtonFinder).onPressed,
          isNull,
        );

        // Tap the checkbox inside the modal bottom sheet (the last Checkbox in tree)
        final sheetCheckbox = find.byType(Checkbox).last;
        await tester.tap(sheetCheckbox);
        await tester.pumpAndSettle();

        expect(
          tester.widget<ElevatedButton>(confirmButtonFinder).onPressed,
          isNotNull,
        );

        await tester.tap(confirmButtonFinder);
        await tester.pumpAndSettle();

        expect(fakeAuthRepo.googleLoginCalls.length, 1);
        expect(fakeAuthRepo.googleLoginCalls.single, {
          'idToken': 'id-token-xyz',
          'acceptTerms': true,
          'acceptedPolicyVersionId': 'policy-v1',
        });
        expect(find.text('HOME_SCREEN'), findsOneWidget);
      },
    );

    testWidgets(
      '403 error displays SnackBar message and keeps user unauthenticated',
      (tester) async {
        final fakeGoogle = _FakeGoogleAuthService(
          outcome: const GoogleSignInOutcome.success('id-token-blocked'),
        );
        final storage = SecureStorageService();
        final client = ApiClient(storageService: storage);
        addTearDown(client.dispose);

        final fakeAuthRepo = _FakeAuthRepository(
          client: client,
          storage: storage,
          googleAuthService: fakeGoogle,
          googleLoginUser: sampleUser,
        )..googleLoginError = AppException(
          message: 'Tài khoản của bạn đã bị khóa.',
          statusCode: 403,
        );
        final fakePolicyRepo = _FakePolicyRepository(
          activePolicy: samplePolicy,
        );

        await tester.pumpWidget(
          buildTestApp(
            fakeGoogleAuth: fakeGoogle,
            fakeAuthRepo: fakeAuthRepo,
            fakePolicyRepo: fakePolicyRepo,
          ),
        );
        await tester.pumpAndSettle();

        // Pre-check terms on LoginScreen to skip consent sheet
        final termsCheckbox = find.byType(Checkbox).first;
        await tester.ensureVisible(termsCheckbox);
        await tester.tap(termsCheckbox);
        await tester.pumpAndSettle();

        final googleButton = find.byType(GoogleSignInButton);
        await tester.ensureVisible(googleButton);
        await tester.tap(googleButton);
        await tester.pumpAndSettle();

        expect(find.text('Tài khoản của bạn đã bị khóa.'), findsOneWidget);
        expect(find.text('HOME_SCREEN'), findsNothing);
      },
    );
  });
}
