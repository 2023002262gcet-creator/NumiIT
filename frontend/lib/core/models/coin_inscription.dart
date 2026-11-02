class CoinInscription {
  const CoinInscription({
    required this.scriptName,
    required this.nativeName,
    required this.historicalPeriod,
    required this.direction,
    required this.primaryDynasties,
    required this.numismaticUsage,
    required this.unicodeBlock,
    this.keyRulers = const [],
    this.sampleText = '',
    this.sampleTranslation = '',
  });

  final String scriptName;
  final String nativeName;
  final String historicalPeriod;
  final String direction;
  final String primaryDynasties;
  final String numismaticUsage;
  final String unicodeBlock;
  final List<String> keyRulers;
  final String sampleText;
  final String sampleTranslation;
}
