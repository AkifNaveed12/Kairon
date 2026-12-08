import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide AuthUser;

import '../../../core/config/env.dart';
import '../../../core/networking/api_client.dart';
import '../domain/auth_models.dart';
import 'auth_repository.dart';

/// Supabase Auth for identity; the Kairon API for account deletion (planning.md §12.2).
class SupabaseAuthRepository implements AuthRepository {
  SupabaseAuthRepository(this._auth, this._api);

  final GoTrueClient _auth;
  final Dio _api;
  static Future<void>? _googleInit;

  @override
  AuthUser? get currentUser => _map(_auth.currentUser);

  @override
  Stream<AuthUser?> get userChanges => _auth.onAuthStateChange.map((s) => _map(s.session?.user)).distinct();

  @override
  Future<AuthUser> signInWithGoogle() => _guard(() async {
    final google = GoogleSignIn.instance;
    await (_googleInit ??= google.initialize(
      serverClientId: Env.googleWebClientId,
      clientId: defaultTargetPlatform == TargetPlatform.iOS ? Env.googleIosClientId : null,
    ));
    final account = await google.authenticate();
    final idToken = account.authentication.idToken;
    if (idToken == null) throw const AuthFailure('Google sign-in didn’t complete. Try again or use email.');
    const scopes = ['email', 'profile'];
    final authorization =
        await account.authorizationClient.authorizationForScopes(scopes) ??
        await account.authorizationClient.authorizeScopes(scopes);
    final response = await _auth.signInWithIdToken(
      provider: OAuthProvider.google,
      idToken: idToken,
      accessToken: authorization.accessToken,
    );
    return _require(response.user);
  });

  @override
  Future<AuthUser> signInWithEmail({required String email, required String password}) => _guard(() async {
    final response = await _auth.signInWithPassword(email: email, password: password);
    return _require(response.user);
  });

  @override
  Future<AuthUser> signUpWithEmail({required String name, required String email, required String password}) =>
      _guard(() async {
        final response = await _auth.signUp(
          email: email,
          password: password,
          data: {'display_name': name},
          emailRedirectTo: Env.authRedirectUrl,
        );
        // With email confirmation on, Supabase returns a user but no session until the link is opened.
        if (response.session == null) {
          throw const AuthFailure('Check your inbox to confirm your email, then sign in.');
        }
        return _require(response.user);
      });

  @override
  Future<void> sendPasswordReset(String email) =>
      // shortcut: the link opens the app but there is no "set new password" screen yet (Wave 2 UI).
      _guard(() => _auth.resetPasswordForEmail(email, redirectTo: Env.authRedirectUrl));

  @override
  Future<AuthUser> updateDisplayName(String name) => _guard(() async {
    final response = await _auth.updateUser(UserAttributes(data: {'display_name': name}));
    return _require(response.user);
  });

  @override
  Future<void> requestEmailChange(String email) => _guard(() async {
    await _auth.updateUser(UserAttributes(email: email), emailRedirectTo: Env.authRedirectUrl);
  });

  @override
  Future<void> signOut() async {
    await _auth.signOut(); // revokes the refresh token server-side
    if (_googleInit != null) await GoogleSignIn.instance.signOut();
  }

  @override
  Future<void> deleteAccount() async {
    try {
      await _api.delete<void>('/account');
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
    // The server already deleted the user; only local state remains.
    await _auth.signOut(scope: SignOutScope.local);
    if (_googleInit != null) await GoogleSignIn.instance.signOut();
  }

  static AuthUser? _map(User? user) {
    if (user == null) return null;
    final meta = user.userMetadata ?? const {};
    final email = user.email ?? '';
    final name = [
      meta['display_name'],
      meta['full_name'],
      meta['name'],
    ].whereType<String>().firstWhere((n) => n.trim().isNotEmpty, orElse: () => email.split('@').first);
    return AuthUser(
      id: user.id,
      email: email,
      displayName: name,
      provider: user.appMetadata['provider'] == 'google' ? AuthProvider.google : AuthProvider.email,
    );
  }

  static AuthUser _require(User? user) =>
      _map(user) ?? (throw const AuthFailure('Sign-in didn’t complete. Try again.'));

  /// Turns provider errors into messages safe to show; never surfaces raw provider text for unknown failures.
  static Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on AuthFailure {
      rethrow;
    } on GoogleSignInException catch (e) {
      // The UI message is generic; keep the real code for diagnosis (no tokens or account data in it).
      debugPrint('GoogleSignInException: ${e.code.name} ${e.description ?? ''}');
      throw AuthFailure(
        e.code == GoogleSignInExceptionCode.canceled
            ? 'Google sign-in was cancelled.'
            : 'Google sign-in didn’t complete. Try again or use email.',
      );
    } on AuthRetryableFetchException {
      throw const AuthFailure('Couldn’t reach Kairon. Check your connection and try again.');
    } on AuthApiException catch (e) {
      throw AuthFailure(switch (e.code) {
        'invalid_credentials' => 'Email or password is incorrect.',
        'email_not_confirmed' => 'Confirm your email first — check your inbox for the link.',
        'user_already_exists' || 'email_exists' => 'An account with this email already exists. Sign in instead.',
        'weak_password' => 'Choose a stronger password.',
        'email_address_invalid' || 'validation_failed' => 'Enter a valid email address.',
        'same_email' => 'That’s already your email.',
        'over_email_send_rate_limit' || 'over_request_rate_limit' => 'Too many attempts. Wait a minute and try again.',
        _ => 'Sign-in didn’t complete. Try again.',
      });
    }
  }
}
