import 'package:flutter/material.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_typography.dart';
import '../../../core/models/scan_result.dart';
import '../../detection/widgets/era_confidence_panel.dart';

class DetailsTab extends StatelessWidget {
  const DetailsTab({super.key, required this.scan});

  final ScanResult scan;

  @override
  Widget build(BuildContext context) {
    var fullLegend = scan.regions.map((r) => r.transliteration).join('');
    
    // Auto-format the continuous string into proper words for readability
    fullLegend = fullLegend
        .replaceAll(RegExp(r'(?i)rajno'), 'Rajno ')
        .replaceAll(RegExp(r'(?i)mahaksatrapasa'), 'Mahaksatrapasa ')
        .replaceAll(RegExp(r'(?i)ksatrapasa'), 'Ksatrapasa ')
        .replaceAll(RegExp(r'(?i)putrasa'), 'putrasa ')
        .replaceAll(RegExp(r'(?i)svami'), 'Svami ')
        .replaceAll(RegExp(r'(?i)rudrasena'), 'Rudrasena ')
        .replaceAll(RegExp(r'(?i)rudrasimha'), 'Rudrasimha ')
        .replaceAll(RegExp(r'(?i)rudradaman'), 'Rudradaman ')
        .replaceAll(RegExp(r'(?i)damajadasri'), 'Damajadasri ')
        .replaceAll(RegExp(r'(?i)yasodaman'), 'Yasodaman ')
        .replaceAll(RegExp(r'(?i)vijayasena'), 'Vijayasena ')
        .replaceAll(RegExp(r'(?i)damasena'), 'Damasena ')
        .replaceAll(RegExp(r'(?i)bhartrdaman'), 'Bhartrdaman ')
        .replaceAll(RegExp(r'(?i)visvasena'), 'Visvasena ')
        .replaceAll(RegExp(r'(?i)nahapana'), 'Nahapana ')
        .replaceAll(RegExp(r'(?i)bhumaka'), 'Bhumaka ')
        .replaceAll(RegExp(r'(?i)jivadaman'), 'Jivadaman ')
        .replaceAll('  ', ' ')
        .trim();

    // If it couldn't match anything and is still a single giant string, just space-separate characters
    if (!fullLegend.contains(' ') && fullLegend.length > 10) {
      fullLegend = scan.regions.map((r) => r.transliteration).join(' ');
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (fullLegend.isNotEmpty) ...[
          Text('Detected Coin Legend', style: AppTypography.display(16, color: Theme.of(context).colorScheme.onSurface)),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Theme.of(context).brightness == Brightness.dark ? Colors.white10 : Colors.black.withOpacity(0.05),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(fullLegend, style: AppTypography.body(16, color: Theme.of(context).colorScheme.onSurface)),
          ),
          const SizedBox(height: 24),
        ],
        if (scan.eraScores.isNotEmpty)
          EraConfidencePanel(
            eraScores: scan.eraScores,
            compact: false,
          )
        else
          Center(
            child: Text(
              'No ruler analysis available for this scan.',
              style: AppTypography.body(14, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6)),
            ),
          )
      ],
    );
  }
}
