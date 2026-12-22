import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show Supabase;

import '../../../core/networking/api_client.dart';
import '../domain/auth_models.dart';
import 'supabase_auth_repository.dart';

/// The app's only way to authenticate. Supabase Auth is the identity authority (planning.md §12).
abstract interface class AuthRepository {
  /// The user from the restored session, if any.
  AuthUser? get currentUser;

  /// Emits whenever the session starts or ends (including a revoked refresh token).
  Stream<AuthUser?> get userChanges;

  Future<AuthUser> signInWithGoogle();
  Future<AuthUser> signInWithEmail({required String email, required String password});
  Future<AuthUser> signUpWithEmail({required String name, required String email, required String password});
  Future<void> sendPasswordReset(String email);
  Future<void> signOut();
  Future<void> deleteAccount();

  /// Saves the name shown across the app (auth metadata, not used for any authorization).
  Future<AuthUser> updateDisplayName(String name);

  /// Email accounts only: Supabase emails a confirmation link to [email]; the change applies once it is opened.
  Future<void> requestEmailChange(String email);
}

final authRepositoryProvider = Provider<AuthRepository>(
  (ref) => SupabaseAuthRepository(Supabase.instance.client.auth, ref.watch(apiClientProvider)),
);

final authControllerProvider = NotifierProvider<AuthController, AuthUser?>(AuthController.new);

/// Holds the signed-in user (null = signed out). Screens call this, never the repository directly.
class AuthController extends Notifier<AuthUser?> {
  @override
  AuthUser? build() {
    final sub = _repo.userChanges.listen((user) => state = user);
    ref.onDispose(sub.cancel);
    return _repo.currentUser;
  }

  AuthRepository get _repo => ref.read(authRepositoryProvider);

  Future<void> signInWithGoogle() async => state = await _repo.signInWithGoogle();

  Future<void> signInWithEmail(String email, String password) async =>
      state = await _repo.signInWithEmail(email: email.trim(), password: password);

  Future<void> signUpWithEmail(String name, String email, String password) async =>
      state = await _repo.signUpWithEmail(name: name.trim(), email: email.trim(), password: password);

  Future<void> sendPasswordReset(String email) => _repo.sendPasswordReset(email.trim());

  Future<void> signOut() async {
    await _repo.signOut();
    state = null;
  }

  Future<void> deleteAccount() async {
    await _repo.deleteAccount();
    state = null;
  }

  Future<void> updateDisplayName(String name) async => state = await _repo.updateDisplayName(name.trim());

  Future<void> requestEmailChange(String email) => _repo.requestEmailChange(email.trim());
}
