import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/api_service.dart';

class AuthState {
  final bool isAuthenticated;
  final String? email;
  final String? displayName;
  final String? photoUrl;
  final String? otpCode; // Saved OTP code in state for verification

  const AuthState({
    this.isAuthenticated = false,
    this.email,
    this.displayName,
    this.photoUrl,
    this.otpCode,
  });

  /// Use [clearOtp] = true to explicitly set otpCode to null.
  AuthState copyWith({
    bool? isAuthenticated,
    String? email,
    String? displayName,
    String? photoUrl,
    String? otpCode,
    bool clearOtp = false,
  }) {
    return AuthState(
      isAuthenticated: isAuthenticated ?? this.isAuthenticated,
      email: email ?? this.email,
      displayName: displayName ?? this.displayName,
      photoUrl: photoUrl ?? this.photoUrl,
      // If clearOtp is true, force null; otherwise fall back to existing
      otpCode: clearOtp ? null : (otpCode ?? this.otpCode),
    );
  }
}

class AuthNotifier extends StateNotifier<AuthState> {
  AuthNotifier(this._ref) : super(const AuthState()) {
    _loadAuth();
  }

  final Ref _ref;

  static const _keyIsAuth = 'auth_is_authenticated';
  static const _keyEmail = 'auth_email';
  static const _keyName = 'auth_name';

  Future<void> _loadAuth() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('auth_token');
    final isAuth = prefs.getBool(_keyIsAuth) ?? false;

    if (isAuth && token != null && token.isNotEmpty) {
      try {
        final userProfile = await _ref.read(apiServiceProvider).getCurrentUser();
        final email = userProfile['email'] as String? ?? prefs.getString(_keyEmail) ?? '';
        final name = userProfile['name'] as String? ?? prefs.getString(_keyName) ?? '';

        state = AuthState(
          isAuthenticated: true,
          email: email,
          displayName: name,
          photoUrl: 'https://api.dicebear.com/7.x/bottts/svg?seed=$name',
        );
      } catch (e) {
        if (kDebugMode) {
          print('Load auth profile error: $e');
        }
        // Token invalid / expired — log out silently
        await logout();
      }
    } else {
      state = const AuthState();
    }
  }

  /// Returns null on success, or an error message string on failure.
  Future<String?> login(String email, String password) async {
    final cleanEmail = email.trim().toLowerCase();
    final cleanPassword = password.trim();
    if (cleanEmail.isEmpty || cleanPassword.length < 6) {
      return 'Email and password (min 6 characters) are required.';
    }

    try {
      final token = await _ref.read(apiServiceProvider).login(cleanEmail, cleanPassword);

      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('auth_token', token);
      await prefs.setBool(_keyIsAuth, true);

      // Fetch user details
      final userProfile = await _ref.read(apiServiceProvider).getCurrentUser();
      final name = userProfile['name'] as String? ?? cleanEmail.split('@').first;

      await prefs.setString(_keyEmail, cleanEmail);
      await prefs.setString(_keyName, name);

      state = AuthState(
        isAuthenticated: true,
        email: cleanEmail,
        displayName: name,
        photoUrl: 'https://api.dicebear.com/7.x/bottts/svg?seed=$name',
      );
      return null; // success
    } on AuthException catch (e) {
      if (kDebugMode) print('Login error: $e');
      return e.message;
    } catch (e) {
      if (kDebugMode) print('Login unexpected error: $e');
      return 'An unexpected error occurred. Please try again.';
    }
  }

  /// Returns null on success, or an error message string on failure.
  Future<String?> register(String name, String email, String password) async {
    final cleanEmail = email.trim().toLowerCase();
    final cleanName = name.trim();
    final cleanPassword = password.trim();
    if (cleanEmail.isEmpty || cleanPassword.length < 6 || cleanName.isEmpty) {
      return 'All fields are required (password min 6 characters).';
    }

    try {
      final token =
          await _ref.read(apiServiceProvider).register(cleanName, cleanEmail, cleanPassword);

      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('auth_token', token);
      await prefs.setBool(_keyIsAuth, true);
      await prefs.setString(_keyEmail, cleanEmail);
      await prefs.setString(_keyName, cleanName);

      state = AuthState(
        isAuthenticated: true,
        email: cleanEmail,
        displayName: cleanName,
        photoUrl: 'https://api.dicebear.com/7.x/bottts/svg?seed=$cleanName',
      );
      return null; // success
    } on AuthException catch (e) {
      if (kDebugMode) print('Register error: $e');
      return e.message;
    } catch (e) {
      if (kDebugMode) print('Register unexpected error: $e');
      return 'An unexpected error occurred. Please try again.';
    }
  }

  Future<String> generateAndSendOtp(String email) async {
    // Generate random 6-digit OTP
    final random = Random();
    final otp = (100000 + random.nextInt(900000)).toString();
    state = state.copyWith(otpCode: otp);
    return otp;
  }

  bool verifyOtp(String enteredOtp) {
    return state.otpCode != null && state.otpCode == enteredOtp.trim();
  }

  /// Resets password via backend API. Returns null on success, error string on failure.
  Future<String?> resetPassword(String email, String newPassword) async {
    final cleanEmail = email.trim().toLowerCase();
    final cleanPassword = newPassword.trim();
    if (cleanEmail.isEmpty || cleanPassword.length < 6) {
      return 'Password must be at least 6 characters.';
    }

    try {
      await _ref.read(apiServiceProvider).resetPassword(cleanEmail, cleanPassword);
      // Clear the OTP from state now that reset is complete
      state = state.copyWith(clearOtp: true);
      return null; // success
    } on AuthException catch (e) {
      if (kDebugMode) print('Reset password error: $e');
      return e.message;
    } catch (e) {
      if (kDebugMode) print('Reset password unexpected error: $e');
      return 'Failed to reset password. Please try again.';
    }
  }

  /// Returns null on success, or an error message string on failure.
  Future<String?> loginWithGoogle(String gmail) async {
    final cleanGmail = gmail.trim().toLowerCase();
    if (!cleanGmail.contains('@')) return 'Invalid email address.';

    final namePart = cleanGmail.split('@').first;
    final displayName = namePart.isNotEmpty
        ? namePart[0].toUpperCase() + namePart.substring(1)
        : 'User';

    // Step 1: Try to log in with mock Google password
    final loginError = await login(cleanGmail, 'google_auth_mock');
    if (loginError == null) return null; // Already registered via Google

    // Step 2: Try to register (new Google user)
    final registerError = await register(displayName, cleanGmail, 'google_auth_mock');
    if (registerError == null) return null;

    // Step 3: If register failed because user already exists with a different password
    // (non-Google account), show a clear message
    if (registerError.contains('already exists')) {
      return 'An account with this email already exists. Please log in with your password instead.';
    }

    return registerError;
  }

  Future<void> logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('auth_token');
    await prefs.remove(_keyIsAuth);
    await prefs.remove(_keyEmail);
    await prefs.remove(_keyName);

    state = const AuthState();
  }
}

final authProvider = StateNotifierProvider<AuthNotifier, AuthState>((ref) => AuthNotifier(ref));
