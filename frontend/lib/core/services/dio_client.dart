import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/settings_provider.dart';
import 'secure_storage_service.dart';

/// Default port the FastAPI backend runs on.
const int _defaultPort = 8000;
const String _defaultProductionBaseUrl = 'http://164.68.105.228:$_defaultPort/api/v1';

String getEffectiveBaseUrl() {
  // Use the server URL configured in App Settings when available.
  try {
    final custom = sharedPrefs.getString('custom_backend_url');
    if (custom != null) {
      final clean = custom.trim();
      if (clean.isNotEmpty && (clean.startsWith('http://') || clean.startsWith('https://'))) {
        return clean.endsWith('/') ? clean.substring(0, clean.length - 1) : clean;
      }
    }
  } catch (_) {}

  // Compile-time --dart-define override (defaults to production Contabo backend).
  const envUrl = String.fromEnvironment(
    'NUMIIT_API_BASE_URL',
    defaultValue: _defaultProductionBaseUrl,
  );
  if (envUrl.isNotEmpty &&
      (envUrl.startsWith('http://') || envUrl.startsWith('https://'))) {
    return envUrl.endsWith('/') ? envUrl.substring(0, envUrl.length - 1) : envUrl;
  }

  // 3. Web browser environment
  if (kIsWeb) {
    const apiPath = '/api/v1';
    if (kDebugMode) {
      if (Uri.base.host.endsWith('github.dev')) {
        final host = Uri.base.host.replaceFirst(RegExp(r'-\d+\.'), '-8000.');
        return '${Uri.base.scheme}://$host$apiPath';
      }
      return 'http://localhost:8000$apiPath';
    }
    final baseUri = Uri.base;
    final portPart = baseUri.hasPort ? ':${baseUri.port}' : '';
    final origin = '${baseUri.scheme}://${baseUri.host}$portPart';
    return '$origin$apiPath';
  }

  return _defaultProductionBaseUrl;
}

/// Returns true only when [url] targets the configured backend origin's
/// `/scans/files/` endpoint, preventing JWT leakage to foreign URLs.
bool isTrustedScanFileUrl(String url) {
  final target = Uri.tryParse(url);
  final base = Uri.tryParse(getEffectiveBaseUrl());
  if (target == null || base == null) return false;
  if (!target.hasScheme || !target.hasAuthority) return false;
  return target.scheme.toLowerCase() == base.scheme.toLowerCase() &&
      target.host.toLowerCase() == base.host.toLowerCase() &&
      target.port == base.port &&
      target.path.contains('/scans/files/');
}

class DioClient {
  DioClient({SecureStorageService? secureStorage})
      : _secureStorage = secureStorage ?? SecureStorageService() {
    final baseUrl = getEffectiveBaseUrl();
    _dio = Dio(
      BaseOptions(
        baseUrl: baseUrl.endsWith('/')
            ? baseUrl.substring(0, baseUrl.length - 1)
            : baseUrl,
        connectTimeout: const Duration(seconds: 90),
        receiveTimeout: const Duration(seconds: 90),
        sendTimeout: const Duration(seconds: 90),
      ),
    );

    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          // Attach JWT token from SecureStorageService if available.
          final token = await _secureStorage.getAuthToken();
          if (token != null && token.isNotEmpty) {
            options.headers['Authorization'] = 'Bearer $token';
          }
          if (kDebugMode) {
            print('API Request: ${options.method} ${options.uri}');
          }
          return handler.next(options);
        },
        onResponse: (response, handler) {
          if (kDebugMode) {
            print('API Response: ${response.statusCode} for ${response.requestOptions.uri}');
          }
          return handler.next(response);
        },
        onError: (DioException e, handler) {
          if (kDebugMode) {
            print('API Error: ${e.response?.statusCode} ${e.message} for ${e.requestOptions.uri}');
          }
          return handler.next(e);
        },
      ),
    );
  }

  final SecureStorageService _secureStorage;
  late final Dio _dio;

  Dio get dio => _dio;

  void setBaseUrl(String url) {
    final clean = url.endsWith('/') ? url.substring(0, url.length - 1) : url;
    _dio.options.baseUrl = clean;
  }
}

final activeBaseUrlProvider = StateProvider<String>((ref) {
  return getEffectiveBaseUrl();
});

final dioClientProvider = Provider<DioClient>((ref) {
  final secureStorage = ref.watch(secureStorageProvider);
  return DioClient(secureStorage: secureStorage);
});
