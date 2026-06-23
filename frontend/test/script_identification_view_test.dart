import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:numiit/core/models/detected_region.dart';
import 'package:numiit/core/models/scan_result.dart';
import 'package:numiit/features/result/widgets/script_identification_view.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  testWidgets('shows a clear script summary and recognized signs',
      (tester) async {
    final scan = ScanResult(
      imageLocalPath: 'test.jpg',
      imageThumbnailPath: 'test.jpg',
      scannedAt: DateTime(2026),
      primaryScript: 'Brahmi',
      primaryConfidence: 0.91,
      scanMode: 'character',
      regions: const [
        DetectedRegion(
          regionIndex: 0,
          boundingBox: Rect.fromLTWH(0.1, 0.1, 0.2, 0.2),
          scriptName: 'Brahmi',
          originalText: '𑀧',
          transliteration: 'pa',
          translation: "Consonant 'pa'",
          dynastyContext: 'Brahmi character recognition',
          confidence: 0.91,
          glyphCount: 1,
        ),
        DetectedRegion(
          regionIndex: 1,
          boundingBox: Rect.fromLTWH(0.4, 0.1, 0.2, 0.2),
          scriptName: 'Brahmi',
          originalText: '𑀭',
          transliteration: 'ra',
          translation: "Consonant 'ra'",
          dynastyContext: 'Brahmi character recognition',
          confidence: 0.87,
          glyphCount: 1,
        ),
      ],
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: ScriptIdentificationView(scan: scan)),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Brahmi detected'), findsOneWidget);
    expect(find.text('2 character signs found in the image.'), findsOneWidget);
    expect(find.text('pa ra'), findsOneWidget);
    expect(find.text('High confidence'), findsOneWidget);
    expect(
      find.textContaining('does not identify the coin ruler'),
      findsOneWidget,
    );
  });
}
