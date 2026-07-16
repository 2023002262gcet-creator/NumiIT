import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';
import '../../l10n/app_localizations.dart';

class DateFormatter {
  static String formatScanDate(BuildContext context, DateTime date) {
    final now = DateTime.now();
    final diff = now.difference(date);
    if (diff.inMinutes < 60) return AppLocalizations.of(context)?.mAgo(diff.inMinutes) ?? '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return AppLocalizations.of(context)?.hAgo(diff.inHours) ?? '${diff.inHours}h ago';
    if (diff.inDays < 7) return AppLocalizations.of(context)?.dAgo(diff.inDays) ?? '${diff.inDays}d ago';
    return DateFormat('MMM d, yyyy').format(date);
  }

  static String formatHeaderDate(DateTime date) =>
      DateFormat('EEEE, MMMM d').format(date);

  static String groupLabel(BuildContext context, DateTime date) {
    final now = DateTime.now();
    final weekAgo = now.subtract(const Duration(days: 7));
    final monthAgo = now.subtract(const Duration(days: 30));
    if (date.isAfter(weekAgo)) return AppLocalizations.of(context)?.thisWeek ?? 'This Week';
    if (date.isAfter(monthAgo)) return AppLocalizations.of(context)?.thisMonth ?? 'This Month';
    return DateFormat('MMMM yyyy').format(date);
  }
}
