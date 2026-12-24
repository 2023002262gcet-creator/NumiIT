import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'dio_client.dart';

class BackendHealth {
  const BackendHealth({required this.status});

  final String status;

  factory BackendHealth.fromJson(Map<String, dynamic> json) {
    return BackendHealth(status: json['status']?.toString() ?? 'unknown');
  }
}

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
    } catch (_) {
      return const BackendHealth(status: 'down');
    }
  }

  Future<Map<String, dynamic>> sendOtp(String mobileNumber) async {
    final response = await _client.dio.post(
      '/auth/otp/send',
      data: {'mobile_number': mobileNumber},
    );
    return response.data as Map<String, dynamic>;
  }

  Future<String> verifyOtp(String mobileNumber, String otp) async {
    final response = await _client.dio.post(
      '/auth/otp/verify',
      data: {
        'mobile_number': mobileNumber,
        'otp': otp,
      },
    );
    final data = response.data as Map<String, dynamic>;
    return data['verification_token'] as String;
  }

  Future<String> registerWithMobile({
    required String verificationToken,
    required String name,
    required String password,
    String? email,
  }) async {
    final response = await _client.dio.post(
      '/auth/register-mobile',
      data: {
        'verification_token': verificationToken,
        'name': name,
        'password': password,
        if (email != null && email.isNotEmpty) 'email': email,
      },
    );
    final data = response.data as Map<String, dynamic>;
    return data['access_token'] as String;
  }

  Future<String> loginWithMobile(String mobileNumber, String password) async {
    final response = await _client.dio.post(
      '/auth/login-mobile',
      data: {
        'mobile_number': mobileNumber,
        'password': password,
      },
    );
    final data = response.data as Map<String, dynamic>;
    return data['access_token'] as String;
  }

  Future<void> logout() async {
    try {
      await _client.dio.post('/auth/logout');
    } catch (_) {}
  }

  Future<Map<String, dynamic>> getAdminDiagnostics() async {
    final response = await _client.dio.get('/admin/diagnostics');
    return response.data as Map<String, dynamic>;
  }

  Future<String> login(String email, String password) async {
    final response = await _client.dio.post(
      '/auth/login',
      data: {
        'email': email,
        'password': password,
      },
    );
    final data = response.data as Map<String, dynamic>;
    return data['access_token'] as String;
  }

  Future<String> register(String name, String email, String password) async {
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
  }

  Future<String> loginWithGoogleSSO(String idToken) async {
    final response = await _client.dio.post(
      '/auth/sso/google',
      data: {
        'id_token': idToken,
      },
    );
    final data = response.data as Map<String, dynamic>;
    return data['access_token'] as String;
  }

  Future<Map<String, dynamic>> getCurrentUser([String? token]) async {
    final options = (token != null && token.isNotEmpty)
        ? Options(headers: {'Authorization': 'Bearer $token'})
        : null;
    final response = await _client.dio.get('/users/me', options: options);
    return response.data as Map<String, dynamic>;
  }

  Future<List<dynamic>> getAllUsers() async {
    final response = await _client.dio.get('/users');
    return response.data as List<dynamic>;
  }

  Future<Map<String, dynamic>> updateUserRole(int userId, String role) async {
    final response = await _client.dio.put(
      '/users/$userId/role',
      queryParameters: {
        'role': role,
      },
    );
    return response.data as Map<String, dynamic>;
  }

  Future<void> deleteUser(int userId) async {
    await _client.dio.delete('/users/$userId');
  }

  Future<List<dynamic>> getAllScansAdmin() async {
    final response = await _client.dio.get('/scans/all');
    return response.data as List<dynamic>;
  }

  Future<void> deleteScan(int scanId) async {
    await _client.dio.delete('/scans/$scanId');
  }

  /// Returns the API base URL (e.g. `http://localhost:8000/api/v1`).
  String get baseUrl => _client.dio.options.baseUrl;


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

  Future<Map<String, dynamic>> uploadPairedImages({
    required String obversePath,
    required String reversePath,
    List<int>? obverseBytes,
    List<int>? reverseBytes,
    String? obverseFileName,
    String? reverseFileName,
    bool useGenealogy = true,
  }) async {
    MultipartFile obverseFile;
    if (obverseBytes != null && obverseFileName != null) {
      obverseFile = MultipartFile.fromBytes(obverseBytes, filename: obverseFileName);
    } else {
      obverseFile = await MultipartFile.fromFile(obversePath);
    }

    MultipartFile reverseFile;
    if (reverseBytes != null && reverseFileName != null) {
      reverseFile = MultipartFile.fromBytes(reverseBytes, filename: reverseFileName);
    } else {
      reverseFile = await MultipartFile.fromFile(reversePath);
    }

    final formData = FormData.fromMap({
      'file': obverseFile,
      'reverse': reverseFile,
    });

    final response = await _client.dio.post(
      '/uploads',
      data: formData,
      queryParameters: {
        'mode': 'paired',
        'use_genealogy': useGenealogy,
      },
    );

    return response.data as Map<String, dynamic>;
  }

  Future<Map<String, double>> getThresholds() async {
    final response = await _client.dio.get('/settings/thresholds');
    final data = response.data as Map<String, dynamic>;
    return {
      'coin_threshold': (data['coin_threshold'] as num?)?.toDouble() ?? 0.30,
      'paired_threshold': (data['paired_threshold'] as num?)?.toDouble() ?? 0.30,
    };
  }

  Future<Map<String, double>> updateThresholds({
    double? coinThreshold,
    double? pairedThreshold,
  }) async {
    final body = <String, dynamic>{};
    if (coinThreshold != null) body['coin_threshold'] = coinThreshold;
    if (pairedThreshold != null) body['paired_threshold'] = pairedThreshold;
    final response = await _client.dio.put('/admin/thresholds', data: body);
    final data = response.data as Map<String, dynamic>;
    return {
      'coin_threshold': (data['coin_threshold'] as num?)?.toDouble() ?? 0.30,
      'paired_threshold': (data['paired_threshold'] as num?)?.toDouble() ?? 0.30,
    };
  }
}

final apiServiceProvider = Provider<ApiService>((ref) {
  final dioClient = ref.watch(dioClientProvider);
  return ApiService(dioClient);
});

final backendHealthProvider = FutureProvider<BackendHealth>((ref) async {
  return ref.watch(apiServiceProvider).getHealth();
});

final thresholdsProvider = FutureProvider<Map<String, double>>((ref) async {
  return ref.watch(apiServiceProvider).getThresholds();
});
