import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/auth_models.dart';

/// The app's only way to authenticate. Supabase Auth is the identity authority (planning.md §12).
abstract interface class AuthRepository {
  Future<AuthUser> signInWithGoogle();
  Future<AuthUser> signInWithEmail({required String email, required String password});
  Future<AuthUser> signUpWithEmail({required String name, required String email, required String password});
  Future<void> sendPasswordReset(String email);
  Future<void> signOut();
  Future<void> deleteAccount();
}

// shortcut: local fixture until Supabase Auth is configured (planning.md Phase 1); swap for a Supabase-backed repository.
final authRepositoryProvider = Provider<AuthRepository>((_) => FixtureAuthRepository());

final authControllerProvider = NotifierProvider<AuthController, AuthUser?>(AuthController.new);

/// Holds the signed-in user (null = signed out). Screens call this, never the repository directly.
class AuthController extends Notifier<AuthUser?> {
  @override
  AuthUser? build() => null;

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
}

/// Simulates the provider with a short delay. Accepts any well-formed credentials.
class FixtureAuthRepository implements AuthRepository {
  FixtureAuthRepository({this.latency = const Duration(milliseconds: 600)});

  final Duration latency;

  @override
  Future<AuthUser> signInWithGoogle() async {
    await Future<void>.delayed(latency);
    return const AuthUser(
      id: 'fixture-google',
      email: 'you@gmail.com',
      displayName: 'Kairon User',
      provider: AuthProvider.google,
    );
  }

  @override
  Future<AuthUser> signInWithEmail({required String email, required String password}) async {
    await Future<void>.delayed(latency);
    final name = email.split('@').first;
    return AuthUser(id: 'fixture-email', email: email, displayName: name, provider: AuthProvider.email);
  }

  @override
  Future<AuthUser> signUpWithEmail({required String name, required String email, required String password}) async {
    await Future<void>.delayed(latency);
    return AuthUser(id: 'fixture-email', email: email, displayName: name, provider: AuthProvider.email);
  }

  @override
  Future<void> sendPasswordReset(String email) => Future<void>.delayed(latency);

  @override
  Future<void> signOut() async {}

  @override
  Future<void> deleteAccount() => Future<void>.delayed(latency);
}
