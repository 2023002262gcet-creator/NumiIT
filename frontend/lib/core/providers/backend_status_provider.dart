import 'dart:async';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../services/dio_client.dart';

final backendStatusProvider = StreamProvider<bool>((ref) async* {
  // Re-create the checker automatically whenever the active backend URL changes.
  final baseUrl = ref.watch(activeBaseUrlProvider);
  final cleanBase = baseUrl.endsWith('/')
      ? baseUrl.substring(0, baseUrl.length - 1)
      : baseUrl;

  // Use a dedicated lightweight Dio client (no JWT interceptor, fast timeouts)
  // so cold app reopen checks resolve quickly and never get stuck on a 90s timeout.
  final healthDio = Dio(
    BaseOptions(
      baseUrl: cleanBase,
      connectTimeout: const Duration(seconds: 6),
      sendTimeout: const Duration(seconds: 6),
      receiveTimeout: const Duration(seconds: 6),
    ),
  );
  bool disposed = false;
  ref.onDispose(() {
    disposed = true;
    healthDio.close();
  });

  Future<bool> checkStatus() async {
    try {
      final response = await healthDio.get('/health');
      return response.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  // Initial check immediately on launch (with one quick retry on transient cold-start blip).
  bool online = await checkStatus();
  if (!online && !disposed) {
    await Future<void>.delayed(const Duration(seconds: 2));
    if (!disposed) {
      online = await checkStatus();
    }
  }
  if (!disposed) yield online;

  // Poll every 10s when online, retry every 4s when offline so recovery is fast.
  while (!disposed) {
    await Future<void>.delayed(Duration(seconds: online ? 10 : 4));
    if (disposed) break;
    online = await checkStatus();
    if (!disposed) yield online;
  }
});
