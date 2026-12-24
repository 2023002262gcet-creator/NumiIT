import 'detected_region.dart';
import 'era_score.dart';

class ScanResult {
  ScanResult({
    this.id,
    required this.imageLocalPath,
    required this.imageThumbnailPath,
    required this.scannedAt,
    required this.regions,
    required this.primaryScript,
    required this.primaryConfidence,
    this.threshold,
    this.eraScores = const [],
    this.scanMode = 'coin',
    this.reverseImagePath,
    this.father,
    this.disambiguationApplied,
    this.disambiguationNote,
    this.description,
    this.rules = const [],
    this.transliteration,
    this.translation,
    this.dynastyContext,
    this.notes,
    this.isSaved = false,
    this.isStarred = false,
    this.userEmail = 'guest',
  });

  final int? id;
  final String imageLocalPath;
  final String imageThumbnailPath;
  final DateTime scannedAt;
  final List<DetectedRegion> regions;
  final String primaryScript;
  final double primaryConfidence;
  final double? threshold;
  final List<EraScore> eraScores;
  final String scanMode;
  final String? reverseImagePath;
  final String? father;
  final bool? disambiguationApplied;
  final String? disambiguationNote;
  final String? description;
  final List<String> rules;
  final String? transliteration;
  final String? translation;
  final String? dynastyContext;
  final String? notes;
  bool isSaved;
  bool isStarred;
  final String? userEmail;

  String get confidenceLabel =>
      primaryConfidence >= 0.8 ? 'high' : (primaryConfidence >= 0.6 ? 'med' : 'low');

  DetectedRegion? get primaryRegion =>
      regions.isEmpty ? null : regions.first;

  /// Convenience: primary era name from eraScores list.
  String get primaryEra {
    final primary = eraScores.where((e) => e.isPrimary).toList();
    if (primary.isNotEmpty) return primary.first.era;
    if (eraScores.isNotEmpty) return eraScores.first.era;
    return primaryScript;
  }

  ScanResult copyWith({
    int? id,
    String? imageLocalPath,
    String? imageThumbnailPath,
    DateTime? scannedAt,
    List<DetectedRegion>? regions,
    String? primaryScript,
    double? primaryConfidence,
    double? threshold,
    List<EraScore>? eraScores,
    String? scanMode,
    String? reverseImagePath,
    String? father,
    bool? disambiguationApplied,
    String? disambiguationNote,
    String? description,
    List<String>? rules,
    String? transliteration,
    String? translation,
    String? dynastyContext,
    String? notes,
    bool? isSaved,
    bool? isStarred,
    String? userEmail,
  }) {
    return ScanResult(
      id: id ?? this.id,
      imageLocalPath: imageLocalPath ?? this.imageLocalPath,
      imageThumbnailPath: imageThumbnailPath ?? this.imageThumbnailPath,
      scannedAt: scannedAt ?? this.scannedAt,
      regions: regions ?? this.regions,
      primaryScript: primaryScript ?? this.primaryScript,
      primaryConfidence: primaryConfidence ?? this.primaryConfidence,
      threshold: threshold ?? this.threshold,
      eraScores: eraScores ?? this.eraScores,
      scanMode: scanMode ?? this.scanMode,
      reverseImagePath: reverseImagePath ?? this.reverseImagePath,
      father: father ?? this.father,
      disambiguationApplied: disambiguationApplied ?? this.disambiguationApplied,
      disambiguationNote: disambiguationNote ?? this.disambiguationNote,
      description: description ?? this.description,
      rules: rules ?? this.rules,
      transliteration: transliteration ?? this.transliteration,
      translation: translation ?? this.translation,
      dynastyContext: dynastyContext ?? this.dynastyContext,
      notes: notes ?? this.notes,
      isSaved: isSaved ?? this.isSaved,
      isStarred: isStarred ?? this.isStarred,
      userEmail: userEmail ?? this.userEmail,
    );
  }
}
