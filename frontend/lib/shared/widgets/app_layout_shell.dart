import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/app_colors.dart';
import 'app_bottom_nav.dart';
import 'web_nav_bar.dart';
import 'app_drawer.dart';
import 'app_header.dart';

class AppLayoutShell extends ConsumerStatefulWidget {
  const AppLayoutShell({super.key, required this.child, required this.uri});

  final Widget child;
  final String uri;

  @override
  ConsumerState<AppLayoutShell> createState() => _AppLayoutShellState();
}

class _AppLayoutShellState extends ConsumerState<AppLayoutShell> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  DateTime? _lastBackPressedAt;

  void _handleBackNavigation(BuildContext context, String uri) {
    // 1. Close open drawer first instead of navigating away.
    if (_scaffoldKey.currentState?.isDrawerOpen ?? false) {
      _scaffoldKey.currentState?.closeDrawer();
      return;
    }

    // 2. If there is a previous page on the route stack, pop back to it (keeps state).
    if (context.canPop()) {
      context.pop();
      return;
    }

    // 3. Sensible parent route fallbacks so Back never kills the app from inner screens.
    if (uri.startsWith('/admin-dashboard')) {
      context.go('/settings');
      return;
    }
    if (uri.startsWith('/result') || uri.startsWith('/paired-result')) {
      context.go('/history');
      return;
    }
    if (uri.startsWith('/detection') || uri.startsWith('/paired-detection')) {
      context.go('/camera');
      return;
    }
    if (!uri.startsWith('/home')) {
      context.go('/home');
      return;
    }

    // 4. On /home: double-press Back within 2s to exit (never returns to /login or logs out).
    final now = DateTime.now();
    if (_lastBackPressedAt == null ||
        now.difference(_lastBackPressedAt!) > const Duration(seconds: 2)) {
      _lastBackPressedAt = now;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('Press back again to exit'),
            duration: Duration(seconds: 2),
          ),
        );
      return;
    }
    SystemNavigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    final uri = widget.uri;
    final child = widget.child;
    final isWide = MediaQuery.sizeOf(context).width > 600;

    // If it's the camera screen on mobile, we render it full screen without headers/footers
    if (uri.startsWith('/camera') && !isWide) {
      return PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _handleBackNavigation(context, uri);
        },
        child: child,
      );
    }

    // Determine active tab name for WebNavBar
    String activeTab = 'home';
    if (uri.startsWith('/history')) {
      activeTab = 'history';
    } else if (uri.startsWith('/encyclopedia')) {
      activeTab = 'encyclopedia';
    } else if (uri.startsWith('/statistics')) {
      activeTab = 'statistics';
    } else if (uri.startsWith('/settings')) {
      activeTab = 'settings';
    } else if (uri.startsWith('/admin-dashboard')) {
      activeTab = 'admin-dashboard';
    }

    // Determine current index for AppBottomNav
    int bottomNavIndex = 0;
    if (uri.startsWith('/home')) {
      bottomNavIndex = 0;
    } else if (uri.startsWith('/camera')) {
      bottomNavIndex = 1;
    } else if (uri.startsWith('/history')) {
      bottomNavIndex = 2;
    } else if (uri.startsWith('/settings') || uri.startsWith('/admin-dashboard')) {
      bottomNavIndex = 3;
    } else if (uri.startsWith('/encyclopedia')) {
      bottomNavIndex = 0;
    } else if (uri.startsWith('/statistics')) {
      bottomNavIndex = 0;
    }

    // Check if bottom nav should be visible on mobile
    final showBottomNav = !isWide && (
      uri.startsWith('/home') ||
      uri.startsWith('/history') ||
      uri.startsWith('/settings') ||
      uri.startsWith('/encyclopedia') ||
      uri.startsWith('/statistics') ||
      uri.startsWith('/admin-dashboard')
    );

    // Determine if we should show a common AppBar on mobile
    // We don't show the common AppBar on /home and /history because they have custom Slivers with search/greeting
    final showCommonAppBar = !isWide && (
      uri.startsWith('/settings') ||
      uri.startsWith('/encyclopedia') ||
      uri.startsWith('/statistics') ||
      uri.startsWith('/profile') ||
      uri.startsWith('/admin-dashboard')
    );

    // Get Title for the common AppBar
    String appBarTitle = 'NumiIT';
    if (uri.startsWith('/settings')) {
      appBarTitle = 'Settings';
    } else if (uri.startsWith('/encyclopedia')) {
      appBarTitle = 'Coin Encyclopedia';
    } else if (uri.startsWith('/statistics')) {
      appBarTitle = 'Statistics';
    } else if (uri.startsWith('/result')) {
      appBarTitle = 'Scan Result';
    } else if (uri.startsWith('/profile')) {
      appBarTitle = 'Researcher Profile';
    } else if (uri.startsWith('/admin-dashboard')) {
      appBarTitle = 'Admin Console';
    }

    final isDark = Theme.of(context).brightness == Brightness.dark;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _handleBackNavigation(context, uri);
      },
      child: Scaffold(
        key: _scaffoldKey,
        backgroundColor: isDark ? AppColors.primaryDark : AppColors.surface,
        drawer: const AppNavigationDrawer(),
        appBar: isWide
            ? PreferredSize(
                preferredSize: const Size.fromHeight(72),
                child: WebNavBar(activeTab: activeTab),
              )
            : (showCommonAppBar
                ? AppHeader(
                    title: appBarTitle,
                    showAvatar: !uri.startsWith('/profile'),
                    leading: uri.startsWith('/admin-dashboard')
                        ? IconButton(
                            icon: Icon(
                              Icons.arrow_back,
                              color: isDark ? Colors.white : AppColors.textPrimary,
                            ),
                            tooltip: 'Back to Settings',
                            onPressed: () {
                              if (context.canPop()) {
                                context.pop();
                              } else {
                                context.go('/settings');
                              }
                            },
                          )
                        : null,
                  )
                : null),
        bottomNavigationBar: showBottomNav ? AppBottomNav(currentIndex: bottomNavIndex) : null,
        body: Center(
          child: Container(
            constraints: BoxConstraints(
              maxWidth: isWide ? 1100 : double.infinity,
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}
