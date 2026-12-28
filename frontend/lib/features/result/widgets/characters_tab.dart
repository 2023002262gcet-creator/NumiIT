import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_typography.dart';
import '../../../core/models/scan_result.dart';
import 'confidence_bar.dart';

class CharactersTab extends StatefulWidget {
  const CharactersTab({super.key, required this.scan, required this.onRegionSelected});

  final ScanResult scan;
  final ValueChanged<int> onRegionSelected;

  @override
  State<CharactersTab> createState() => _CharactersTabState();
}

class _CharactersTabState extends State<CharactersTab> with SingleTickerProviderStateMixin {
  TabController? _tabController;

  void _attachTabListener() {
    _tabController?.addListener(() {
      final ctrl = _tabController;
      if (ctrl == null) return;
      if (ctrl.indexIsChanging || ctrl.index < widget.scan.regions.length) {
        widget.onRegionSelected(ctrl.index);
      }
    });
  }

  @override
  void initState() {
    super.initState();
    if (widget.scan.regions.isNotEmpty) {
      _tabController = TabController(length: widget.scan.regions.length, vsync: this);
      _attachTabListener();
    }
  }

  @override
  void didUpdateWidget(covariant CharactersTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.scan.regions.length != widget.scan.regions.length) {
      _tabController?.dispose();
      if (widget.scan.regions.isNotEmpty) {
        _tabController = TabController(length: widget.scan.regions.length, vsync: this);
        _attachTabListener();
      } else {
        _tabController = null;
      }
    }
  }

  @override
  void dispose() {
    _tabController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scan = widget.scan;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    // Direct alert when no Brahmi characters are found
    if (scan.regions.isEmpty || scan.primaryEra == 'No Brahmi Found') {
      return Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF261D1A) : const Color(0xFFFFF3E0),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: Colors.amber.shade700.withValues(alpha: 0.5),
                width: 1.5,
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.search_off_rounded,
                  color: Colors.amber.shade700,
                  size: 48,
                ),
                const SizedBox(height: 12),
                Text(
                  'No Brahmi Inscription Detected',
                  style: AppTypography.display(18, weight: FontWeight.bold)
                      .copyWith(color: isDark ? Colors.amber.shade200 : Colors.amber.shade900),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  'The AI scanner could not recognize ancient Brahmi character glyphs on this surface. NumiIT avoids false attributions when inscriptions are unreadable.',
                  style: AppTypography.body(13, color: isDark ? Colors.white70 : Colors.black87),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: isDark ? Colors.black26 : Colors.white70,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '💡 Tips for Accurate Scanning:',
                        style: AppTypography.body(12, weight: FontWeight.bold),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '• Place the coin on a plain, dark background\n'
                        '• Ensure even lighting without sharp glare\n'
                        '• Focus directly on the reverse legend flan margin',
                        style: AppTypography.body(12, color: AppColors.textSecondary),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final controller = _tabController;
    if (controller == null) return const SizedBox.shrink();

    return Column(
      children: [
        Container(
          color: isDark ? Colors.black12 : Colors.black.withValues(alpha: 0.02),
          child: TabBar(
            controller: controller,
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            indicatorColor: AppColors.accent,
            labelColor: AppColors.accent,
            unselectedLabelColor: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.5),
            tabs: List.generate(
              scan.regions.length,
              (i) => Tab(text: 'Glyph ${i + 1}'),
            ),
          ),
        ),
        Expanded(
          child: TabBarView(
            controller: controller,
            children: scan.regions.map((region) {
              return ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  // Clean, prominent glyph preview card
                  Container(
                    margin: const EdgeInsets.only(bottom: 16),
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: isDark ? AppColors.primaryMid.withValues(alpha: 0.6) : Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: AppColors.accent.withValues(alpha: 0.3),
                        width: 1.2,
                      ),
                    ),
                    child: Column(
                      children: [
                        Text(
                          region.fontChar.isNotEmpty ? region.fontChar : region.originalText,
                          style: AppTypography.script(
                            44,
                            color: AppColors.accent,
                            useCustomFont: region.fontChar.isNotEmpty,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          region.transliteration,
                          style: AppTypography.display(20, weight: FontWeight.bold),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          region.translation,
                          style: AppTypography.body(13, color: AppColors.textSecondary),
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),

                  // Detail fields
                  _field(
                    context,
                    AppLocalizations.of(context)?.detectedScript ?? 'Detected Script',
                    region.scriptName,
                  ),
                  _field(
                    context,
                    'Transliteration (IAST)',
                    region.transliteration,
                  ),
                  _field(
                    context,
                    'Meaning / Value',
                    region.translation,
                  ),
                  _field(
                    context,
                    'Dynasty Epigraphy Context',
                    region.dynastyContext,
                  ),
                  _field(
                    context,
                    'Detection Confidence',
                    '${(region.confidence * 100).round()}%',
                    trailing: ConfidenceBar(confidence: region.confidence),
                  ),
                ],
              );
            }).toList(),
          ),
        ),
      ],
    );
  }

  Widget _field(
    BuildContext context,
    String label,
    String value, {
    Widget? trailing,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.05),
        ),
      ),
      elevation: 0,
      color: isDark ? Colors.white.withValues(alpha: 0.04) : Colors.white,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onLongPress: () {
          Clipboard.setData(ClipboardData(text: value));
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Copied $label')),
          );
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: AppTypography.body(
                  11,
                  color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.6),
                  weight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 6),
              if (trailing != null)
                trailing
              else
                Text(
                  value,
                  style: AppTypography.body(
                    14,
                    weight: FontWeight.w600,
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
