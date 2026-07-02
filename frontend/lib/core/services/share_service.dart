import 'dart:convert';

import 'package:share_plus/share_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'package:universal_io/io.dart';

import '../models/scan_result.dart';

class ShareService {
  Future<void> shareResult(ScanResult scan) async {
    final region = scan.primaryRegion;
    // Find the primary era score, or fallback to the first one if available
    final primaryScore = scan.eraScores.where((e) => e.isPrimary).firstOrNull ?? 
                         (scan.eraScores.isNotEmpty ? scan.eraScores.first : null);
    
    final textBuffer = StringBuffer();
    textBuffer.writeln('NumiIT — Coin Inscription Result');
    textBuffer.writeln('Script: ${scan.primaryScript}');
    
    if (primaryScore != null && primaryScore.className != 'unknown') {
      textBuffer.writeln('\nRuler Analysis:');
      textBuffer.writeln('Era: ${primaryScore.era}');
      if (primaryScore.dynasty != null) textBuffer.writeln('Dynasty: ${primaryScore.dynasty}');
      if (primaryScore.translation != null) textBuffer.writeln('Translation: ${primaryScore.translation}');
    } else if (region != null) {
      textBuffer.writeln('\nDetails:');
      textBuffer.writeln('Original: ${region.originalText}');
      textBuffer.writeln('Transliteration: ${region.transliteration}');
      textBuffer.writeln('Translation: ${region.translation}');
    }
    textBuffer.writeln('\nConfidence: ${(scan.primaryConfidence * 100).round()}%');

    if (scan.imageLocalPath.isNotEmpty) {
       try {
         await Share.shareXFiles([XFile(scan.imageLocalPath)], text: textBuffer.toString(), subject: 'NumiIT Scan Result');
       } catch (e) {
         await Share.share(textBuffer.toString(), subject: 'NumiIT Scan Result');
       }
    } else {
       await Share.share(textBuffer.toString(), subject: 'NumiIT Scan Result');
    }
  }

  Future<void> exportCsv(List<ScanResult> scans) async {
    final buffer = StringBuffer(
      'id,scanned_at,script,confidence,transliteration,translation,dynasty,notes\n',
    );
    for (final s in scans) {
      final r = s.primaryRegion;
      buffer.writeln([
        s.id,
        s.scannedAt.toIso8601String(),
        _escape(s.primaryScript),
        s.primaryConfidence,
        _escape(r?.transliteration ?? ''),
        _escape(r?.translation ?? ''),
        _escape(r?.dynastyContext ?? ''),
        _escape(s.notes ?? ''),
      ].join(','));
    }
    final tempDir = await getTemporaryDirectory();
    final file = File('${tempDir.path}/numiit_history.csv');
    await file.writeAsString(buffer.toString());
    
    await Share.shareXFiles(
      [XFile(file.path, mimeType: 'text/csv')],
      subject: 'NumiIT Export CSV',
    );
  }

  Future<void> exportJson(List<ScanResult> scans) async {
    final data = scans.map((s) {
      final r = s.primaryRegion;
      return {
        'id': s.id,
        'scannedAt': s.scannedAt.toIso8601String(),
        'primaryScript': s.primaryScript,
        'primaryConfidence': s.primaryConfidence,
        'transliteration': r?.transliteration,
        'translation': r?.translation,
        'dynasty': r?.dynastyContext,
        'notes': s.notes,
      };
    }).toList();
    await Share.share(
      const JsonEncoder.withIndent('  ').convert(data),
      subject: 'NumiIT Export JSON',
    );
  }

  String _escape(String v) => '"${v.replaceAll('"', '""')}"';
}
