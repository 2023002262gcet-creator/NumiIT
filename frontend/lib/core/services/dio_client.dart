import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

String getEffectiveBaseUrl() {
  const envUrl = String.fromEnvironment(
    'NUMIIT_API_BASE_URL',
    defaultValue: '/api/v1',
  );

  if (envUrl.startsWith('http://') || envUrl.startsWith('https://')) {
    return envUrl;
  }

  if (kIsWeb) {
    final baseUri = Uri.base;
    final portPart = baseUri.hasPort ? ':${baseUri.port}' : '';
    final origin = '${baseUri.scheme}://${baseUri.host}$portPart';
    final path = envUrl.startsWith('/') ? envUrl : '/$envUrl';
    return '$origin$path';
  } else {
    // If run on mobile/desktop, we default to localhost backend.
    // Note: For Android emulators, 10.0.2.2 is mapped to host's localhost.
    // However, the developer can pass --dart-define=NUMIIT_API_BASE_URL=http://10.0.2.2:8000/api/v1
    // if running on emulator.
    return 'http://127.0.0.1:8000/api/v1';
  }
}

class DioClient {
  DioClient() {
    final baseUrl = getEffectiveBaseUrl();
    _dio = Dio(
      BaseOptions(
        baseUrl: baseUrl.endsWith('/')
            ? baseUrl.substring(0, baseUrl.length - 1)
            : baseUrl,
        connectTimeout: const Duration(seconds: 15),
        receiveTimeout: const Duration(seconds: 15),
      ),
    );

    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          final prefs = await SharedPreferences.getInstance();
          final token = prefs.getString('auth_token');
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

  late final Dio _dio;

  Dio get dio => _dio;
}

final dioClientProvider = Provider<DioClient>((ref) => DioClient());
