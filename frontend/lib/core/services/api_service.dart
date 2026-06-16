import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

const String _apiBaseUrl = String.fromEnvironment(
  'NUMIIT_API_BASE_URL',
  defaultValue: '/api/v1',
);

class BackendHealth {
  const BackendHealth({required this.status});

  final String status;

  factory BackendHealth.fromJson(Map<String, dynamic> json) {
    return BackendHealth(status: json['status']?.toString() ?? 'unknown');
  }
}

class ApiService {
  ApiService({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  Uri _uri(String path) {
    final base = _apiBaseUrl.endsWith('/')
        ? _apiBaseUrl.substring(0, _apiBaseUrl.length - 1)
        : _apiBaseUrl;
    return Uri.parse('$base$path');
  }

  Future<BackendHealth> getHealth() async {
    final response = await _client.get(_uri('/health'));

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception('Backend returned HTTP ${response.statusCode}');
    }

    final body = jsonDecode(response.body) as Map<String, dynamic>;
    return BackendHealth.fromJson(body);
  }
}

final apiServiceProvider = Provider<ApiService>((ref) => ApiService());

final backendHealthProvider = FutureProvider<BackendHealth>((ref) async {
  return ref.watch(apiServiceProvider).getHealth();
});
