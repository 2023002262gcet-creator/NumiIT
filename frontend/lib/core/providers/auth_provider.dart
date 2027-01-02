import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:dio/dio.dart';
import '../../shared/utils/scan_image.dart';
import '../database/scan_repository.dart';
import '../services/api_service.dart';
import '../services/secure_storage_service.dart';
import '../utils/error_formatter.dart';

class AuthState {
  final bool isAuthenticated;
  final int? internalUserId;
  final String? mobileNumber;
  final String? email;
  final String? displayName;
  final String? photoUrl;
  final String role;
  final String? ssoProvider;
  final bool isLoading;
  final String? error;

  const AuthState({
    this.isAuthenticated = false,
    this.internalUserId,
    this.mobileNumber,
    this.email,
    this.displayName,
    this.photoUrl,
    this.role = 'user',
    this.ssoProvider,
    this.isLoading = false,
    this.error,
  });

  bool get isAdmin => role == 'admin';

  AuthState copyWith({
    bool? isAuthenticated,
    int? internalUserId,
    String? mobileNumber,
    String? email,
    String? displayName,
    String? photoUrl,
    String? role,
    String? ssoProvider,
    bool? isLoading,
    String? error,
  }) {
    return AuthState(
      isAuthenticated: isAuthenticated ?? this.isAuthenticated,
      internalUserId: internalUserId ?? this.internalUserId,
      mobileNumber: mobileNumber ?? this.mobileNumber,
      email: email ?? this.email,
      displayName: displayName ?? this.displayName,
      photoUrl: photoUrl ?? this.photoUrl,
      role: role ?? this.role,
      ssoProvider: ssoProvider ?? this.ssoProvider,
      isLoading: isLoading ?? this.isLoading,
      error: error,
    );
  }
}

class AuthNotifier extends StateNotifier<AuthState> {
  AuthNotifier(this._ref) : super(const AuthState(isLoading: true)) {
    _loadAuth();
  }

  static const Duration _inactivityTimeout = Duration(days: 5);
  static const Duration _refreshInterval = Duration(hours: 1);

  final Ref _ref;
  int _sessionEpoch = 0;
  DateTime? _lastRefreshAt;

  SecureStorageService get _secureStorage => _ref.read(secureStorageProvider);
  ApiService get _api => _ref.read(apiServiceProvider);

  Future<void> _loadAuth() async {
    final epoch = _sessionEpoch;
    state = state.copyWith(isLoading: true, error: null);
    try {
      final token = await _secureStorage.getAuthToken();
      if (!mounted || epoch != _sessionEpoch) return;

      if (token == null || token.isEmpty) {
        state = const AuthState(isLoading: false);
        return;
      }

      // Enforce 5-day inactivity timeout (only logs out if app was unused for >= 5 days).
      final lastActive = await _secureStorage.getLastActiveAt();
      if (!mounted || epoch != _sessionEpoch) return;
      if (lastActive != null &&
          DateTime.now().difference(lastActive) >= _inactivityTimeout) {
        await logout();
        return;
      }
      await _secureStorage.saveLastActiveNow();
      if (!mounted || epoch != _sessionEpoch) return;

      // 1. Restore cached session immediately from local storage (instant startup,
      //    never logs the user out due to slow network or cold backend startup).
      final cachedId = await _secureStorage.getUserId();
      final cachedRole = await _secureStorage.getUserRole() ?? 'user';
      final cachedEmail = await _secureStorage.getUserEmail() ?? '';
      final cachedMobile = await _secureStorage.getUserMobile();
      final cachedName = await _secureStorage.getUserName() ??
          (cachedEmail.isNotEmpty ? cachedEmail.split('@').first : 'Researcher');
      final cachedSso = await _secureStorage.getSsoProvider();
      if (!mounted || epoch != _sessionEpoch) return;

      if (cachedId != null || cachedEmail.isNotEmpty || (cachedMobile != null && cachedMobile.isNotEmpty)) {
        state = AuthState(
          isAuthenticated: true,
          internalUserId: cachedId,
          mobileNumber: cachedMobile,
          email: cachedEmail,
          displayName: cachedName,
          photoUrl: null,
          role: cachedRole,
          ssoProvider: cachedSso,
          isLoading: false,
        );
        // Validate & refresh profile silently in background without blocking UI.
        _refreshProfileInBackground(token, epoch);
        return;
      }

      // Token exists with no cached profile yet — fetch profile once.
      await _refreshProfileInBackground(token, epoch, clearOnFailureWithoutCache: true);
      return;
    } catch (e) {
      if (kDebugMode) {
        print('SecureStorage read failure: $e');
      }
    }

    if (mounted && epoch == _sessionEpoch) {
      state = const AuthState(isLoading: false);
    }
  }

  Future<void> _refreshProfileInBackground(
    String token,
    int epoch, {
    bool clearOnFailureWithoutCache = false,
  }) async {
    try {
      final userProfile = await _api.getCurrentUser(token);
      if (!mounted || epoch != _sessionEpoch) return;

      // Extend JWT via sliding-window refresh if supported by backend.
      String activeToken = token;
      try {
        final refreshed = await _api.refreshToken(token);
        if (refreshed.isNotEmpty) {
          activeToken = refreshed;
          _lastRefreshAt = DateTime.now();
        }
      } catch (_) {}
      if (!mounted || epoch != _sessionEpoch) return;

      final id = userProfile['id'] as int?;
      final email = userProfile['email'] as String? ?? '';
      final mobile = userProfile['mobile_number'] as String?;
      final name = userProfile['name'] as String? ??
          (email.isNotEmpty ? email.split('@').first : 'User');
      final role = userProfile['role'] as String? ?? 'user';
      final sso = userProfile['sso_provider'] as String?;

      if (id != null) {
        await _secureStorage.saveSession(
          token: activeToken,
          userId: id,
          role: role,
          email: email,
          mobile: mobile,
          name: name,
          ssoProvider: sso,
        );
      }

      if (!mounted || epoch != _sessionEpoch) return;
      state = AuthState(
        isAuthenticated: true,
        internalUserId: id,
        mobileNumber: mobile,
        email: email,
        displayName: name,
        photoUrl: null,
        role: role,
        ssoProvider: sso,
        isLoading: false,
      );
    } catch (e) {
      if (kDebugMode) {
        print('Background auth profile refresh error: $e');
      }
      if (!mounted || epoch != _sessionEpoch) return;
      final statusCode = e is DioException ? e.response?.statusCode : null;
      final isUnauthorized = statusCode == 401 || statusCode == 403;

      // Only log out when the server explicitly rejects the token (401/403).
      // Transient timeouts / offline startup keep the local session intact.
      if (isUnauthorized) {
        _sessionEpoch++;
        await _secureStorage.clearSession();
        clearScanImageCache();
        ScanRepository.clearInMemoryCache();
        if (mounted) {
          state = const AuthState(isLoading: false);
        }
      } else if (clearOnFailureWithoutCache && !state.isAuthenticated) {
        state = const AuthState(isLoading: false);
      }
    }
  }

  // -- Mobile Number Login --------------------------------------------------

  Future<bool> loginWithMobile(String mobileNumber, String password) async {
    final epoch = ++_sessionEpoch;
    state = state.copyWith(isLoading: true, error: null);
    try {
      final token = await _api.loginWithMobile(mobileNumber, password);
      final userProfile = await _api.getCurrentUser(token);
      if (!mounted || epoch != _sessionEpoch) return false;
      final id = userProfile['id'] as int? ?? 0;
      final role = userProfile['role'] as String? ?? 'user';
      final cleanEmail = userProfile['email'] as String? ?? '';
      final mobile = userProfile['mobile_number'] as String? ?? mobileNumber;
      final name = userProfile['name'] as String? ?? 'Researcher';

      await _secureStorage.saveSession(
        token: token,
        userId: id,
        role: role,
        email: cleanEmail,
        mobile: mobile,
        name: name,
      );
      if (!mounted || epoch != _sessionEpoch) return false;
      _lastRefreshAt = DateTime.now();

      state = AuthState(
        isAuthenticated: true,
        internalUserId: id,
        mobileNumber: mobile,
        email: cleanEmail,
        displayName: name,
        photoUrl: null,
        role: role,
        isLoading: false,
      );
      return true;
    } catch (e) {
      if (!mounted || epoch != _sessionEpoch) return false;
      final errorMsg = _extractErrorMessage(e);
      state = state.copyWith(isLoading: false, error: errorMsg);
      return false;
    }
  }

  // -- Standard Email & SSO Operations --------------------------------------

  Future<bool> login(String email, String password) async {
    final cleanEmail = email.trim().toLowerCase();
    if (cleanEmail.isEmpty || password.length < 6) return false;

    final epoch = ++_sessionEpoch;
    state = state.copyWith(isLoading: true, error: null);
    try {
      final token = await _api.login(cleanEmail, password);
      final userProfile = await _api.getCurrentUser(token);
      if (!mounted || epoch != _sessionEpoch) return false;
      final id = userProfile['id'] as int? ?? 0;
      final name = userProfile['name'] as String? ?? cleanEmail.split('@').first;
      final role = userProfile['role'] as String? ?? 'user';
      final mobile = userProfile['mobile_number'] as String?;
      final sso = userProfile['sso_provider'] as String?;

      await _secureStorage.saveSession(
        token: token,
        userId: id,
        role: role,
        email: cleanEmail,
        mobile: mobile,
        name: name,
        ssoProvider: sso,
      );
      if (!mounted || epoch != _sessionEpoch) return false;
      _lastRefreshAt = DateTime.now();

      state = AuthState(
        isAuthenticated: true,
        internalUserId: id,
        mobileNumber: mobile,
        email: cleanEmail,
        displayName: name,
        photoUrl: null,
        role: role,
        ssoProvider: sso,
        isLoading: false,
      );
      return true;
    } catch (e) {
      if (!mounted || epoch != _sessionEpoch) return false;
      final errorMsg = _extractErrorMessage(e);
      state = state.copyWith(isLoading: false, error: errorMsg);
      return false;
    }
  }

  Future<bool> register(
    String name,
    String email,
    String password, {
    String? mobileNumber,
  }) async {
    final cleanEmail = email.trim().toLowerCase();
    final cleanName = name.trim();
    final cleanMobile = mobileNumber?.trim();
    if (cleanEmail.isEmpty || password.length < 8 || cleanName.isEmpty) {
      state = state.copyWith(
        error: 'Please enter a valid name, email, and password (at least 8 characters).',
      );
      return false;
    }

    final epoch = ++_sessionEpoch;
    state = state.copyWith(isLoading: true, error: null);
    try {
      final token = await _api.register(
        cleanName,
        cleanEmail,
        password,
        mobileNumber: (cleanMobile != null && cleanMobile.isNotEmpty) ? cleanMobile : null,
      );
      final userProfile = await _api.getCurrentUser(token);
      if (!mounted || epoch != _sessionEpoch) return false;
      final id = userProfile['id'] as int? ?? 0;
      final role = userProfile['role'] as String? ?? 'user';
      final mobile = userProfile['mobile_number'] as String?;

      await _secureStorage.saveSession(
        token: token,
        userId: id,
        role: role,
        email: cleanEmail,
        mobile: mobile,
        name: cleanName,
      );
      if (!mounted || epoch != _sessionEpoch) return false;
      _lastRefreshAt = DateTime.now();

      state = AuthState(
        isAuthenticated: true,
        internalUserId: id,
        mobileNumber: mobile,
        email: cleanEmail,
        displayName: cleanName,
        photoUrl: null,
        role: role,
        isLoading: false,
      );
      return true;
    } catch (e) {
      if (!mounted || epoch != _sessionEpoch) return false;
      final errorMsg = _extractErrorMessage(e);
      state = state.copyWith(isLoading: false, error: errorMsg);
      return false;
    }
  }

  Future<bool> loginWithGoogle() async {
    final epoch = ++_sessionEpoch;
    try {
      final googleSignIn = GoogleSignIn(
        clientId: const String.fromEnvironment('GOOGLE_CLIENT_ID', defaultValue: '347777432422-561d2jndftafgplavfeimck4j8v2ahmc.apps.googleusercontent.com'),
      );
      
      final GoogleSignInAccount? googleUser = await googleSignIn.signIn();
      if (googleUser == null || !mounted || epoch != _sessionEpoch) return false;

      final GoogleSignInAuthentication googleAuth = await googleUser.authentication;
      final idToken = googleAuth.idToken;
      if (idToken == null || !mounted || epoch != _sessionEpoch) return false;

      state = state.copyWith(isLoading: true, error: null);
      final token = await _api.loginWithGoogleSSO(idToken);
      final userProfile = await _api.getCurrentUser(token);
      if (!mounted || epoch != _sessionEpoch) return false;
      final id = userProfile['id'] as int? ?? 0;
      final cleanGmail = userProfile['email'] as String? ?? googleUser.email;
      final name = userProfile['name'] as String? ?? cleanGmail.split('@').first;
      final role = userProfile['role'] as String? ?? 'user';
      final mobile = userProfile['mobile_number'] as String?;
      final sso = userProfile['sso_provider'] as String?;

      await _secureStorage.saveSession(
        token: token,
        userId: id,
        role: role,
        email: cleanGmail,
        mobile: mobile,
        name: name,
        ssoProvider: sso,
      );
      if (!mounted || epoch != _sessionEpoch) return false;
      _lastRefreshAt = DateTime.now();

      state = AuthState(
        isAuthenticated: true,
        internalUserId: id,
        mobileNumber: mobile,
        email: cleanGmail,
        displayName: name,
        photoUrl: null,
        role: role,
        ssoProvider: sso,
        isLoading: false,
      );
      return true;
    } catch (e) {
      if (!mounted || epoch != _sessionEpoch) return false;
      final errorMsg = _extractErrorMessage(e);
      state = state.copyWith(isLoading: false, error: errorMsg);
      return false;
    }
  }

  Future<void> recordActivityAndCheckTimeout() async {
    if (!state.isAuthenticated) return;
    final lastActive = await _secureStorage.getLastActiveAt();
    if (!mounted || !state.isAuthenticated) return;
    if (lastActive != null &&
        DateTime.now().difference(lastActive) >= _inactivityTimeout) {
      await logout();
      return;
    }
    await _secureStorage.saveLastActiveNow();
    final needsRefresh = _lastRefreshAt == null ||
        DateTime.now().difference(_lastRefreshAt!) >= _refreshInterval;
    if (needsRefresh) {
      final token = await _secureStorage.getAuthToken();
      if (token != null && token.isNotEmpty && mounted && state.isAuthenticated) {
        _refreshProfileInBackground(token, _sessionEpoch);
      }
    }
  }

  Future<void> logout() async {
    _sessionEpoch++;
    _lastRefreshAt = null;
    // Best-effort remote revocation without blocking offline logout.
    _api.logout();
    try {
      await GoogleSignIn().signOut();
    } catch (_) {}
    await _secureStorage.clearSession();
    clearScanImageCache();
    ScanRepository.clearInMemoryCache();
    if (mounted) {
      state = const AuthState();
    }
  }

  String _extractErrorMessage(dynamic e) {
    if (e is DioException && e.response?.statusCode == 401) {
      return 'Incorrect credentials. Please verify and try again.';
    }
    if (e is DioException && e.response?.statusCode == 403) {
      final data = e.response?.data;
      if (data is Map && data['detail'] != null) {
        final detail = data['detail'].toString().trim();
        if (detail.isNotEmpty && detail.length <= 160) return detail;
      }
      return 'This account is not permitted to sign in here.';
    }
    return AppErrorFormatter.format(e is Object ? e : Exception('Unknown'), isAdmin: false).message;
  }
}

final authProvider = StateNotifierProvider<AuthNotifier, AuthState>((ref) => AuthNotifier(ref));
