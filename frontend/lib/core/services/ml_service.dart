import 'dart:ui';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:universal_io/io.dart';
import 'package:dio/dio.dart' as dio_lib;

import '../models/detected_region.dart';
import 'api_service.dart';
import 'dio_client.dart';

abstract class MLService {
  Future<List<DetectedRegion>> analyzeImage(String imagePath);
  String? get lastUploadedImagePath;
  String? get lastUploadedThumbnailPath;
  String get modelName;
  String get modelVersion;
}

class MLServiceStub implements MLService {
  @override
  String get modelName => 'NumiIT-Stub';

  @override
  String get modelVersion => '1.0.0-stub';

  @override
  String? get lastUploadedImagePath => null;

  @override
  String? get lastUploadedThumbnailPath => null;

  @override
  Future<List<DetectedRegion>> analyzeImage(String imagePath) async {
    await Future<void>.delayed(const Duration(milliseconds: 2500));
    return _getMockRegions();
  }
}

List<DetectedRegion> _getMockRegions() {
  return [
    DetectedRegion(
      regionIndex: 0,
      boundingBox: const Rect.fromLTWH(0.1, 0.15, 0.5, 0.25),
      scriptName: 'Brahmi',
      originalText: '𑀫𑀳𑀸𑀭𑀸𑀚',
      transliteration: 'Mahārāja',
      translation: 'Great King',
      dynastyContext: 'Kushan Empire',
      confidence: 0.92,
      glyphCount: 14,
    ),
    DetectedRegion(
      regionIndex: 1,
      boundingBox: const Rect.fromLTWH(0.35, 0.55, 0.45, 0.2),
      scriptName: 'Kharoshthi',
      originalText: '𐨯𐨯𐨪𐨯',
      transliteration: 'Sasa-rasa',
      translation: 'Lord of lords',
      dynastyContext: 'Indo-Scythian',
      confidence: 0.74,
      glyphCount: 8,
    ),
  ];
}

class DioMLService implements MLService {
  DioMLService(this._ref);

  final Ref _ref;
  String? _lastUploadedImagePath;
  String? _lastUploadedThumbnailPath;

  @override
  String get modelName => 'NumiIT-Backend-ML';

  @override
  String get modelVersion => '2.0.0';

  @override
  String? get lastUploadedImagePath => _lastUploadedImagePath;

  @override
  String? get lastUploadedThumbnailPath => _lastUploadedThumbnailPath;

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
    return '$origin$cleanPath';
  }

  @override
  Future<List<DetectedRegion>> analyzeImage(String imagePath) async {
    _lastUploadedImagePath = null;
    _lastUploadedThumbnailPath = null;

    List<int>? fileBytes;
    String? fileName;

    try {
      if (kIsWeb) {
        if (imagePath.startsWith('blob:') || imagePath.startsWith('http')) {
          // If it's a blob URL or remote URL, read its bytes via Dio
          final response = await dio_lib.Dio().get<List<int>>(
            imagePath,
            options: dio_lib.Options(responseType: dio_lib.ResponseType.bytes),
          );
          fileBytes = response.data;
          fileName = 'upload_${DateTime.now().millisecondsSinceEpoch}.jpg';
        }
      } else {
        final file = File(imagePath);
        if (await file.exists()) {
          fileBytes = await file.readAsBytes();
          fileName = file.uri.pathSegments.last;
        }
      }

      if (fileBytes == null) {
        // Fallback to stub if we can't read files (e.g. assets)
        return _getMockRegions();
      }

      final apiService = _ref.read(apiServiceProvider);
      final response = await apiService.uploadImage(
        filePath: imagePath,
        bytes: fileBytes,
        fileName: fileName,
      );

      final rawImagePath = response['image_path'] as String? ?? '';
      final rawThumbPath = response['thumbnail_path'] as String? ?? '';

      _lastUploadedImagePath = _resolveAbsoluteUrl(rawImagePath);
      _lastUploadedThumbnailPath = _resolveAbsoluteUrl(rawThumbPath);

      final regionsList = response['regions'] as List<dynamic>? ?? [];
      return regionsList
          .map((e) => DetectedRegion.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (e) {
      if (kDebugMode) {
        print('ML Service upload analysis error: $e');
      }
      // If backend fails, fallback to local stub simulation
      return _getMockRegions();
    }
  }
}
