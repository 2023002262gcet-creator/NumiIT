import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../l10n/app_localizations.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_typography.dart';
import '../../core/providers/auth_provider.dart';

class AppNavigationDrawer extends ConsumerWidget {
  const AppNavigationDrawer({super.key});

  String _maskMobile(String mobile) {
    if (mobile.length < 8) return mobile;
    final prefix = mobile.length > 5 ? mobile.substring(0, 5) : mobile.substring(0, 3);
    final suffix = mobile.substring(mobile.length - 3);
    return '$prefix*****$suffix';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final String displayName = auth.isAuthenticated
        ? (auth.displayName ?? 'Researcher')
        : 'Guest Mode';

    final String displayContact = auth.isAuthenticated
        ? (auth.mobileNumber != null && auth.mobileNumber!.isNotEmpty
            ? _maskMobile(auth.mobileNumber!)
            : (auth.email ?? ''))
        : 'guest@numiit.org';

    return Drawer(
      backgroundColor: isDark ? AppColors.primaryDark : Colors.white,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Drawer Header with Profile & Role Badge
          UserAccountsDrawerHeader(
            decoration: BoxDecoration(
              color: isDark ? AppColors.primaryMid : AppColors.accent.withValues(alpha: 0.12),
            ),
            currentAccountPicture: CircleAvatar(
              backgroundColor: auth.isAuthenticated
                  ? (auth.isAdmin ? Colors.amber : AppColors.accent)
                  : Colors.grey.shade400,
              foregroundColor: AppColors.primaryDark,
              child: Text(
                auth.isAuthenticated && auth.displayName?.isNotEmpty == true
                    ? auth.displayName![0].toUpperCase()
                    : 'U',
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 24),
              ),
            ),
            accountName: Row(
              children: [
                Flexible(
                  child: Text(
                    displayName,
                    style: AppTypography.display(16, color: isDark ? Colors.white : AppColors.textPrimary),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 8),
                if (auth.isAuthenticated)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: auth.isAdmin
                          ? Colors.amber.withValues(alpha: 0.2)
                          : AppColors.accent.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: auth.isAdmin ? Colors.amber : AppColors.accent,
                        width: 1,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          auth.isAdmin ? Icons.security : Icons.school,
                          size: 11,
                          color: auth.isAdmin ? Colors.amber : AppColors.accent,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          auth.isAdmin ? 'Admin' : 'Researcher / User',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            color: auth.isAdmin ? Colors.amber : AppColors.accent,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
            accountEmail: Text(
              displayContact,
              style: AppTypography.body(12, color: AppColors.textSecondary),
            ),
          ),

          // Drawer Navigation Items
          Expanded(
            child: ListView(
              padding: EdgeInsets.zero,
              children: [
                _drawerTile(
                  icon: Icons.home_outlined,
                  label: AppLocalizations.of(context)?.homeDashboard ?? 'Home Dashboard',
                  onTap: () {
                    Navigator.pop(context);
                    context.go('/home');
                  },
                ),
                _drawerTile(
                  icon: Icons.camera_alt_outlined,
                  label: AppLocalizations.of(context)?.scanACoin ?? 'Scan Coin',
                  onTap: () {
                    Navigator.pop(context);
                    context.push('/camera');
                  },
                ),
                _drawerTile(
                  icon: Icons.history,
                  label: AppLocalizations.of(context)?.scanHistory ?? 'Scan History',
                  onTap: () {
                    Navigator.pop(context);
                    context.push('/history');
                  },
                ),
                _drawerTile(
                  icon: Icons.menu_book,
                  label: AppLocalizations.of(context)?.encyclopedia ?? 'Encyclopedia',
                  onTap: () {
                    Navigator.pop(context);
                    context.push('/encyclopedia');
                  },
                ),
                _drawerTile(
                  icon: Icons.bar_chart_outlined,
                  label: AppLocalizations.of(context)?.statistics ?? 'Statistics',
                  onTap: () {
                    Navigator.pop(context);
                    context.push('/statistics');
                  },
                ),
                _drawerTile(
                  icon: Icons.settings_outlined,
                  label: AppLocalizations.of(context)?.settings ?? 'Settings',
                  onTap: () {
                    Navigator.pop(context);
                    context.push('/settings');
                  },
                ),
                _drawerTile(
                  icon: Icons.person_outline,
                  label: AppLocalizations.of(context)?.profile ?? 'Profile',
                  onTap: () {
                    Navigator.pop(context);
                    context.push('/profile');
                  },
                ),
                if (auth.isAdmin) ...[
                  Divider(color: isDark ? Colors.white12 : Colors.black12),
                  _drawerTile(
                    icon: Icons.admin_panel_settings_outlined,
                    label: 'Admin Console',
                    iconColor: Colors.amber,
                    onTap: () {
                      Navigator.pop(context);
                      context.push('/admin-dashboard');
                    },
                  ),
                ],
                Divider(color: isDark ? Colors.white12 : Colors.black12),
                _drawerTile(
                  icon: Icons.info_outline,
                  label: AppLocalizations.of(context)?.aboutNumiIT ?? 'About NumiIT',
                  onTap: () {
                    Navigator.pop(context);
                    _showAboutDialog(context);
                  },
                ),
                _drawerTile(
                  icon: Icons.help_outline,
                  label: AppLocalizations.of(context)?.helpGuide ?? 'Help & Guide',
                  onTap: () {
                    Navigator.pop(context);
                    _showHelpDialog(context);
                  },
                ),
              ],
            ),
          ),

          // Prominent Auth Action Button at bottom
          Padding(
            padding: const EdgeInsets.all(20),
            child: auth.isAuthenticated
                ? OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.redAccent,
                      side: const BorderSide(color: Colors.redAccent),
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: () async {
                      Navigator.pop(context);
                      await ref.read(authProvider.notifier).logout();
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Logged out successfully')),
                        );
                        context.go('/login');
                      }
                    },
                    icon: const Icon(Icons.logout, size: 18),
                    label: Text(
                      AppLocalizations.of(context)?.logOut ?? 'Log Out',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  )
                : ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.accent,
                      foregroundColor: AppColors.primaryDark,
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: () {
                      Navigator.pop(context);
                      context.go('/login');
                    },
                    icon: const Icon(Icons.login, size: 18),
                    label: const Text('Sign In', style: TextStyle(fontWeight: FontWeight.bold)),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _drawerTile({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    Color? iconColor,
  }) {
    return ListTile(
      leading: Icon(icon, color: iconColor ?? AppColors.accent, size: 22),
      title: Text(
        label,
        style: AppTypography.body(14, weight: FontWeight.w500),
      ),
      onTap: onTap,
    );
  }

  void _showAboutDialog(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Theme.of(context).brightness == Brightness.dark
            ? AppColors.primaryMid
            : Colors.white,
        title: Text(AppLocalizations.of(context)?.aboutNumiIT ?? 'About NumiIT', style: AppTypography.display(18)),
        content: Text(
          AppLocalizations.of(context)?.aboutDescription ??
              'NumiIT v1.0.0 is an academic research application designed for automated Indic coin inscription detection, transliteration, and translation. Built for historians, researchers, and numismatic hobbyists.',
          style: AppTypography.body(13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(AppLocalizations.of(context)?.close ?? 'Close', style: const TextStyle(color: AppColors.accent)),
          ),
        ],
      ),
    );
  }

  void _showHelpDialog(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Theme.of(context).brightness == Brightness.dark
            ? AppColors.primaryMid
            : Colors.white,
        title: Text(AppLocalizations.of(context)?.helpGuide ?? 'Help Guide', style: AppTypography.display(18)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _helpRow('', AppLocalizations.of(context)?.helpStep1 ?? '1. Fill the Camera overlay grid frame with the coin.'),
            _helpRow('', AppLocalizations.of(context)?.helpStep2 ?? '2. Provide sufficient even lighting and capture.'),
            _helpRow('', AppLocalizations.of(context)?.helpStep3 ?? '3. Wait for the AI pipeline step milestones.'),
            _helpRow('', AppLocalizations.of(context)?.helpStep4 ?? '4. Explore translations and read historical context.'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(AppLocalizations.of(context)?.gotIt ?? 'Got It', style: const TextStyle(color: AppColors.accent)),
          ),
        ],
      ),
    );
  }

  Widget _helpRow(String step, String text) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (step.isNotEmpty)
            Text('$step ', style: const TextStyle(color: AppColors.accent, fontWeight: FontWeight.bold)),
          Expanded(child: Text(text, style: AppTypography.body(13))),
        ],
      ),
    );
  }
}
