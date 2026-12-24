import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_typography.dart';
import '../../../core/providers/history_provider.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../shared/widgets/animated_counter.dart';

class StatsBar extends ConsumerWidget {
  const StatsBar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final history = ref.watch(historyProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      child: Row(
        children: [
          Expanded(
            child: _stat(
              AppLocalizations.of(context)?.totalScans ?? 'Total Scans',
              AnimatedCounter(value: history.totalScans),
              isDark,
            ),
          ),
          Expanded(
            child: _stat(
              AppLocalizations.of(context)?.scriptsCount ?? 'Scripts',
              AnimatedCounter(value: history.scriptsDetected),
              isDark,
            ),
          ),
          Expanded(
            child: _stat(
              AppLocalizations.of(context)?.thisWeek ?? 'This Week',
              AnimatedCounter(value: history.scansThisWeek),
              isDark,
            ),
          ),
        ],
      ),
    );
  }

  Widget _stat(String label, Widget value, bool isDark) {
    return Container(
      padding: const EdgeInsets.all(12),
      margin: const EdgeInsets.symmetric(horizontal: 4),
      decoration: BoxDecoration(
        color: isDark ? AppColors.primaryMid : AppColors.surfaceCard,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: 0.08)
              : Colors.black.withValues(alpha: 0.05),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        children: [
          value,
          const SizedBox(height: 4),
          Text(
            label,
            style: AppTypography.body(
              10,
              color: isDark ? Colors.white60 : AppColors.textSecondary,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
