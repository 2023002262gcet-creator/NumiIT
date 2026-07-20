import 'dart:async';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../services/dio_client.dart';

final backendStatusProvider = StreamProvider<bool>((ref) async* {
  final dio = ref.watch(dioClientProvider).dio;
  
  Future<bool> checkStatus() async {
    try {
      final response = await dio.get(
        '/health', 
        options: Options(
          sendTimeout: const Duration(seconds: 30),
          receiveTimeout: const Duration(seconds: 30),
        ),
      );
      return response.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  // Initial check immediately
  yield await checkStatus();

  // Poll every 10 seconds
  await for (final _ in Stream.periodic(const Duration(seconds: 10))) {
    yield await checkStatus();
  }
});
