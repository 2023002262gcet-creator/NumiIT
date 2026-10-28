import 'dart:ui';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:dio/dio.dart' as dio_lib;
import 'package:universal_io/io.dart';

import '../models/era_score.dart';
import '../models/scan_result.dart';
import '../models/detected_region.dart';
import '../services/api_service.dart';
import '../services/dio_client.dart';
import 'history_provider.dart';
import 'settings_provider.dart';

enum PairedStep { enhancing, embedding, disambiguating }

class PairedScanState {
  const PairedScanState({
    this.step = PairedStep.enhancing,
    this.isProcessing = false,
    this.isComplete = false,
    this.predictedKing,
    this.confidence = 0.0,
    this.topPredictions = const [],
    this.disambiguationApplied = false,
    this.disambiguationNote,
    this.dynastyContext,
    this.script = 'Brahmi',
    this.transliteration,
    this.translation,
    this.father,
    this.description,
    this.rules = const [],
    this.obverseUrl,
    this.reverseUrl,
    this.inferenceSeconds,
    this.error,
  });

  final PairedStep step;
  final bool isProcessing;
  final bool isComplete;
  final String? predictedKing;
  final double confidence;
  final List<EraScore> topPredictions;
  final bool disambiguationApplied;
  final String? disambiguationNote;
  final String? dynastyContext;
  final String script;
  final String? transliteration;
  final String? translation;
  final String? father;
  final String? description;
  final List<String> rules;
  final String? obverseUrl;
  final String? reverseUrl;
  final double? inferenceSeconds;
  final String? error;

  PairedScanState copyWith({
    PairedStep? step,
    bool? isProcessing,
    bool? isComplete,
    String? predictedKing,
    double? confidence,
    List<EraScore>? topPredictions,
    bool? disambiguationApplied,
    String? disambiguationNote,
    String? dynastyContext,
    String? script,
    String? transliteration,
    String? translation,
    String? father,
    String? description,
    List<String>? rules,
    String? obverseUrl,
    String? reverseUrl,
    double? inferenceSeconds,
    String? error,
  }) {
    return PairedScanState(
      step: step ?? this.step,
      isProcessing: isProcessing ?? this.isProcessing,
      isComplete: isComplete ?? this.isComplete,
      predictedKing: predictedKing ?? this.predictedKing,
      confidence: confidence ?? this.confidence,
      topPredictions: topPredictions ?? this.topPredictions,
      disambiguationApplied: disambiguationApplied ?? this.disambiguationApplied,
      disambiguationNote: disambiguationNote ?? this.disambiguationNote,
      dynastyContext: dynastyContext ?? this.dynastyContext,
      script: script ?? this.script,
      transliteration: transliteration ?? this.transliteration,
      translation: translation ?? this.translation,
      father: father ?? this.father,
      description: description ?? this.description,
      rules: rules ?? this.rules,
      obverseUrl: obverseUrl ?? this.obverseUrl,
      reverseUrl: reverseUrl ?? this.reverseUrl,
      inferenceSeconds: inferenceSeconds ?? this.inferenceSeconds,
      error: error,
    );
  }
}

class PairedScanNotifier extends Notifier<PairedScanState> {
  @override
  PairedScanState build() => const PairedScanState();

  String _resolveAbsoluteUrl(String path) {
    if (path.isEmpty) return path;
    if (path.startsWith('http://') || path.startsWith('https://')) {
      return path;
    }
    final baseUrl = getEffectiveBaseUrl();
    final uri = Uri.parse(baseUrl);
    final portPart = uri.hasPort ? ':${uri.port}' : '';
    final origin = '${uri.scheme}://${uri.host}$portPart';
    final cleanPath = path.startsWith('/') ? path : '/$path';
    String fullUrl = '$origin$cleanPath';
    if (fullUrl.contains('/scans/files/') && !fullUrl.contains('token=')) {
      try {
        final token = sharedPrefs.getString('numiit_secure_token') ?? sharedPrefs.getString('auth_token');
        if (token != null && token.isNotEmpty) {
          final sep = fullUrl.contains('?') ? '&' : '?';
          fullUrl = '$fullUrl${sep}token=$token';
        }
      } catch (_) {}
    }
    return fullUrl;
  }

  Future<ScanResult?> processPairedImages({
    required String obversePath,
    required String reversePath,
    bool useGenealogy = true,
  }) async {
    state = const PairedScanState(isProcessing: true, step: PairedStep.enhancing);
    final stopwatch = Stopwatch()..start();
    final apiService = ref.read(apiServiceProvider);

    try {
      List<int>? obvBytes;
      String? obvName;
      List<int>? revBytes;
      String? revName;

      if (kIsWeb) {
        if (obversePath.startsWith('blob:') || obversePath.startsWith('http')) {
          final res = await dio_lib.Dio().get<List<int>>(
            obversePath,
            options: dio_lib.Options(responseType: dio_lib.ResponseType.bytes),
          );
          obvBytes = res.data;
          obvName = 'obverse_${DateTime.now().millisecondsSinceEpoch}.jpg';
        }
        if (reversePath.startsWith('blob:') || reversePath.startsWith('http')) {
          final res = await dio_lib.Dio().get<List<int>>(
            reversePath,
            options: dio_lib.Options(responseType: dio_lib.ResponseType.bytes),
          );
          revBytes = res.data;
          revName = 'reverse_${DateTime.now().millisecondsSinceEpoch}.jpg';
        }
      } else {
        final obvFile = File(obversePath);
        if (await obvFile.exists()) {
          obvBytes = await obvFile.readAsBytes();
          obvName = obvFile.uri.pathSegments.last;
        }
        final revFile = File(reversePath);
        if (await revFile.exists()) {
          revBytes = await revFile.readAsBytes();
          revName = revFile.uri.pathSegments.last;
        }
      }

      state = state.copyWith(step: PairedStep.enhancing);

      // Advance steps dynamically in parallel with the network request
      final stepTicker = Stream.periodic(const Duration(milliseconds: 1200), (i) => i).listen((count) {
        if (count == 0) {
          state = state.copyWith(step: PairedStep.embedding);
        } else {
          state = state.copyWith(step: PairedStep.disambiguating);
        }
      });

      final response = await apiService.uploadPairedImages(
        obversePath: obversePath,
        reversePath: reversePath,
        obverseBytes: obvBytes,
        reverseBytes: revBytes,
        obverseFileName: obvName,
        reverseFileName: revName,
        useGenealogy: useGenealogy,
      );

      await stepTicker.cancel();

      stopwatch.stop();

      final rawObv = response['image_path'] as String? ?? '';
      final rawRev = response['reverse_image_path'] as String? ?? '';
      final absObv = _resolveAbsoluteUrl(rawObv.isNotEmpty ? rawObv : obversePath);
      final absRev = _resolveAbsoluteUrl(rawRev.isNotEmpty ? rawRev : reversePath);

      final predictedKing = response['predicted_king'] as String? ?? 'Unknown';
      final confidence = (response['confidence'] as num?)?.toDouble() ?? 0.0;
      final disambApplied = response['disambiguation_applied'] as bool? ?? false;
      final disambNote = response['disambiguation_note'] as String? ?? '';
      final dynasty = response['dynasty_context'] as String? ?? 'Western Kshatrapas';
      final script = response['script'] as String? ?? 'Brahmi';
      final transliteration = response['transliteration'] as String? ?? '—';
      final translation = response['translation'] as String? ?? '—';
      final father = response['father'] as String? ?? 'Unknown';
      final description = response['description'] as String? ?? '';
      final rulesRaw = response['rules'] as List<dynamic>? ?? [];
      final rules = rulesRaw.map((e) => e.toString()).toList();

      final topPredsRaw = response['top_predictions'] as List<dynamic>? ?? [];
      final topPredictions = topPredsRaw.map((p) {
        final map = p as Map<String, dynamic>;
        final king = map['king'] as String? ?? 'Unknown';
        final conf = (map['confidence'] as num?)?.toDouble() ?? 0.0;
        final rank = (map['rank'] as num?)?.toInt() ?? 1;
        return EraScore(
          era: king,
          className: king.toLowerCase().replaceAll(' ', '_'),
          confidence: conf,
          isPrimary: rank == 1,
        );
      }).toList();

      final inferenceSec = stopwatch.elapsedMilliseconds / 1000.0;

      state = PairedScanState(
        step: PairedStep.disambiguating,
        isProcessing: false,
        isComplete: true,
        predictedKing: predictedKing,
        confidence: confidence,
        topPredictions: topPredictions,
        disambiguationApplied: disambApplied,
        disambiguationNote: disambNote,
        dynastyContext: dynasty,
        script: script,
        transliteration: transliteration,
        translation: translation,
        father: father,
        description: description,
        rules: rules,
        obverseUrl: absObv,
        reverseUrl: absRev,
        inferenceSeconds: inferenceSec,
      );

      final scanResult = ScanResult(
        imageLocalPath: absObv,
        imageThumbnailPath: absObv,
        reverseImagePath: absRev,
        scannedAt: DateTime.now(),
        regions: [
          DetectedRegion(
            regionIndex: 0,
            boundingBox: const Rect.fromLTWH(0.05, 0.05, 0.9, 0.9),
            scriptName: script,
            originalText: predictedKing,
            transliteration: transliteration,
            translation: translation,
            dynastyContext: '$dynasty (Father: $father)',
            confidence: confidence,
            glyphCount: 1,
          ),
        ],
        eraScores: topPredictions.isNotEmpty
            ? topPredictions
            : [
                EraScore(
                  era: predictedKing,
                  className: predictedKing.toLowerCase().replaceAll(' ', '_'),
                  confidence: confidence,
                  isPrimary: true,
                )
              ],
        scanMode: 'paired',
        primaryScript: '$predictedKing ($script)',
        primaryConfidence: confidence,
        father: father,
        disambiguationApplied: disambApplied,
        disambiguationNote: disambNote,
        description: description,
        rules: rules,
        transliteration: transliteration,
        translation: translation,
        dynastyContext: dynasty,
      );

      // Auto-save to local and remote history
      final id = await ref.read(historyProvider.notifier).saveScan(scanResult);
      final finalScan = scanResult.copyWith(id: id, isSaved: true);

      ref.read(currentPairedScanProvider.notifier).state = finalScan;
      return finalScan;
    } catch (e) {
      if (kDebugMode) {
        print('Paired scan error: $e');
      }
      state = state.copyWith(
        isProcessing: false,
        error: e.toString(),
      );
      return null;
    }
  }

  void reset() {
    state = const PairedScanState();
  }
}

final pairedScanProcessingProvider =
    NotifierProvider<PairedScanNotifier, PairedScanState>(PairedScanNotifier.new);

final currentPairedScanProvider = StateProvider<ScanResult?>((ref) => null);
