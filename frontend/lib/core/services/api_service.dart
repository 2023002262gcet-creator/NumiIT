import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'dio_client.dart';

// ---------- Typed Auth Exception ----------
class AuthException implements Exception {
  const AuthException(this.message, {this.code});
  final String message;
  final int? code;

  @override
  String toString() => message;
}

// ---------- Backend Health ----------
class BackendHealth {
  const BackendHealth({required this.status});

  final String status;

  factory BackendHealth.fromJson(Map<String, dynamic> json) {
    return BackendHealth(status: json['status']?.toString() ?? 'unknown');
  }
}

// ---------- API Service ----------
class ApiService {
  ApiService(this._client);

  final DioClient _client;

  Future<BackendHealth> getHealth() async {
    try {
      final response = await _client.dio.get('/health');
      if (response.data is Map<String, dynamic>) {
        return BackendHealth.fromJson(response.data as Map<String, dynamic>);
      }
      return const BackendHealth(status: 'down');
    } catch (e) {
      return const BackendHealth(status: 'down');
    }
  }

  Future<String> login(String email, String password) async {
    try {
      final response = await _client.dio.post(
        '/auth/login',
        data: {
          'email': email,
          'password': password,
        },
      );
      final data = response.data as Map<String, dynamic>;
      return data['access_token'] as String;
    } on DioException catch (e) {
      final statusCode = e.response?.statusCode;
      final detail = _extractDetail(e);

      if (statusCode == 401) {
        throw AuthException('Incorrect email or password.', code: 401);
      } else if (statusCode == 404) {
        throw AuthException('No account found with this email.', code: 404);
      } else if (e.type == DioExceptionType.connectionTimeout ||
          e.type == DioExceptionType.receiveTimeout ||
          e.type == DioExceptionType.connectionError) {
        throw const AuthException(
          'Connection failed. Please check your internet and try again.',
          code: 0,
        );
      }
      throw AuthException(detail ?? 'Login failed. Please try again.', code: statusCode);
    }
  }

  Future<String> register(String name, String email, String password) async {
    try {
      final response = await _client.dio.post(
        '/auth/register',
        data: {
          'name': name,
          'email': email,
          'password': password,
        },
      );
      final data = response.data as Map<String, dynamic>;
      return data['access_token'] as String;
    } on DioException catch (e) {
      final statusCode = e.response?.statusCode;
      final detail = _extractDetail(e);

      if (statusCode == 400) {
        throw AuthException(
          detail ?? 'An account with this email already exists.',
          code: 400,
        );
      } else if (e.type == DioExceptionType.connectionTimeout ||
          e.type == DioExceptionType.receiveTimeout ||
          e.type == DioExceptionType.connectionError) {
        throw const AuthException(
          'Connection failed. Please check your internet and try again.',
          code: 0,
        );
      }
      throw AuthException(detail ?? 'Registration failed. Please try again.', code: statusCode);
    }
  }

  Future<Map<String, dynamic>> getCurrentUser() async {
    final response = await _client.dio.get('/users/me');
    return response.data as Map<String, dynamic>;
  }

  Future<void> resetPassword(String email, String newPassword) async {
    try {
      await _client.dio.post(
        '/auth/reset-password',
        data: {
          'email': email,
          'new_password': newPassword,
        },
      );
    } on DioException catch (e) {
      final statusCode = e.response?.statusCode;
      final detail = _extractDetail(e);

      if (statusCode == 404) {
        throw const AuthException('No account found with this email address.', code: 404);
      } else if (e.type == DioExceptionType.connectionTimeout ||
          e.type == DioExceptionType.receiveTimeout ||
          e.type == DioExceptionType.connectionError) {
        throw const AuthException(
          'Connection failed. Cannot reset password right now.',
          code: 0,
        );
      }
      throw AuthException(detail ?? 'Password reset failed.', code: statusCode);
    }
  }

  Future<Map<String, dynamic>> uploadImage({
    required String filePath,
    List<int>? bytes,
    String? fileName,
    String mode = 'coin',
  }) async {
    MultipartFile multipartFile;
    if (bytes != null && fileName != null) {
      multipartFile = MultipartFile.fromBytes(bytes, filename: fileName);
    } else {
      multipartFile = await MultipartFile.fromFile(filePath);
    }

    final formData = FormData.fromMap({
      'file': multipartFile,
    });

    final response = await _client.dio.post(
      '/uploads',
      data: formData,
      queryParameters: {'mode': mode},
    );

    return response.data as Map<String, dynamic>;
  }

  /// Extracts the `detail` string from a DioException response body.
  String? _extractDetail(DioException e) {
    try {
      final data = e.response?.data;
      if (data is Map<String, dynamic>) {
        return data['detail']?.toString();
      }
    } catch (_) {}
    return null;
  }
}

final apiServiceProvider = Provider<ApiService>((ref) {
  final dioClient = ref.watch(dioClientProvider);
  return ApiService(dioClient);
});

final backendHealthProvider = FutureProvider<BackendHealth>((ref) async {
  return ref.watch(apiServiceProvider).getHealth();
});
