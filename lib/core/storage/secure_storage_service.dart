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

  Future<void> clearDeliveryAddress(String userId) async {
    await _storage.delete(key: '$_deliveryAddressKeyPrefix$userId');
  }

  String _chatLastReadKey(String roomId, String userId) =>
      'chat_room_last_read_${roomId}_$userId';

  Future<void> saveChatRoomLastRead({
    required String roomId,
    required String userId,
    required DateTime readAt,
  }) async {
    await _storage.write(
      key: _chatLastReadKey(roomId, userId),
      value: readAt.toUtc().toIso8601String(),
    );
  }

  Future<DateTime?> getChatRoomLastRead({
    required String roomId,
    required String userId,
  }) async {
    final raw = await _storage.read(key: _chatLastReadKey(roomId, userId));
    if (raw == null || raw.isEmpty) return null;
    return DateTime.tryParse(raw)?.toUtc();
  }

  Future<Map<String, DateTime>> getChatRoomLastReadMap({
    required Iterable<String> roomIds,
    required String userId,
  }) async {
    final result = <String, DateTime>{};
    for (final roomId in roomIds) {
      if (roomId.isEmpty) continue;
      final dt = await getChatRoomLastRead(roomId: roomId, userId: userId);
      if (dt != null) {
        result[roomId] = dt;
      }
    }
    return result;
  }

  Future<void> clearAuth() async {
    await _storage.delete(key: _accessTokenKey);
    await _storage.delete(key: _refreshTokenKey);
    await _storage.delete(key: _userProfileKey);
  }
}
