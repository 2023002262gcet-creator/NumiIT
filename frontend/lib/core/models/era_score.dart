/// EraScore represents a single era's confidence score from the coin model.
/// Negative scores (0%) are included for all non-matching eras.
class EraScore {
  const EraScore({
    required this.era,
    required this.className,
    required this.confidence,
    required this.isPrimary,
  });

  final String era;
  final String className;
  final double confidence;
  final bool isPrimary;

  factory EraScore.fromJson(Map<String, dynamic> json) {
    return EraScore(
      era: json['era'] as String? ?? 'Unknown',
      className: json['class_name'] as String? ?? 'unknown',
      confidence: (json['confidence'] as num?)?.toDouble() ?? 0.0,
      isPrimary: json['is_primary'] as bool? ?? false,
    );
  }

  Map<String, dynamic> toJson() => {
        'era': era,
        'class_name': className,
        'confidence': confidence,
        'is_primary': isPrimary,
      };
}
