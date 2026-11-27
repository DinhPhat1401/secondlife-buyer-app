import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class SecureStorageService {
  static const _accessTokenKey = 'sl_access_token';
  static const _refreshTokenKey = 'sl_refresh_token';
  static const _userProfileKey = 'sl_user_profile';
  static const _deliveryAddressKeyPrefix = 'sl_buyer_delivery_address_';

  final FlutterSecureStorage _storage;

  SecureStorageService([FlutterSecureStorage? storage])
      : _storage = storage ??
            const FlutterSecureStorage(
              aOptions: AndroidOptions(resetOnError: true),
              iOptions: IOSOptions(accessibility: KeychainAccessibility.first_unlock),
            );

  Future<void> saveTokens({required String accessToken, String? refreshToken}) async {
    await _storage.write(key: _accessTokenKey, value: accessToken);
    if (refreshToken != null) {
      await _storage.write(key: _refreshTokenKey, value: refreshToken);
    }
  }

  Future<String?> getAccessToken() async {
    return await _storage.read(key: _accessTokenKey);
  }

  Future<String?> getRefreshToken() async {
    return await _storage.read(key: _refreshTokenKey);
  }

  Future<void> saveUser(Map<String, dynamic> user) async {
    await _storage.write(key: _userProfileKey, value: jsonEncode(user));
  }

  Future<Map<String, dynamic>?> getUser() async {
    final raw = await _storage.read(key: _userProfileKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      return jsonDecode(raw) as Map<String, dynamic>;
    } catch (_) {
      return null;
    }
  }

  Future<void> saveDeliveryAddress({
    required String userId,
    required Map<String, dynamic> address,
  }) async {
    await _storage.write(
      key: '$_deliveryAddressKeyPrefix$userId',
      value: jsonEncode(address),
    );
  }

  Future<Map<String, dynamic>?> getDeliveryAddress(String userId) async {
    final raw = await _storage.read(key: '$_deliveryAddressKeyPrefix$userId');
    if (raw == null || raw.isEmpty) return null;
    try {
      final address = jsonDecode(raw);
      return address is Map<String, dynamic>
          ? address
          : address is Map
          ? Map<String, dynamic>.from(address)
          : null;
    } catch (_) {
      return null;
    }
  }

  Future<void> clearAuth() async {
    await _storage.delete(key: _accessTokenKey);
    await _storage.delete(key: _refreshTokenKey);
    await _storage.delete(key: _userProfileKey);
  }
}
