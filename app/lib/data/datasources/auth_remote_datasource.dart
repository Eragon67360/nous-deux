import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:sentry_flutter/sentry_flutter.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:nousdeux/core/constants/app_constants.dart';
import 'package:nousdeux/core/utils/apple_nonce.dart';

/// The Google sign-in steps this source needs, so tests can stand in for
/// the plugin (google_sign_in 7 is a singleton that can't be subclassed).
abstract class GoogleAuth {
  /// The Google ID token, or null when the person closed the sheet.
  Future<String?> idToken();
  Future<void> signOut();
  Future<void> disconnect();
}

/// [GoogleAuth] through the google_sign_in plugin.
class PluginGoogleAuth implements GoogleAuth {
  PluginGoogleAuth({GoogleSignIn? signIn})
    : _signIn = signIn ?? GoogleSignIn.instance;

  final GoogleSignIn _signIn;
  static Future<void>? _initialized;

  /// The plugin takes its client ids once per launch. Without the web client
  /// id, Android returns no ID token at all.
  Future<void> _ready() {
    String? orNull(String v) => v.isEmpty ? null : v;
    return _initialized ??= _signIn.initialize(
      clientId: defaultTargetPlatform == TargetPlatform.iOS
          ? orNull(AppConstants.googleIosClientId)
          : null,
      serverClientId: orNull(AppConstants.googleWebClientId),
    );
  }

  @override
  Future<String?> idToken() async {
    await _ready();
    try {
      final account = await _signIn.authenticate();
      final token = account.authentication.idToken;
      if (token == null) throw AuthException('No Google ID token');
      return token;
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) return null;
      rethrow;
    }
  }

  @override
  Future<void> signOut() async {
    await _ready();
    await _signIn.signOut();
  }

  @override
  Future<void> disconnect() async {
    await _ready();
    await _signIn.disconnect();
  }
}

/// Remote data source for Supabase Auth (phone OTP, Google, Apple, email).
class AuthRemoteDatasource {
  AuthRemoteDatasource({SupabaseClient? client, GoogleAuth? googleAuth})
    : _client = client ?? Supabase.instance.client,
      _googleAuth = googleAuth ?? PluginGoogleAuth();

  final SupabaseClient _client;
  final GoogleAuth _googleAuth;

  User? get currentUser => _client.auth.currentUser;

  Stream<AuthState> get authStateChanges => _client.auth.onAuthStateChange;

  /// Send OTP to phone (E.164 format). Returns null when OTP is sent (no session yet).
  Future<AuthResponse?> signInWithOtp({required String phone}) async {
    await _client.auth.signInWithOtp(phone: phone);
    final user = _client.auth.currentUser;
    if (user != null) {
      return AuthResponse(session: _client.auth.currentSession, user: user);
    }
    return null;
  }

  /// Verify OTP and complete sign-in.
  Future<AuthResponse> verifyOtp({
    required String phone,
    required String token,
  }) {
    return _client.auth.verifyOTP(
      phone: phone,
      token: token,
      type: OtpType.sms,
    );
  }

  /// Sign in with Google: get ID token and pass to Supabase.
  Future<AuthResponse> signInWithGoogle() async {
    final String? idToken;
    try {
      idToken = await _googleAuth.idToken();
    } on GoogleSignInException catch (e) {
      throw AuthException(e.description ?? e.code.name);
    }
    if (idToken == null) {
      throw AuthException('Google sign-in cancelled');
    }
    return _client.auth.signInWithIdToken(
      provider: OAuthProvider.google,
      idToken: idToken,
    );
  }

  /// Sign in with Apple (iOS): get the ID token, with a nonce, and pass it
  /// to Supabase.
  Future<AuthResponse> signInWithApple() async {
    final nonce = appleNonce();
    final credential = await SignInWithApple.getAppleIDCredential(
      scopes: [
        AppleIDAuthorizationScopes.email,
        AppleIDAuthorizationScopes.fullName,
      ],
      nonce: nonce.hashed,
    );
    final idToken = credential.identityToken;
    if (idToken == null) {
      throw AuthException('No Apple ID token');
    }
    final response = await _client.auth.signInWithIdToken(
      provider: OAuthProvider.apple,
      idToken: idToken,
      nonce: nonce.raw,
    );
    // Lets the server revoke the app's Apple access when the account is
    // deleted. Signing in must not fail because of it.
    try {
      await saveAppleAuthorization(credential.authorizationCode);
    } catch (e, stack) {
      unawaited(Sentry.captureException(e, stackTrace: stack));
    }
    return response;
  }

  /// Hands the one-time authorization code from the Apple sign-in sheet to
  /// the server, which exchanges it for Apple's refresh token and revokes
  /// that token when the account is deleted (App Store guideline 5.1.1(v)).
  Future<void> saveAppleAuthorization(String code) =>
      _client.rpc<void>('save_apple_authorization', params: {'code': code});

  /// Sign in with an email and password (accounts created with the auth
  /// admin API; the server refuses email sign-ups).
  Future<AuthResponse> signInWithEmail({
    required String email,
    required String password,
  }) {
    return _client.auth.signInWithPassword(
      email: email.trim(),
      password: password,
    );
  }

  /// Signs out on this phone whatever the network does.
  ///
  /// gotrue drops the session here before asking the server to revoke it,
  /// so a failed revoke (a 504, no network: GlitchTip APP-5) only leaves the
  /// server's copy to expire on its own. Google failing to sign out (no Play
  /// services) must not keep the session either.
  Future<void> signOut() async {
    try {
      await _googleAuth.signOut();
    } catch (e) {
      debugPrint('Google sign-out failed, signing out anyway: $e');
    }
    try {
      await _client.auth.signOut();
    } on AuthException catch (e) {
      debugPrint('Session revoke failed, signed out on this phone: $e');
    }
  }

  /// Removes the profile photo through Storage (which refuses direct deletes
  /// from its tables), deletes the account and its data in one database call
  /// (`delete_my_account`, which also has the server revoke Sign in with
  /// Apple), then forgets the session on this phone.
  Future<void> deleteAccount() async {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) throw AuthException('Not signed in');

    final avatars = _client.storage.from(AppConstants.avatarsBucket);
    final files = await avatars.list(path: userId);
    if (files.isNotEmpty) {
      await avatars.remove([for (final f in files) '$userId/${f.name}']);
    }

    await _client.rpc<void>('delete_my_account');

    // The account is gone: from here on, nothing may stop the sign-out.
    try {
      // Revokes the app's Google access, so a new sign-in asks again.
      await _googleAuth.disconnect();
    } catch (_) {
      // Not signed in with Google on this phone.
    }
    await _client.auth.signOut();
  }
}
