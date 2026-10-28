import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:dio/dio.dart';
import '../services/api_service.dart';
import '../services/secure_storage_service.dart';

class AuthState {
  final bool isAuthenticated;
  final int? internalUserId;
  final String? mobileNumber;
  final String? email;
  final String? displayName;
  final String? photoUrl;
  final String? verificationToken;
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
    this.verificationToken,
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
    String? verificationToken,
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
      verificationToken: verificationToken ?? this.verificationToken,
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

  final Ref _ref;

  SecureStorageService get _secureStorage => _ref.read(secureStorageProvider);
  ApiService get _api => _ref.read(apiServiceProvider);

  Future<void> _loadAuth() async {
    state = state.copyWith(isLoading: true, error: null);
    try {
      final token = await _secureStorage.getAuthToken();

      if (token != null && token.isNotEmpty) {
        try {
          final userProfile = await _api.getCurrentUser(token);
          final id = userProfile['id'] as int?;
          final email = userProfile['email'] as String? ?? '';
          final mobile = userProfile['mobile_number'] as String?;
          final name = userProfile['name'] as String? ?? (email.isNotEmpty ? email.split('@').first : 'User');
          final role = userProfile['role'] as String? ?? 'user';
          final sso = userProfile['sso_provider'] as String?;

          if (id != null) {
            await _secureStorage.saveSession(
              token: token,
              userId: id,
              role: role,
              email: email,
              mobile: mobile,
            );
          }

          state = AuthState(
            isAuthenticated: true,
            internalUserId: id,
            mobileNumber: mobile,
            email: email,
            displayName: name,
            photoUrl: 'https://api.dicebear.com/7.x/bottts/svg?seed=$name',
            role: role,
            ssoProvider: sso,
            isLoading: false,
          );
          return;
        } catch (e) {
          if (kDebugMode) {
            print('Load auth profile error: $e');
          }
          final errorString = e.toString().toLowerCase();
          if (errorString.contains('401') || errorString.contains('403') || errorString.contains('unauthorized')) {
            await logout();
            return;
          }
        }
      }
    } catch (e) {
      if (kDebugMode) {
        print('SecureStorage read failure: $e');
      }
    }

    state = const AuthState(isLoading: false);
  }

  // -- Phase 2 & 4 Mobile Number OTP Operations -----------------------------

  Future<Map<String, dynamic>?> sendOtp(String mobileNumber) async {
    state = state.copyWith(isLoading: true, error: null);
    try {
      final result = await _api.sendOtp(mobileNumber);
      state = state.copyWith(isLoading: false);
      return result;
    } catch (e) {
      final errorMsg = _extractErrorMessage(e);
      state = state.copyWith(isLoading: false, error: errorMsg);
      return null;
    }
  }

  Future<bool> verifyOtp(String mobileNumber, String otp) async {
    state = state.copyWith(isLoading: true, error: null);
    try {
      final token = await _api.verifyOtp(mobileNumber, otp);
      state = state.copyWith(
        isLoading: false,
        verificationToken: token,
      );
      return true;
    } catch (e) {
      final errorMsg = _extractErrorMessage(e);
      state = state.copyWith(isLoading: false, error: errorMsg);
      return false;
    }
  }

  Future<bool> registerWithMobile({
    required String name,
    required String password,
    String? email,
  }) async {
    final verifToken = state.verificationToken;
    if (verifToken == null) {
      state = state.copyWith(error: 'Mobile verification session expired. Please verify again.');
      return false;
    }

    state = state.copyWith(isLoading: true, error: null);
    try {
      final token = await _api.registerWithMobile(
        verificationToken: verifToken,
        name: name,
        password: password,
        email: email,
      );
      await _secureStorage.saveToken(token);

      final userProfile = await _api.getCurrentUser(token);
      final id = userProfile['id'] as int? ?? 0;
      final role = userProfile['role'] as String? ?? 'user';
      final cleanEmail = userProfile['email'] as String? ?? '';
      final mobile = userProfile['mobile_number'] as String?;

      await _secureStorage.saveSession(
        token: token,
        userId: id,
        role: role,
        email: cleanEmail,
        mobile: mobile,
      );

      state = AuthState(
        isAuthenticated: true,
        internalUserId: id,
        mobileNumber: mobile,
        email: cleanEmail,
        displayName: name,
        photoUrl: 'https://api.dicebear.com/7.x/bottts/svg?seed=$name',
        role: role,
        isLoading: false,
      );
      return true;
    } catch (e) {
      final errorMsg = _extractErrorMessage(e);
      state = state.copyWith(isLoading: false, error: errorMsg);
      return false;
    }
  }

  Future<bool> loginWithMobile(String mobileNumber, String password) async {
    state = state.copyWith(isLoading: true, error: null);
    try {
      final token = await _api.loginWithMobile(mobileNumber, password);
      await _secureStorage.saveToken(token);

      final userProfile = await _api.getCurrentUser(token);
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
      );

      state = AuthState(
        isAuthenticated: true,
        internalUserId: id,
        mobileNumber: mobile,
        email: cleanEmail,
        displayName: name,
        photoUrl: 'https://api.dicebear.com/7.x/bottts/svg?seed=$name',
        role: role,
        isLoading: false,
      );
      return true;
    } catch (e) {
      final errorMsg = _extractErrorMessage(e);
      state = state.copyWith(isLoading: false, error: errorMsg);
      return false;
    }
  }

  // -- Standard Email & SSO Operations --------------------------------------

  Future<bool> login(String email, String password) async {
    final cleanEmail = email.trim().toLowerCase();
    if (cleanEmail.isEmpty || password.length < 6) return false;

    state = state.copyWith(isLoading: true, error: null);
    try {
      final token = await _api.login(cleanEmail, password);
      await _secureStorage.saveToken(token);

      final userProfile = await _api.getCurrentUser(token);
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
      );

      state = AuthState(
        isAuthenticated: true,
        internalUserId: id,
        mobileNumber: mobile,
        email: cleanEmail,
        displayName: name,
        photoUrl: 'https://api.dicebear.com/7.x/bottts/svg?seed=$name',
        role: role,
        ssoProvider: sso,
        isLoading: false,
      );
      return true;
    } catch (e) {
      final errorMsg = _extractErrorMessage(e);
      state = state.copyWith(isLoading: false, error: errorMsg);
      return false;
    }
  }

  Future<bool> register(String name, String email, String password) async {
    final cleanEmail = email.trim().toLowerCase();
    final cleanName = name.trim();
    if (cleanEmail.isEmpty || password.length < 6 || cleanName.isEmpty) return false;

    state = state.copyWith(isLoading: true, error: null);
    try {
      final token = await _api.register(cleanName, cleanEmail, password);
      await _secureStorage.saveToken(token);

      final userProfile = await _api.getCurrentUser(token);
      final id = userProfile['id'] as int? ?? 0;
      final role = userProfile['role'] as String? ?? 'user';
      final mobile = userProfile['mobile_number'] as String?;

      await _secureStorage.saveSession(
        token: token,
        userId: id,
        role: role,
        email: cleanEmail,
        mobile: mobile,
      );

      state = AuthState(
        isAuthenticated: true,
        internalUserId: id,
        mobileNumber: mobile,
        email: cleanEmail,
        displayName: cleanName,
        photoUrl: 'https://api.dicebear.com/7.x/bottts/svg?seed=$cleanName',
        role: role,
        isLoading: false,
      );
      return true;
    } catch (e) {
      final errorMsg = _extractErrorMessage(e);
      state = state.copyWith(isLoading: false, error: errorMsg);
      return false;
    }
  }

  Future<bool> loginWithGoogle() async {
    try {
      final googleSignIn = GoogleSignIn(
        clientId: const String.fromEnvironment('GOOGLE_CLIENT_ID', defaultValue: '347777432422-561d2jndftafgplavfeimck4j8v2ahmc.apps.googleusercontent.com'),
      );
      
      final GoogleSignInAccount? googleUser = await googleSignIn.signIn();
      if (googleUser == null) return false;

      final GoogleSignInAuthentication googleAuth = await googleUser.authentication;
      final idToken = googleAuth.idToken;
      if (idToken == null) return false;

      state = state.copyWith(isLoading: true, error: null);
      final token = await _api.loginWithGoogleSSO(idToken);
      await _secureStorage.saveToken(token);

      final userProfile = await _api.getCurrentUser(token);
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
      );

      state = AuthState(
        isAuthenticated: true,
        internalUserId: id,
        mobileNumber: mobile,
        email: cleanGmail,
        displayName: name,
        photoUrl: 'https://api.dicebear.com/7.x/bottts/svg?seed=$name',
        role: role,
        ssoProvider: sso,
        isLoading: false,
      );
      return true;
    } catch (e) {
      final errorMsg = _extractErrorMessage(e);
      state = state.copyWith(isLoading: false, error: errorMsg);
      return false;
    }
  }

  Future<void> logout() async {
    await _api.logout();
    await _secureStorage.clearSession();
    state = const AuthState();
  }

  String _extractErrorMessage(dynamic e) {
    if (e is DioException) {
      final responseData = e.response?.data;
      if (responseData is Map) {
        if (responseData['detail'] != null) {
          final detail = responseData['detail'];
          if (detail is List && detail.isNotEmpty && detail.first is Map) {
            return detail.first['msg']?.toString() ?? 'Validation error. Please verify inputs.';
          }
          return detail.toString();
        }
        if (responseData['message'] != null) {
          return responseData['message'].toString();
        }
      } else if (responseData is String && responseData.trim().isNotEmpty) {
        return responseData.trim();
      }

      if (e.response?.statusCode == 401) {
        return 'Incorrect credentials. Please verify and try again.';
      }
      if (e.response?.statusCode == 400) {
        return 'Invalid request details. Please check your inputs.';
      }
      if (e.response?.statusCode == 429) {
        return 'Too many attempts. Please wait before retrying.';
      }
    }
    final str = e.toString();
    if (str.contains('401')) {
      return 'Incorrect credentials. Please verify and try again.';
    }
    if (str.contains('400')) {
      return 'Request failed. Please verify input details.';
    }
    if (str.contains('429')) {
      return 'Too many attempts. Please wait before retrying.';
    }
    return 'Network or server communication failure. Please check connection.';
  }
}

final authProvider = StateNotifierProvider<AuthNotifier, AuthState>((ref) => AuthNotifier(ref));
