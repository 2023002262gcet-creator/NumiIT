import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../providers/settings_provider.dart';

/// Default port the FastAPI backend runs on.
const int _defaultPort = 8000;

String getEffectiveBaseUrl() {
  // 1. Check if user configured a custom server URL in App Settings
  try {
    final custom = sharedPrefs.getString('custom_backend_url');
    if (custom != null) {
      final clean = custom.trim();
      // Purge any stale phone self-IP (.67) or dead railway cloud address
      if (clean.contains('10.78.108.67') || clean.contains('railway.app')) {
        sharedPrefs.remove('custom_backend_url');
      } else if (clean.isNotEmpty && (clean.startsWith('http://') || clean.startsWith('https://'))) {
        return clean.endsWith('/') ? clean.substring(0, clean.length - 1) : clean;
      }
    }
  } catch (_) {}

  // 2. Compile-time --dart-define override
  const envUrl = String.fromEnvironment('NUMIIT_API_BASE_URL');
  if (envUrl.isNotEmpty &&
      (envUrl.startsWith('http://') || envUrl.startsWith('https://'))) {
    // If envUrl is the broken .67, ignore it and fall back to the laptop IP
    if (!envUrl.contains('10.78.108.67')) {
      return envUrl;
    }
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

  // 4. Mobile / Physical Device default to local laptop Wi-Fi IP
  return 'http://10.78.108.10:$_defaultPort/api/v1';
}

import 'secure_storage_service.dart';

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
