import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'l10n/app_localizations.dart';
import 'core/constants/app_colors.dart';
import 'core/constants/app_typography.dart';
import 'core/models/scan_result.dart';
import 'core/providers/settings_provider.dart';
import 'features/camera/camera_screen.dart';
import 'features/detection/detection_screen.dart';
import 'features/detection/paired_detection_screen.dart';
import 'features/encyclopedia/encyclopedia_screen.dart';
import 'features/history/history_screen.dart';
import 'features/home/home_screen.dart';
import 'features/result/result_screen.dart';
import 'features/result/paired_result_screen.dart';
import 'features/settings/settings_screen.dart';
import 'features/splash/splash_screen.dart';
import 'features/statistics/statistics_screen.dart';
import 'features/auth/auth_screen.dart';
import 'features/profile/profile_screen.dart';
import 'features/profile/admin_dashboard_screen.dart';
import 'core/providers/auth_provider.dart';
import 'shared/widgets/app_layout_shell.dart';

final _rootNavigatorKey = GlobalKey<NavigatorState>();
final _shellNavigatorKey = GlobalKey<NavigatorState>();

String? _safeInternalRedirect(String? destination) {
  if (destination == null || destination.isEmpty) return null;
  final uri = Uri.tryParse(destination);
  if (uri == null ||
      uri.hasScheme ||
      uri.hasAuthority ||
      !uri.path.startsWith('/') ||
      uri.path.startsWith('//')) {
    return null;
  }
  return uri.toString();
}

class AuthRouterListenable extends ChangeNotifier {
  AuthRouterListenable(Ref ref) {
    ref.listen<AuthState>(authProvider, (previous, next) {
      if (previous?.isAuthenticated != next.isAuthenticated ||
          previous?.isLoading != next.isLoading ||
          previous?.role != next.role) {
        notifyListeners();
      }
    });
  }
}

final routerProvider = Provider<GoRouter>((ref) {
  final refreshListenable = AuthRouterListenable(ref);

  return GoRouter(
    navigatorKey: _rootNavigatorKey,
    refreshListenable: refreshListenable,
    initialLocation: '/',
    redirect: (context, state) {
      final auth = ref.read(authProvider);
      final location = state.matchedLocation;
      final isLoggingIn = location == '/login';
      final isSplash = location == '/';

      // 1. While initial session is loading from secure storage, avoid preemptive redirects
      if (auth.isLoading) {
        return null;
      }

      // 2. Unauthenticated Guard:
      // Strictly prevent unauthenticated access to coin scanning, history, settings, or any protected route
      if (!auth.isAuthenticated) {
        if (!isLoggingIn && !isSplash) {
          return Uri(
            path: '/login',
            queryParameters: {'redirect': state.uri.toString()},
          ).toString();
        }
        return null;
      }

      // 3. Authenticated Guard:
      // Redirect authenticated users straight from / (splash) or /login to /home
      if (isLoggingIn || isSplash) {
        final destination =
            _safeInternalRedirect(state.uri.queryParameters['redirect']);
        return destination == '/login' || destination == '/'
            ? '/home'
            : destination ?? '/home';
      }

      // 4. Role Guard:
      // /admin-dashboard is strictly reserved for Admin accounts
      if (location == '/admin-dashboard' && !auth.isAdmin) {
        return '/home';
      }

      return null;
    },
    routes: [
      GoRoute(path: '/', builder: (_, __) => const SplashScreen()),
      GoRoute(
        path: '/login',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (_, state) {
          final queryRedirect =
              _safeInternalRedirect(state.uri.queryParameters['redirect']);
          final extra = state.extra;
          if (extra is Map<String, dynamic>) {
            return AuthScreen(
              redirectTo:
                  _safeInternalRedirect(extra['redirect'] as String?) ??
                      queryRedirect,
              initialTab: extra['tab'] as int? ?? 0,
            );
          }
          return AuthScreen(
            redirectTo: _safeInternalRedirect(extra as String?) ?? queryRedirect,
          );
        },
      ),
      ShellRoute(
        navigatorKey: _shellNavigatorKey,
        builder: (context, state, child) {
          return AppLayoutShell(uri: state.uri.toString(), child: child);
        },
        routes: [
          GoRoute(path: '/home', builder: (_, __) => const HomeScreen()),
          GoRoute(path: '/camera', builder: (_, __) => const CameraScreen()),
          GoRoute(
            path: '/detection',
            builder: (_, state) {
              final extra = state.extra;
              // New format: {'path': '...', 'mode': 'coin'|'character'}
              // or batch:   {'paths': [...], 'mode': '...'}
              if (extra is Map<String, dynamic>) {
                final mode = extra['mode'] as String? ?? 'coin';
                final paths = extra['paths'] as List<String>?;
                final singlePath = extra['path'] as String?;
                if (paths != null) {
                  return DetectionScreen(imagePaths: paths, scanMode: mode);
                }
                return DetectionScreen(imagePath: singlePath ?? '', scanMode: mode);
              }
              // Legacy formats
              if (extra is List<String>) {
                return DetectionScreen(imagePaths: extra);
              }
              return DetectionScreen(imagePath: extra as String? ?? '');
            },
          ),
          GoRoute(
            path: '/paired-detection',
            builder: (_, state) {
              final extra = state.extra;
              if (extra is Map<String, dynamic>) {
                final obverse = extra['obverse'] as String? ?? '';
                final reverse = extra['reverse'] as String? ?? '';
                final useGenealogy = extra['useGenealogy'] as bool? ?? true;
                return PairedDetectionScreen(
                  obversePath: obverse,
                  reversePath: reverse,
                  useGenealogy: useGenealogy,
                );
              }
              return const PairedDetectionScreen(obversePath: '', reversePath: '');
            },
          ),
          GoRoute(
            path: '/result',
            builder: (_, state) {
              final extra = state.extra;
              if (extra is ScanResult) {
                return ResultScreen(scanResult: extra);
              }
              return const ResultScreen();
            },
          ),
          GoRoute(
            path: '/result/:id',
            builder: (_, state) {
              final id = int.tryParse(state.pathParameters['id'] ?? '');
              return ResultScreen(scanId: id);
            },
          ),
          GoRoute(
            path: '/paired-result',
            builder: (_, state) {
              final extra = state.extra;
              if (extra is ScanResult) {
                return PairedResultScreen(scanResult: extra);
              }
              return const PairedResultScreen();
            },
          ),
          GoRoute(
            path: '/paired-result/:id',
            builder: (_, state) {
              final id = int.tryParse(state.pathParameters['id'] ?? '');
              return PairedResultScreen(scanId: id);
            },
          ),
          GoRoute(path: '/history', builder: (_, __) => const HistoryScreen()),
          GoRoute(path: '/settings', builder: (_, __) => const SettingsScreen()),
          GoRoute(
            path: '/encyclopedia',
            builder: (_, __) => const EncyclopediaScreen(),
          ),
          GoRoute(
            path: '/statistics',
            builder: (_, __) => const StatisticsScreen(),
          ),
          GoRoute(
            path: '/profile',
            builder: (_, __) => const ProfileScreen(),
          ),
          GoRoute(
            path: '/admin-dashboard',
            builder: (_, __) => const AdminDashboardScreen(),
          ),
        ],
      ),
    ],
  );
});

class NumiITApp extends ConsumerStatefulWidget {
  const NumiITApp({super.key});

  @override
  ConsumerState<NumiITApp> createState() => _NumiITAppState();
}

class _NumiITAppState extends ConsumerState<NumiITApp> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      ref.read(authProvider.notifier).recordActivityAndCheckTimeout();
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    final router = ref.watch(routerProvider);

    ThemeMode themeMode;
    switch (settings.themeMode) {
      case AppThemeMode.light:
        themeMode = ThemeMode.light;
      case AppThemeMode.dark:
        themeMode = ThemeMode.dark;
      case AppThemeMode.system:
        themeMode = ThemeMode.system;
    }

    return MaterialApp.router(
      title: 'NumiIT',
      debugShowCheckedModeBanner: false,
      themeMode: themeMode,
      locale: settings.locale,
      supportedLocales: const [
        Locale('en'),
        Locale('hi'),
        Locale('gu'),
      ],
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: _buildLightTheme(),
      darkTheme: _buildDarkTheme(),
      routerConfig: router,
    );
  }

  ThemeData _buildLightTheme() {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      scaffoldBackgroundColor: AppColors.surface,
      colorScheme: ColorScheme.fromSeed(
        seedColor: AppColors.accent,
        primary: AppColors.primaryDark,
        surface: AppColors.surface,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: AppColors.surface,
        foregroundColor: AppColors.textPrimary,
        elevation: 0,
        titleTextStyle: AppTypography.display(20),
      ),
      cardTheme: CardThemeData(
        color: AppColors.surfaceCard,
        elevation: 1,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
    );
  }

  ThemeData _buildDarkTheme() {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: AppColors.primaryDark,
      colorScheme: const ColorScheme.dark(
        primary: AppColors.accent,
        surface: AppColors.primaryMid,
        onSurface: Colors.white,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: AppColors.primaryDark,
        foregroundColor: Colors.white,
        elevation: 0,
        titleTextStyle: AppTypography.display(20, color: Colors.white),
      ),
      cardTheme: CardThemeData(
        color: AppColors.primaryMid,
        elevation: 2,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
    );
  }
}
