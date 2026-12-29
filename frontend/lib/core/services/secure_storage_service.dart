import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SecureStorageService {
  SecureStorageService() {
    _storage = const FlutterSecureStorage(
      aOptions: AndroidOptions(encryptedSharedPreferences: true),
      iOptions: IOSOptions(accessibility: KeychainAccessibility.first_unlock),
    );
  }

  late final FlutterSecureStorage _storage;

  static const _keyToken = 'numiit_secure_token';
  static const _keyUserId = 'numiit_secure_user_id';
  static const _keyUserRole = 'numiit_secure_user_role';
  static const _keyUserMobile = 'numiit_secure_user_mobile';
  static const _keyUserEmail = 'numiit_secure_user_email';
  static const _keyUserName = 'numiit_secure_user_name';
  static const _keySsoProvider = 'numiit_secure_sso_provider';
  static const _keyLastActiveAt = 'numiit_last_active_at_ms';

  Future<void> saveToken(String token) async {
    try {
      await _storage.write(key: _keyToken, value: token);
    } catch (_) {}
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_keyToken, token);
      await prefs.setString('auth_token', token);
    } catch (_) {}
  }

  Future<void> saveSession({
    required String token,
    required int userId,
    required String role,
    String? email,
    String? mobile,
    String? name,
    String? ssoProvider,
  }) async {
    try {
      await _storage.write(key: _keyToken, value: token);
      await _storage.write(key: _keyUserId, value: userId.toString());
      await _storage.write(key: _keyUserRole, value: role);
      if (email != null) {
        await _storage.write(key: _keyUserEmail, value: email);
      }
      if (mobile != null) {
        await _storage.write(key: _keyUserMobile, value: mobile);
      }
      if (name != null) {
        await _storage.write(key: _keyUserName, value: name);
      }
      if (ssoProvider != null) {
        await _storage.write(key: _keySsoProvider, value: ssoProvider);
      }
    } catch (e) {
      if (kDebugMode) {
        print('SecureStorage write error, using fallback: $e');
      }
    }
    // Web & robust fallback
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_keyToken, token);
      await prefs.setString('auth_token', token);
      await prefs.setInt(_keyUserId, userId);
      await prefs.setString(_keyUserRole, role);
      if (email != null) await prefs.setString(_keyUserEmail, email);
      if (mobile != null) await prefs.setString(_keyUserMobile, mobile);
      if (name != null) await prefs.setString(_keyUserName, name);
      if (ssoProvider != null) await prefs.setString(_keySsoProvider, ssoProvider);
      await prefs.setInt(_keyLastActiveAt, DateTime.now().millisecondsSinceEpoch);
    } catch (_) {}
  }

  Future<void> saveLastActiveNow() async {
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_keyLastActiveAt, nowMs);
    } catch (_) {}
  }

  Future<DateTime?> getLastActiveAt() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final ms = prefs.getInt(_keyLastActiveAt);
      if (ms != null) return DateTime.fromMillisecondsSinceEpoch(ms);
    } catch (_) {}
    return null;
  }

  Future<String?> getAuthToken() async {
    try {
      final token = await _storage.read(key: _keyToken);
      if (token != null && token.isNotEmpty) return token;
    } catch (e) {
      if (kDebugMode) {
        print('SecureStorage read token error: $e');
      }
    }
    // Fallback check
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_keyToken) ?? prefs.getString('auth_token');
  }

  Future<int?> getUserId() async {
    try {
      final val = await _storage.read(key: _keyUserId);
      if (val != null) return int.tryParse(val);
    } catch (_) {}
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt(_keyUserId);
  }

  Future<String?> getUserRole() async {
    try {
      final val = await _storage.read(key: _keyUserRole);
      if (val != null) return val;
    } catch (_) {}
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_keyUserRole) ?? prefs.getString('auth_role');
  }

  Future<String?> getUserMobile() async {
    try {
      final val = await _storage.read(key: _keyUserMobile);
      if (val != null) return val;
    } catch (_) {}
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_keyUserMobile);
  }

  Future<String?> getUserEmail() async {
    try {
      final val = await _storage.read(key: _keyUserEmail);
      if (val != null) return val;
    } catch (_) {}
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_keyUserEmail) ?? prefs.getString('auth_email');
  }

  Future<String?> getUserName() async {
    try {
      final val = await _storage.read(key: _keyUserName);
      if (val != null && val.isNotEmpty) return val;
    } catch (_) {}
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_keyUserName) ?? prefs.getString('auth_name');
  }

  Future<String?> getSsoProvider() async {
    try {
      final val = await _storage.read(key: _keySsoProvider);
      if (val != null && val.isNotEmpty) return val;
    } catch (_) {}
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_keySsoProvider);
  }

  Future<void> clearSession() async {
    try {
      await _storage.deleteAll();
    } catch (e) {
      if (kDebugMode) {
        print('SecureStorage deleteAll error: $e');
      }
    }
    // Also clean SharedPreferences legacy keys
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_keyToken);
    await prefs.remove(_keyUserId);
    await prefs.remove(_keyUserRole);
    await prefs.remove(_keyUserMobile);
    await prefs.remove(_keyUserEmail);
    await prefs.remove(_keyUserName);
    await prefs.remove(_keySsoProvider);
    await prefs.remove(_keyLastActiveAt);
    await prefs.remove('auth_token');
    await prefs.remove('auth_is_authenticated');
    await prefs.remove('auth_email');
    await prefs.remove('auth_name');
    await prefs.remove('auth_role');
  }
}

final secureStorageProvider = Provider<SecureStorageService>((ref) {
  return SecureStorageService();
});
