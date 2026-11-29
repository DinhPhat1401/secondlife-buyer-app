import 'dart:convert';
import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:secondlife_app_buyer/core/config/app_config.dart';
import 'package:secondlife_app_buyer/core/network/api_client.dart';
import 'package:secondlife_app_buyer/core/network/error_handler.dart';
import 'package:secondlife_app_buyer/core/storage/secure_storage_service.dart';
import 'package:secondlife_app_buyer/features/policy/data/policy_repository.dart';
import 'package:secondlife_app_buyer/features/policy/domain/policy_models.dart';
import 'package:secondlife_app_buyer/features/policy/presentation/policy_reacceptance_dialog.dart';

class _FakePolicyRepository extends PolicyRepository {
  PendingPoliciesModel pendingResponse;
  final Map<String, PolicyVersionModel> versionsById;
  bool throwOnPending = false;
  bool throwOnVersion = false;
  bool throw409OnAccept = false;
  PendingPoliciesModel? after409PendingResponse;
  final List<Map<String, String>> acceptCalls = [];

  _FakePolicyRepository({
    required this.pendingResponse,
    required this.versionsById,
  }) : super(client: ApiClient());

  @override
  Future<PendingPoliciesModel> getPendingPolicies() async {
    if (throwOnPending) {
      throw AppException(
        message: 'Không thể kết nối đến máy chủ. Vui lòng kiểm tra mạng.',
      );
    }
    return pendingResponse;
  }

  @override
  Future<PolicyVersionModel> getPolicyVersion(String versionId) async {
    if (throwOnVersion) {
      throw AppException(
        message: 'Không thể tải nội dung điều khoản khi ngoại tuyến.',
      );
    }
    final found = versionsById[versionId];
    if (found == null) {
      throw AppException(message: 'Không tìm thấy phiên bản $versionId');
    }
    return found;
  }

  @override
  Future<PolicyAcceptanceStatusModel> acceptPolicy({
    required String policyVersionId,
    String source = 'MOBILE_BUYER',
    String context = 'POLICY_UPDATE',
    String locale = 'vi',
  }) async {
    acceptCalls.add({
      'policyVersionId': policyVersionId,
      'source': source,
      'context': context,
      'locale': locale,
    });
    if (throw409OnAccept) {
      throw409OnAccept = false;
      if (after409PendingResponse != null) {
        pendingResponse = after409PendingResponse!;
      }
      throw AppException(
        message: 'Policy version is no longer active',
        statusCode: 409,
        errorCode: 'POLICY_VERSION_SUPERSEDED',
      );
    }
    final remaining = pendingResponse.pendingPolicies
        .where((p) => p.activePolicyVersionId != policyVersionId)
        .toList();
    pendingResponse = PendingPoliciesModel(
      hasPendingMandatory: remaining.isNotEmpty,
      pendingCount: remaining.length,
      pendingPolicies: remaining,
      allApplicablePolicies: pendingResponse.allApplicablePolicies,
    );
    return PolicyAcceptanceStatusModel(
      policyType: 'TERMS_OF_SERVICE',
      activePolicyVersionId: policyVersionId,
      activeVersion: '2.0.0',
      activeTitle: 'Điều khoản sử dụng SecondLife',
      requiresAcceptance: false,
      acceptedCurrentVersion: true,
      acceptedAt: DateTime(2026, 11, 28, 12, 0),
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final tosPending = PolicyAcceptanceStatusModel(
    policyType: 'TERMS_OF_SERVICE',
    audience: 'ALL_USERS',
    language: 'vi',
    activePolicyVersionId: 'ver-tos-2',
    activeVersion: '2.0.0',
    activeTitle: 'Điều khoản sử dụng chung SecondLife',
    changeSummary: 'Cập nhật quy định thanh toán Escrow 48 giờ.',
    mandatoryAcceptance: true,
    requiresReacceptance: true,
    requiresAcceptance: true,
    acceptedCurrentVersion: false,
    publishedAt: DateTime(2026, 11, 28),
    effectiveAt: DateTime(2026, 11, 28),
  );

  final buyerPending = PolicyAcceptanceStatusModel(
    policyType: 'BUYER_TERMS',
    audience: 'BUYER',
    language: 'vi',
    activePolicyVersionId: 'ver-buyer-1',
    activeVersion: '1.1.0',
    activeTitle: 'Điều khoản dành riêng cho Người mua',
    changeSummary: 'Bổ sung chính sách đổi trả khi kiểm định không đạt.',
    mandatoryAcceptance: true,
    requiresReacceptance: true,
    requiresAcceptance: true,
    acceptedCurrentVersion: false,
    publishedAt: DateTime(2026, 11, 28),
    effectiveAt: DateTime(2026, 11, 28),
  );

  final tosVersion2 = PolicyVersionModel(
    id: 'ver-tos-2',
    policyType: 'TERMS_OF_SERVICE',
    audience: 'ALL_USERS',
    language: 'vi',
    title: 'Điều khoản sử dụng chung SecondLife',
    version: '2.0.0',
    changeSummary: 'Cập nhật quy định thanh toán Escrow 48 giờ.',
    contentMarkdown: '''
# ĐIỀU KHOẢN SỬ DỤNG CHUNG

## ĐIỀU 1. QUY ĐỊNH ESCROW

Tiền thanh toán được giữ an toàn trong **48 giờ** sau khi nhận hàng.
''',
    contentHash: 'hash-tos-2',
    status: 'ACTIVE',
    mandatoryAcceptance: true,
    requiresReacceptance: true,
    publishedAt: DateTime(2026, 11, 28),
    effectiveAt: DateTime(2026, 11, 28),
  );

  final tosVersion3 = PolicyVersionModel(
    id: 'ver-tos-3',
    policyType: 'TERMS_OF_SERVICE',
    audience: 'ALL_USERS',
    language: 'vi',
    title: 'Điều khoản sử dụng chung SecondLife',
    version: '3.0.0',
    changeSummary: 'Phiên bản mới nhất thay thế bản 2.0.0.',
    contentMarkdown: '## ĐIỀU 1. BẢN 3.0.0\n\nNội dung bản 3.0.0.',
    contentHash: 'hash-tos-3',
    status: 'ACTIVE',
    mandatoryAcceptance: true,
    requiresReacceptance: true,
    publishedAt: DateTime(2026, 11, 28),
    effectiveAt: DateTime(2026, 11, 28),
  );

  final buyerVersion1 = PolicyVersionModel(
    id: 'ver-buyer-1',
    policyType: 'BUYER_TERMS',
    audience: 'BUYER',
    language: 'vi',
    title: 'Điều khoản dành riêng cho Người mua',
    version: '1.1.0',
    changeSummary: 'Bổ sung chính sách đổi trả khi kiểm định không đạt.',
    contentMarkdown: '''
# ĐIỀU KHOẢN NGƯỜI MUA

## ĐIỀU 1. QUYỀN LỢI KIỂM ĐỊNH

Người mua có quyền từ chối nhận hàng nếu biên bản kiểm định không khớp mô tả.
''',
    contentHash: 'hash-buyer-1',
    status: 'ACTIVE',
    mandatoryAcceptance: true,
    requiresReacceptance: true,
    publishedAt: DateTime(2026, 11, 28),
    effectiveAt: DateTime(2026, 11, 28),
  );

  group('PendingPoliciesModel & 428 handling', () {
    test('PendingPoliciesModel parses pending and allApplicablePolicies cleanly', () {
      final parsed = PendingPoliciesModel.fromJson({
        'hasPendingMandatory': true,
        'pendingCount': 2,
        'pendingPolicies': [
          {
            'policyType': 'TERMS_OF_SERVICE',
            'audience': 'ALL_USERS',
            'language': 'vi',
            'activePolicyVersionId': 'ver-1',
            'activeVersion': '2.0.0',
            'activeTitle': 'Điều khoản chung',
            'changeSummary': 'Cập nhật mới',
            'mandatoryAcceptance': true,
            'requiresReacceptance': true,
            'requiresAcceptance': true,
            'acceptedCurrentVersion': false,
          },
          {
            'policyType': 'BUYER_TERMS',
            'audience': 'BUYER',
            'language': 'vi',
            'activePolicyVersionId': 'ver-2',
            'activeVersion': '1.0.0',
            'activeTitle': 'Điều khoản Người mua',
            'mandatoryAcceptance': true,
            'requiresReacceptance': true,
            'requiresAcceptance': true,
            'acceptedCurrentVersion': false,
          },
        ],
        'allApplicablePolicies': [
          {
            'policyType': 'TERMS_OF_SERVICE',
            'audience': 'ALL_USERS',
            'activePolicyVersionId': 'ver-1',
            'activeVersion': '2.0.0',
            'activeTitle': 'Điều khoản chung',
            'requiresAcceptance': true,
            'acceptedCurrentVersion': false,
          },
        ],
      });

      expect(parsed.hasPendingMandatory, isTrue);
      expect(parsed.pendingCount, 2);
      expect(parsed.pendingPolicies.length, 2);
      expect(parsed.pendingPolicies[0].changeSummary, 'Cập nhật mới');
      expect(parsed.pendingPolicies[1].audience, 'BUYER');
      expect(parsed.allApplicablePolicies.length, 1);
    });

    test('AppException.fromDio handles HTTP 428 POLICY_ACCEPTANCE_REQUIRED cleanly', () {
      final reqOptions = RequestOptions(path: '/api/v1/orders');
      final dioError = DioException(
        requestOptions: reqOptions,
        response: Response(
          requestOptions: reqOptions,
          statusCode: 428,
          data: {
            'success': false,
            'code': 'POLICY_ACCEPTANCE_REQUIRED',
            'message': 'Bạn cần đọc và đồng ý điều khoản mới.',
          },
        ),
        type: DioExceptionType.badResponse,
      );

      final appEx = AppException.fromDio(dioError);
      expect(appEx.statusCode, 428);
      expect(appEx.errorCode, 'POLICY_ACCEPTANCE_REQUIRED');
      expect(appEx.message, 'Bạn cần đọc và đồng ý điều khoản mới.');
    });

    test('ApiClient emits onPolicyAcceptanceRequired on HTTP 428', () async {
      HttpOverrides.global = null;
      FlutterSecureStorage.setMockInitialValues({});
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => server.close(force: true));

      await AppConfig.setCustomBaseUrl('http://127.0.0.1:${server.port}');
      final storage = SecureStorageService();
      await storage.saveTokens(accessToken: 'token', refreshToken: 'refresh');
      final client = ApiClient(storageService: storage);
      addTearDown(client.dispose);

      server.listen((req) async {
        req.response.statusCode = 428;
        req.response.headers.contentType = ContentType.json;
        req.response.write(
          jsonEncode({
            'success': false,
            'code': 'POLICY_ACCEPTANCE_REQUIRED',
            'message': 'Cần đồng ý điều khoản mới.',
          }),
        );
        await req.response.close();
      });

      var eventCount = 0;
      final sub = client.onPolicyAcceptanceRequired.listen((_) => eventCount++);
      addTearDown(sub.cancel);

      await expectLater(
        client.get('/api/v1/orders'),
        throwsA(
          isA<AppException>()
              .having((e) => e.statusCode, 'statusCode', 428)
              .having(
                (e) => e.errorCode,
                'errorCode',
                'POLICY_ACCEPTANCE_REQUIRED',
              ),
        ),
      );

      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(eventCount, 1);
    });
  });

  group('PolicyConsentNotifier unit tests', () {
    test('checkPendingConsent and acceptPendingPolicy refresh pending list', () async {
      final fakeRepo = _FakePolicyRepository(
        pendingResponse: PendingPoliciesModel(
          hasPendingMandatory: true,
          pendingCount: 2,
          pendingPolicies: [tosPending, buyerPending],
          allApplicablePolicies: [tosPending, buyerPending],
        ),
        versionsById: {
          'ver-tos-2': tosVersion2,
          'ver-buyer-1': buyerVersion1,
        },
      );

      final container = ProviderContainer(
        overrides: [policyRepositoryProvider.overrideWithValue(fakeRepo)],
      );
      addTearDown(container.dispose);

      await container
          .read(policyConsentNotifierProvider.notifier)
          .checkPendingConsent();

      var state = container.read(policyConsentNotifierProvider);
      expect(state.pendingPolicies.length, 2);
      expect(state.offlineBlocked, isFalse);

      final ok = await container
          .read(policyConsentNotifierProvider.notifier)
          .acceptPendingPolicy('ver-tos-2');
      expect(ok, isTrue);
      expect(fakeRepo.acceptCalls.single['source'], 'MOBILE_BUYER');
      expect(fakeRepo.acceptCalls.single['context'], 'POLICY_UPDATE');
      expect(fakeRepo.acceptCalls.single['locale'], 'vi');

      state = container.read(policyConsentNotifierProvider);
      expect(state.pendingPolicies.length, 1);
      expect(state.pendingPolicies.first.activePolicyVersionId, 'ver-buyer-1');

      container.read(policyConsentNotifierProvider.notifier).reset();
      state = container.read(policyConsentNotifierProvider);
      expect(state.pendingPolicies, isEmpty);
      expect(state.offlineBlocked, isFalse);
    });

    test('checkPendingConsent sets offlineBlocked on network error (no bypass)', () async {
      final fakeRepo = _FakePolicyRepository(
        pendingResponse: const PendingPoliciesModel(
          hasPendingMandatory: false,
          pendingCount: 0,
          pendingPolicies: [],
          allApplicablePolicies: [],
        ),
        versionsById: {},
      )..throwOnPending = true;

      final container = ProviderContainer(
        overrides: [policyRepositoryProvider.overrideWithValue(fakeRepo)],
      );
      addTearDown(container.dispose);

      await container
          .read(policyConsentNotifierProvider.notifier)
          .checkPendingConsent();

      final state = container.read(policyConsentNotifierProvider);
      expect(state.offlineBlocked, isTrue);
      expect(state.requiresBlockingModal, isTrue);
      expect(state.errorMessage, isNotNull);
    });
  });

  group('PolicyReacceptanceDialog widget tests at 360x800', () {
    testWidgets(
      'starts unchecked, disables button until checked, displays changeSummary, advances 1/2 -> 2/2 without overflow',
      (tester) async {
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        final fakeRepo = _FakePolicyRepository(
          pendingResponse: PendingPoliciesModel(
            hasPendingMandatory: true,
            pendingCount: 2,
            pendingPolicies: [tosPending, buyerPending],
            allApplicablePolicies: [tosPending, buyerPending],
          ),
          versionsById: {
            'ver-tos-2': tosVersion2,
            'ver-buyer-1': buyerVersion1,
          },
        );

        final container = ProviderContainer(
          overrides: [policyRepositoryProvider.overrideWithValue(fakeRepo)],
        );
        addTearDown(container.dispose);

        await container
            .read(policyConsentNotifierProvider.notifier)
            .checkPendingConsent();

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: const MaterialApp(
              home: PolicyReacceptanceDialog(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Điều khoản 1/2'), findsOneWidget);
        expect(find.text('Phiên bản 2.0.0'), findsOneWidget);
        expect(find.text('Tất cả người dùng'), findsOneWidget);
        expect(find.text('Tóm tắt thay đổi'), findsOneWidget);
        expect(
          find.text('Cập nhật quy định thanh toán Escrow 48 giờ.'),
          findsOneWidget,
        );

        // Checkbox MUST start unchecked and button MUST be disabled
        final checkboxBefore = tester.widget<Checkbox>(find.byType(Checkbox));
        expect(checkboxBefore.value, isFalse);

        final acceptButtonFinder = find.widgetWithText(
          FilledButton,
          'Tôi đồng ý và tiếp tục',
        );
        expect(
          tester.widget<FilledButton>(acceptButtonFinder).onPressed,
          isNull,
        );

        // Tick checkbox -> button becomes enabled
        await tester.tap(find.byType(Checkbox));
        await tester.pump();
        expect(
          tester.widget<FilledButton>(acceptButtonFinder).onPressed,
          isNotNull,
        );

        // Submit first policy -> advances to 2/2 and resets checkbox to unchecked
        await tester.tap(acceptButtonFinder);
        await tester.pumpAndSettle();

        expect(find.text('Điều khoản 2/2'), findsOneWidget);
        expect(find.text('Phiên bản 1.1.0'), findsOneWidget);
        expect(find.text('Người mua'), findsOneWidget);
        expect(
          tester.widget<Checkbox>(find.byType(Checkbox)).value,
          isFalse,
        );
        expect(
          tester.widget<FilledButton>(acceptButtonFinder).onPressed,
          isNull,
        );
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'handles 409 Conflict by refreshing active version and unchecking checkbox',
      (tester) async {
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        final tos3Pending = PolicyAcceptanceStatusModel(
          policyType: 'TERMS_OF_SERVICE',
          audience: 'ALL_USERS',
          activePolicyVersionId: 'ver-tos-3',
          activeVersion: '3.0.0',
          activeTitle: 'Điều khoản sử dụng chung SecondLife',
          changeSummary: 'Phiên bản mới nhất thay thế bản 2.0.0.',
          requiresAcceptance: true,
          acceptedCurrentVersion: false,
        );

        final fakeRepo = _FakePolicyRepository(
          pendingResponse: PendingPoliciesModel(
            hasPendingMandatory: true,
            pendingCount: 1,
            pendingPolicies: [tosPending],
            allApplicablePolicies: [tosPending],
          ),
          versionsById: {
            'ver-tos-2': tosVersion2,
            'ver-tos-3': tosVersion3,
          },
        )
          ..throw409OnAccept = true
          ..after409PendingResponse = PendingPoliciesModel(
            hasPendingMandatory: true,
            pendingCount: 1,
            pendingPolicies: [tos3Pending],
            allApplicablePolicies: [tos3Pending],
          );

        final container = ProviderContainer(
          overrides: [policyRepositoryProvider.overrideWithValue(fakeRepo)],
        );
        addTearDown(container.dispose);

        await container
            .read(policyConsentNotifierProvider.notifier)
            .checkPendingConsent();

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: const MaterialApp(home: PolicyReacceptanceDialog()),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Phiên bản 2.0.0'), findsOneWidget);
        await tester.tap(find.byType(Checkbox));
        await tester.pump();
        await tester.tap(
          find.widgetWithText(FilledButton, 'Tôi đồng ý và tiếp tục'),
        );
        await tester.pumpAndSettle();

        // Reloaded version 3.0.0 and reset checkbox to false
        expect(find.text('Phiên bản 3.0.0'), findsOneWidget);
        expect(
          tester.widget<Checkbox>(find.byType(Checkbox)).value,
          isFalse,
        );
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'offline error state shows Retry and Logout without bypass or overflow at 360x800',
      (tester) async {
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        var loggedOut = false;
        final fakeRepo = _FakePolicyRepository(
          pendingResponse: const PendingPoliciesModel(
            hasPendingMandatory: false,
            pendingCount: 0,
            pendingPolicies: [],
            allApplicablePolicies: [],
          ),
          versionsById: {},
        )..throwOnPending = true;

        final container = ProviderContainer(
          overrides: [policyRepositoryProvider.overrideWithValue(fakeRepo)],
        );
        addTearDown(container.dispose);

        await container
            .read(policyConsentNotifierProvider.notifier)
            .checkPendingConsent();

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              home: PolicyReacceptanceDialog(
                onLogout: () async {
                  loggedOut = true;
                },
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Không thể tải điều khoản bắt buộc'), findsOneWidget);
        expect(find.text('Thử lại'), findsOneWidget);
        expect(find.text('Đăng xuất'), findsOneWidget);
        // No accept button / no bypass checkbox when offline
        expect(find.text('Tôi đồng ý và tiếp tục'), findsNothing);
        expect(find.byType(Checkbox), findsNothing);
        expect(tester.takeException(), isNull);

        // Tap Logout -> confirm dialog explains why and triggers logout
        await tester.tap(find.text('Đăng xuất'));
        await tester.pumpAndSettle();
        expect(find.text('Từ chối và đăng xuất?'), findsOneWidget);
        await tester.tap(find.widgetWithText(FilledButton, 'Đăng xuất'));
        await tester.pumpAndSettle();
        expect(loggedOut, isTrue);
      },
    );
  });
}
