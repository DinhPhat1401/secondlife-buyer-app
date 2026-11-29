import 'dart:convert';
import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:secondlife_app_buyer/core/config/app_config.dart';
import 'package:secondlife_app_buyer/core/network/api_client.dart';
import 'package:secondlife_app_buyer/core/network/error_handler.dart';
import 'package:secondlife_app_buyer/core/storage/secure_storage_service.dart';
import 'package:secondlife_app_buyer/features/auth/data/auth_repository.dart';
import 'package:secondlife_app_buyer/main.dart';

String _buildJwtWithExp(int expSeconds) {
  final header = base64Url.encode(utf8.encode('{"alg":"HS256","typ":"JWT"}'));
  final payload = base64Url.encode(utf8.encode('{"sub":"user-1","exp":$expSeconds}'));
  return '$header.$payload.signature';
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  // These tests use a local HTTP fixture rather than the widget HTTP stub.
  HttpOverrides.global = null;
  late HttpServer server;
  late SecureStorageService storage;
  late ApiClient client;
  var refreshStatus = 503;
  var profileStatus = 401;
  var refreshCallCount = 0;
  var protected401Count = 0;
  var acceptNewToken = false;

  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({});
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    await AppConfig.setCustomBaseUrl(
      'http://127.0.0.1:${server.port}',
    );
    storage = SecureStorageService();
    await storage.saveTokens(
      accessToken: 'old-token',
      refreshToken: 'refresh-token',
    );
    await storage.saveUser({
      'id': 'user-1',
      'email': 'user@example.com',
      'fullName': 'Saved user',
      'roles': ['BUYER'],
    });
    client = ApiClient(storageService: storage);
    refreshStatus = 503;
    profileStatus = 401;
    refreshCallCount = 0;
    protected401Count = 0;
    acceptNewToken = false;

    server.listen((request) async {
      request.response.headers.contentType = ContentType.json;
      if (request.uri.path == '/api/auth/refresh') {
        refreshCallCount++;
        request.response.statusCode = refreshStatus;
        if (refreshStatus == 200) {
          request.response.write(jsonEncode({
            'success': true,
            'data': {
              'accessToken': 'fresh-token-$refreshCallCount',
              'refreshToken': 'fresh-refresh-$refreshCallCount',
            },
          }));
        } else {
          request.response.write('{"message":"Unavailable"}');
        }
        await request.response.close();
        return;
      }

      final authHeader = request.headers.value('authorization');
      if (acceptNewToken && authHeader == 'Bearer fresh-token-1') {
        request.response.statusCode = 200;
        request.response.write(jsonEncode({
          'success': true,
          'data': {
            'id': 'user-1',
            'email': 'user@example.com',
            'fullName': 'Saved user',
            'roles': ['BUYER'],
          },
        }));
      } else {
        if (profileStatus == 401) protected401Count++;
        request.response.statusCode = profileStatus;
        request.response.write('{"message":"Unavailable"}');
      }
      await request.response.close();
    });
  });

  tearDown(() async {
    client.dispose();
    await server.close(force: true);
  });

  test('temporary refresh failure preserves tokens and cached user', () async {
    await expectLater(
      client.dio.get('/api/users/me'),
      throwsA(isA<DioException>()),
    );
    expect(await storage.getAccessToken(), 'old-token');
    expect(await storage.getRefreshToken(), 'refresh-token');
    expect((await storage.getUser())?['id'], 'user-1');
  });

  test('rejected refresh clears the persisted session', () async {
    refreshStatus = 401;
    await expectLater(
      client.dio.get('/api/users/me'),
      throwsA(isA<DioException>()),
    );
    expect(await storage.getAccessToken(), isNull);
    expect(await storage.getRefreshToken(), isNull);
    expect(await storage.getUser(), isNull);
  });

  test('concurrent 401s perform single-flight refresh and all succeed', () async {
    refreshStatus = 200;
    acceptNewToken = true;

    final results = await Future.wait([
      client.dio.get('/api/v1/users/me'),
      client.dio.get('/api/v1/inspection/my-buyer-orders'),
      client.dio.get('/api/v1/wallets/me'),
    ]);

    expect(results.every((r) => r.statusCode == 200), isTrue);
    expect(refreshCallCount, 1);
    expect(await storage.getAccessToken(), 'fresh-token-1');
    expect(await storage.getRefreshToken(), 'fresh-refresh-1');
  });

  test('expired JWT refreshes proactively before hitting protected API', () async {
    refreshStatus = 200;
    acceptNewToken = true;
    final expiredJwt = _buildJwtWithExp(
      DateTime.now().toUtc().subtract(const Duration(minutes: 5)).millisecondsSinceEpoch ~/ 1000,
    );
    await storage.saveTokens(
      accessToken: expiredJwt,
      refreshToken: 'refresh-token',
    );

    final res = await client.dio.get('/api/v1/users/me');
    expect(res.statusCode, 200);
    expect(refreshCallCount, 1);
    expect(protected401Count, 0);
  });

  test('persistent 401 after refresh clears session without deadlock', () async {
    refreshStatus = 200;
    acceptNewToken = false;
    var expiredEvents = 0;
    final sub = client.onSessionExpired.listen((_) => expiredEvents++);
    addTearDown(sub.cancel);

    await expectLater(
      client.dio.get('/api/v1/inspection/my-buyer-orders'),
      throwsA(isA<DioException>()),
    );
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(expiredEvents, greaterThanOrEqualTo(1));
    expect(await storage.getAccessToken(), isNull);
    expect(await storage.getRefreshToken(), isNull);
  });

  test('startup restores cached account while server is unavailable', () async {
    profileStatus = 503;
    final repository = AuthRepository(client: client, storage: storage);
    expect((await repository.getCurrentUser())?.id, 'user-1');
  });

  test('startup recovers session via refreshToken when accessToken is missing', () async {
    refreshStatus = 200;
    acceptNewToken = true;
    await storage.clearAuth();
    await storage.saveTokens(accessToken: '', refreshToken: 'refresh-token');
    final repository = AuthRepository(client: client, storage: storage);
    final user = await repository.getCurrentUser();
    expect(user?.id, 'user-1');
    expect(refreshCallCount, 1);
  });

  test('startup never restores an account after refresh is rejected', () async {
    refreshStatus = 401;
    final repository = AuthRepository(client: client, storage: storage);
    await expectLater(repository.getCurrentUser(), throwsException);
    expect(await storage.getUser(), isNull);
  });

  test('explicit logout removes persisted session even during outage', () async {
    final repository = AuthRepository(client: client, storage: storage);
    await repository.logout();
    expect(await repository.getCurrentUser(), isNull);
    expect(await storage.getRefreshToken(), isNull);
  });

  test('Riverpod retry policy never retries 401 or 403 auth errors', () {
    expect(
      buyerProviderRetryPolicy(0, AppException(message: 'Unauthorized', statusCode: 401)),
      isNull,
    );
    expect(
      buyerProviderRetryPolicy(0, AppException(message: 'Forbidden', statusCode: 403)),
      isNull,
    );
    expect(
      buyerProviderRetryPolicy(0, AppException(message: 'Server error', statusCode: 503)),
      isNotNull,
    );
    expect(
      buyerProviderRetryPolicy(2, AppException(message: 'Server error', statusCode: 503)),
      isNull,
    );
  });
}
