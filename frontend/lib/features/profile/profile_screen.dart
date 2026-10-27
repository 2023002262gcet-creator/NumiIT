import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_typography.dart';
import '../../core/providers/auth_provider.dart';
import '../../core/providers/history_provider.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  String _maskMobile(String mobile) {
    if (mobile.length < 8) return mobile;
    final prefix = mobile.length > 5 ? mobile.substring(0, 5) : mobile.substring(0, 3);
    final suffix = mobile.substring(mobile.length - 3);
    return '$prefix*****$suffix';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authProvider);
    final history = ref.watch(historyProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final name = auth.isAuthenticated ? (auth.displayName ?? 'Researcher') : 'Guest';
    final email = auth.email ?? '';
    final mobile = auth.mobileNumber != null && auth.mobileNumber!.isNotEmpty
        ? _maskMobile(auth.mobileNumber!)
        : null;
    final initial = name.isNotEmpty ? name[0].toUpperCase() : 'U';

    return Scaffold(
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Container(
            constraints: const BoxConstraints(maxWidth: 500),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Avatar Card
                Card(
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                    side: BorderSide(
                      color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.05),
                    ),
                  ),
                  color: isDark ? AppColors.primaryMid.withValues(alpha: 0.5) : Colors.white,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 24),
                    child: Column(
                      children: [
                        CircleAvatar(
                          radius: 46,
                          backgroundColor: auth.isAdmin ? Colors.amber : AppColors.accent,
                          foregroundColor: AppColors.primaryDark,
                          child: Text(
                            initial,
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 36),
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          name,
                          style: AppTypography.display(22,
                              color: isDark ? Colors.white : AppColors.textPrimary),
                        ),
                        const SizedBox(height: 4),
                        if (mobile != null)
                          Text(
                            mobile,
                            style: AppTypography.body(13, color: AppColors.textSecondary, weight: FontWeight.w600),
                          ),
                        if (email.isNotEmpty)
                          Text(
                            email,
                            style: AppTypography.body(12, color: AppColors.textSecondary),
                          ),
                        const SizedBox(height: 14),
                        // Distinct Role Badge
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                          decoration: BoxDecoration(
                            color: auth.isAdmin
                                ? Colors.amber.withValues(alpha: 0.15)
                                : AppColors.accent.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(24),
                            border: Border.all(
                              color: auth.isAdmin ? Colors.amber : AppColors.accent,
                              width: 1.2,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                auth.isAdmin ? Icons.security : Icons.school,
                                size: 14,
                                color: auth.isAdmin ? Colors.amber : AppColors.accent,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                auth.isAdmin ? 'System Administrator' : 'Numismatic Researcher',
                                style: AppTypography.body(11,
                                    color: auth.isAdmin ? Colors.amber : AppColors.accent,
                                    weight: FontWeight.bold),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 20),

                // Admin Console shortcut for Admins
                if (auth.isAuthenticated && auth.isAdmin) ...[
                  Card(
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                      side: const BorderSide(color: Colors.amber, width: 1.5),
                    ),
                    color: Colors.amber.withValues(alpha: 0.08),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(20),
                      onTap: () => context.push('/admin-dashboard'),
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Row(
                          children: [
                            const CircleAvatar(
                              backgroundColor: Colors.amber,
                              foregroundColor: AppColors.primaryDark,
                              child: Icon(Icons.admin_panel_settings),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Admin Console',
                                    style: AppTypography.display(16,
                                        color: isDark ? Colors.amber : Colors.orange.shade800),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'User management, system diagnostics & scans.',
                                    style: AppTypography.body(12, color: AppColors.textSecondary),
                                  ),
                                ],
                              ),
                            ),
                            const Icon(Icons.arrow_forward_ios, color: Colors.amber, size: 16),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                ],

                // Statistics Card
                Card(
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                    side: BorderSide(
                      color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.05),
                    ),
                  ),
                  color: isDark ? AppColors.primaryMid.withValues(alpha: 0.5) : Colors.white,
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Account & Analysis Summary',
                          style: AppTypography.display(16,
                              color: isDark ? Colors.white : AppColors.textPrimary),
                        ),
                        const Divider(height: 24, color: Colors.white10),
                        _statRow('Internal Account ID', '#${auth.internalUserId ?? '-'}'),
                        _statRow('Account Privilege', auth.isAdmin ? 'Administrator' : 'Standard Researcher'),
                        _statRow('Personal Scans Recorded', '${history.totalScans}'),
                        _statRow('Corpus Database Access', 'Indic Ancient Inscriptions (Full)'),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 24),

                // Prominent Logout Action Button
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.redAccent,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    elevation: 0,
                  ),
                  onPressed: () async {
                    await ref.read(authProvider.notifier).logout();
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Logged out successfully')),
                      );
                      context.go('/login');
                    }
                  },
                  icon: const Icon(Icons.logout),
                  label: Text(
                    'Log Out',
                    style: AppTypography.body(16, weight: FontWeight.bold),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _statRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: AppTypography.body(13, color: AppColors.textSecondary, weight: FontWeight.w500)),
          Text(value, style: AppTypography.body(14, weight: FontWeight.bold)),
        ],
      ),
    );
  }
}
