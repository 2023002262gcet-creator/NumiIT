import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_typography.dart';
import '../../core/providers/auth_provider.dart';
import '../../core/providers/backend_status_provider.dart';

class AppHeader extends ConsumerWidget implements PreferredSizeWidget {
  const AppHeader({
    super.key,
    required this.title,
    this.actions,
    this.showAvatar = true,
    this.leading,
  });

  final String title;
  final List<Widget>? actions;
  final bool showAvatar;
  final Widget? leading;

  @override
  Size get preferredSize => const Size.fromHeight(60);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authProvider);
    final backendStatus = ref.watch(backendStatusProvider);
    final isChecking = backendStatus.isLoading && !backendStatus.hasValue;
    final isConnected = backendStatus.value ?? false;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final statusColor = isChecking
        ? Colors.amber
        : (isConnected ? Colors.green : Colors.redAccent);
    final statusLabel = isChecking
        ? 'Checking...'
        : (isConnected ? 'Online' : 'Offline');

    return AppBar(
      backgroundColor: isDark ? AppColors.primaryDark : Colors.white,
      elevation: 0,
      titleSpacing: 4,
      leadingWidth: 48,
      leading: leading ??
          (context.canPop() || title == 'Admin Console'
              ? IconButton(
                  icon: Icon(
                    Icons.arrow_back,
                    color: isDark ? Colors.white : AppColors.textPrimary,
                    size: 22,
                  ),
                  tooltip: 'Back',
                  onPressed: () {
                    if (context.canPop()) {
                      context.pop();
                    } else {
                      context.go('/settings');
                    }
                  },
                )
              : IconButton(
                  icon: Icon(
                    Icons.menu,
                    color: isDark ? Colors.white : AppColors.textPrimary,
                    size: 22,
                  ),
                  onPressed: () {
                    Scaffold.of(context).openDrawer();
                  },
                )),
      title: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.display(
                17,
                color: isDark ? Colors.white : AppColors.textPrimary,
                weight: FontWeight.bold,
              ),
            ),
          ),
          // Server status pill: strictly Admin-only (tap to recheck immediately)
          if (auth.isAdmin) ...[
            const SizedBox(width: 6),
            InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => ref.invalidate(backendStatusProvider),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: statusColor,
                    width: 1,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: statusColor,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      statusLabel,
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                        color: statusColor,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
      centerTitle: true,
      actions: actions ??
          (showAvatar
              ? [
                  IconButton(
                    icon: CircleAvatar(
                      radius: 15,
                      backgroundColor: auth.isAuthenticated
                          ? (auth.isAdmin ? Colors.amber : AppColors.accent)
                          : AppColors.accent.withValues(alpha: 0.2),
                      foregroundColor: auth.isAuthenticated
                          ? AppColors.primaryDark
                          : AppColors.accent,
                      child: auth.isAuthenticated && auth.displayName?.isNotEmpty == true
                          ? Text(
                              auth.displayName![0].toUpperCase(),
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 11),
                            )
                          : const Icon(Icons.person, size: 16),
                    ),
                    onPressed: () => context.go('/profile'),
                  ),
                  const SizedBox(width: 4),
                ]
              : null),
    );
  }
}
