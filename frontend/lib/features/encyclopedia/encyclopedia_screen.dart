import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_typography.dart';
import '../../core/data/encyclopedia_data.dart';
import '../../core/models/coin_inscription.dart';
import '../../shared/widgets/web_footer.dart';

class EncyclopediaScreen extends StatelessWidget {
  const EncyclopediaScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      body: LayoutBuilder(
        builder: (context, constraints) {
          final isWide = constraints.maxWidth > 800;

          return CustomScrollView(
            slivers: [
              // Header & Historical Overview Banner
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 24, 20, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: AppColors.accent.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Icon(Icons.menu_book_rounded, color: AppColors.accent, size: 24),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Ancient Coinage Epigraphy',
                                  style: AppTypography.display(22, weight: FontWeight.bold),
                                ),
                                Text(
                                  'Western Kshatrapa AI reference guide, plus other historical scripts for reading only.',
                                  style: AppTypography.body(13, color: AppColors.textSecondary),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      // Clear Scope Notice
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: isDark
                              ? Colors.amber.withValues(alpha: 0.12)
                              : const Color(0xFFFFF8E1),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: AppColors.accent.withValues(alpha: 0.55),
                            width: 1.2,
                          ),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Padding(
                              padding: EdgeInsets.only(top: 1),
                              child: Icon(Icons.info_outline_rounded, color: AppColors.accent, size: 20),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Current App Scope: Western Kshatrapa Only',
                                    style: AppTypography.body(13, weight: FontWeight.bold)
                                        .copyWith(color: isDark ? Colors.amber.shade200 : const Color(0xFF7A5900)),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'Right now, the single-side coin scanner works properly only on Rudrasena coins (Western Kshatrapas, Brahmi inscriptions). The two-sided scanner covers other Western Kshatrapa rulers, but many rulers do not have enough sample coins yet, so it can give errors or unconfirmed results. Other scripts and dynasties listed below are for historical reference only.',
                                    style: AppTypography.body(12, color: isDark ? Colors.white70 : Colors.black87)
                                        .copyWith(height: 1.4),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      // Western Kshatrapa Royal Legend Formula Card
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: isDark
                                ? [const Color(0xFF1E2648), const Color(0xFF151B38)]
                                : [const Color(0xFFF3F6FF), const Color(0xFFE8EEFF)],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: AppColors.accent.withValues(alpha: 0.3),
                            width: 1.2,
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Padding(
                                  padding: EdgeInsets.only(top: 1),
                                  child: Icon(Icons.workspace_premium, color: AppColors.accent, size: 20),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    'Western Kshatrapa Reverse Legend Structure',
                                    style: AppTypography.body(14, weight: FontWeight.bold)
                                        .copyWith(color: isDark ? Colors.white : AppColors.primaryDark),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'The standard legend runs clockwise along the reverse margin, identifying the ruler through their father:\n'
                              '• Title: Rājño Mahākṣatrapasa ("Of the King, Great Satrap")\n'
                              '• Father: [Father’s Name]putrasa ("Son of [Father]")\n'
                              '• Ruler: Rājño Mahākṣatrapasa [Ruler’s Name]sa ("Of the King, Great Satrap [Ruler]")',
                              style: AppTypography.body(12, color: isDark ? Colors.white70 : Colors.black87),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      // Numismatic Identification Rules Card (moved from Two-Sided Result screen)
                      _buildIdentificationRulesCard(isDark),
                    ],
                  ),
                ),
              ),

              // Script Cards Grid / List
              if (isWide)
                SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                  sliver: SliverGrid(
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      crossAxisSpacing: 16,
                      mainAxisSpacing: 16,
                      childAspectRatio: 0.95,
                    ),
                    delegate: SliverChildBuilderDelegate(
                      (context, i) => _buildCard(context, kEncyclopediaEntries[i], isDark),
                      childCount: kEncyclopediaEntries.length,
                    ),
                  ),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  sliver: SliverList(
                    delegate: SliverChildBuilderDelegate(
                      (context, i) => _buildCard(context, kEncyclopediaEntries[i], isDark),
                      childCount: kEncyclopediaEntries.length,
                    ),
                  ),
                ),

              if (isWide)
                const SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.only(top: 24),
                    child: WebFooter(),
                  ),
                )
              else
                const SliverToBoxAdapter(
                  child: SizedBox(height: 24),
                ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildIdentificationRulesCard(bool isDark) {
    const rules = <({String title, String detail})>[
      (
        title: 'Patronymic Identification',
        detail: 'Every ruler is identified primarily by the father’s name ending in -putrasa, followed by the ruler’s title and name.',
      ),
      (
        title: 'Royal Titles (Kṣatrapa vs. Mahākṣatrapa)',
        detail: 'Kṣatrapa ("Satrap") denotes a junior or co-ruler; Mahākṣatrapa ("Great Satrap") denotes the senior sovereign.',
      ),
      (
        title: 'Simhasena vs. Visvasena',
        detail: 'On truncated reverse flans, obverse portrait cues separate Visvasena (Kṣatrapa, c. 300 CE) from Simhasena (Swami-Mahākṣatrapa, c. 382 CE).',
      ),
      (
        title: 'Damasena vs. Damajadasri II',
        detail: 'Uncle-versus-nephew legends share Damasena’s lineage; the patronymic formula distinguishes Damajadasri II (Kṣatrapa) from Damasena (Mahākṣatrapa).',
      ),
      (
        title: 'Vijayasena vs. Yasodaman I',
        detail: 'Both brothers carry Damasenaputrasa ("Son of Damasena"); portrait profile and title separate Yasodaman I (Kṣatrapa) from Vijayasena (Mahākṣatrapa).',
      ),
      (
        title: 'Confidence Verification',
        detail: 'Two-sided attributions require a minimum combined confidence level to avoid guessing on heavily worn coins.',
      ),
    ];

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? AppColors.primaryMid.withValues(alpha: 0.7) : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark ? Colors.white12 : Colors.black.withValues(alpha: 0.08),
          width: 1.2,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.rule_folder_outlined, color: AppColors.accent, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Numismatic Identification Rules',
                  style: AppTypography.body(14, weight: FontWeight.bold)
                      .copyWith(color: isDark ? Colors.white : AppColors.primaryDark),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ...rules.map(
            (r) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Padding(
                    padding: EdgeInsets.only(top: 4),
                    child: Icon(Icons.circle, size: 6, color: AppColors.accent),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: RichText(
                      text: TextSpan(
                        style: AppTypography.body(12, color: isDark ? Colors.white70 : Colors.black87),
                        children: [
                          TextSpan(
                            text: '${r.title}: ',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: isDark ? Colors.white : AppColors.primaryDark,
                            ),
                          ),
                          TextSpan(text: r.detail),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCard(BuildContext context, CoinInscription e, bool isDark) {
    final color = AppColors.scriptColor(e.scriptName);

    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      elevation: 1,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: isDark ? Colors.white12 : Colors.black.withValues(alpha: 0.08),
        ),
      ),
      color: isDark ? AppColors.primaryMid.withValues(alpha: 0.6) : Colors.white,
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            // Header Row: Script Name, Native Script, Direction Badge
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 5,
                  height: 38,
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            e.scriptName,
                            style: AppTypography.display(18, weight: FontWeight.bold),
                          ),
                          Text(
                            e.nativeName,
                            style: AppTypography.body(13, color: color, weight: FontWeight.w600),
                          ),
                        ],
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: color.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: color.withValues(alpha: 0.3)),
                        ),
                        child: Text(
                          e.direction,
                          style: AppTypography.body(10, color: color, weight: FontWeight.w700),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),

            // Historical Period & Dynasties
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.history_toggle_off, size: 16, color: AppColors.textSecondary),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    e.historicalPeriod,
                    style: AppTypography.body(12, color: AppColors.textSecondary, weight: FontWeight.w600),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.account_balance_outlined, size: 16, color: AppColors.textSecondary),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Dynasties: ${e.primaryDynasties}',
                    style: AppTypography.body(12, weight: FontWeight.w500),
                  ),
                ),
              ],
            ),
            const Divider(height: 20, thickness: 0.8),

            // Numismatic Usage
            Text(
              'Numismatic Usage & Coin Legends:',
              style: AppTypography.body(11, color: AppColors.textSecondary, weight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            Text(
              e.numismaticUsage,
              style: AppTypography.body(12, color: isDark ? Colors.white70 : Colors.black87),
            ),

            if (e.keyRulers.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(
                'Key Coin-Issuing Rulers:',
                style: AppTypography.body(11, color: AppColors.textSecondary, weight: FontWeight.w700),
              ),
              const SizedBox(height: 4),
              Wrap(
                spacing: 6,
                runSpacing: 4,
                children: e.keyRulers.map((r) {
                  return Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: isDark ? Colors.white.withValues(alpha: 0.06) : Colors.black.withValues(alpha: 0.04),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      r,
                      style: AppTypography.body(11, weight: FontWeight.w500),
                    ),
                  );
                }).toList(),
              ),
            ],

            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.03),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                'Unicode Range: ${e.unicodeBlock}',
                style: AppTypography.body(10, color: AppColors.textSecondary, weight: FontWeight.w600),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
