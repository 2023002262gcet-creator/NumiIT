import 'package:flutter/material.dart';

import '../../../core/constants/app_typography.dart';
import '../../../core/models/scan_result.dart';
import '../../detection/widgets/era_confidence_panel.dart';

class DetailsTab extends StatelessWidget {
  const DetailsTab({super.key, required this.scan});

  final ScanResult scan;

  @override
  Widget build(BuildContext context) {
    final region = scan.primaryRegion;
    final chars = region?.originalText.characters.toList() ?? [];

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (scan.eraScores.isNotEmpty) ...[
          EraConfidencePanel(
            eraScores: scan.eraScores,
            compact: true,
          ),
          const SizedBox(height: 24),
          Text(
            'Detected Characters',
            style: AppTypography.display(18, color: Theme.of(context).colorScheme.onSurface),
          ),
          const SizedBox(height: 8),
        ],
        if (chars.isEmpty)
          Center(
            child: Text(
              'Detailed glyph data coming soon',
              style: AppTypography.body(14,
                  color: Theme.of(context)
                      .colorScheme
                      .onSurface
                      .withValues(alpha: 0.6)),
            ),
          )
        else
          ...List.generate(chars.length, (i) {
            return ListTile(
              leading: Text(chars[i],
                  style: AppTypography.script(24,
                      color: Theme.of(context).colorScheme.onSurface)),
              title: Text('Glyph ${i + 1}',
                  style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurface)),
              subtitle: Text('Romanization: ${chars[i]}',
                  style: TextStyle(
                      color: Theme.of(context)
                          .colorScheme
                          .onSurface
                          .withValues(alpha: 0.7))),
            );
          }),
      ],
    );
  }
}
