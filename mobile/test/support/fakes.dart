import 'dart:async';

import 'package:kairon/features/auth/data/auth_repository.dart';
import 'package:kairon/features/auth/domain/auth_models.dart';
import 'package:kairon/features/profile/data/profile_repository.dart';

/// In-memory auth: accepts any well-formed credentials.
class FakeAuthRepository implements AuthRepository {
  FakeAuthRepository({this.signedInAs});

  /// Restored-session user at app start (null = signed out).
  final AuthUser? signedInAs;
  final _changes = StreamController<AuthUser?>.broadcast();

  @override
  AuthUser? get currentUser => signedInAs;

  @override
  Stream<AuthUser?> get userChanges => _changes.stream;

  @override
  Future<AuthUser> signInWithGoogle() async => const AuthUser(
    id: 'fake-google',
    email: 'you@gmail.com',
    displayName: 'Kairon User',
    provider: AuthProvider.google,
  );

  @override
  Future<AuthUser> signInWithEmail({required String email, required String password}) async =>
      AuthUser(id: 'fake-email', email: email, displayName: email.split('@').first, provider: AuthProvider.email);

  @override
  Future<AuthUser> signUpWithEmail({required String name, required String email, required String password}) async =>
      AuthUser(id: 'fake-email', email: email, displayName: name, provider: AuthProvider.email);

  @override
  Future<void> sendPasswordReset(String email) async {}

  @override
  Future<void> signOut() async {}

  @override
  Future<void> deleteAccount() async {}
}

/// In-memory profile that records what the app saved.
class FakeProfileRepository implements ProfileRepository {
  FakeProfileRepository({this.onboardingCompleted = false});

  bool onboardingCompleted;
  List<String> domains = const [];

  Profile get _profile =>
      Profile(id: 'fake', displayName: null, domains: domains, onboardingCompleted: onboardingCompleted);

  @override
  Future<Profile> fetch() async => _profile;

  @override
  Future<Profile> update({List<String>? domains, bool? onboardingCompleted}) async {
    this.domains = domains ?? this.domains;
    this.onboardingCompleted = onboardingCompleted ?? this.onboardingCompleted;
    return _profile;
  }
}

const signedInUser = AuthUser(
  id: 'u1',
  email: 'ayesha@example.com',
  displayName: 'Ayesha',
  provider: AuthProvider.email,
);
