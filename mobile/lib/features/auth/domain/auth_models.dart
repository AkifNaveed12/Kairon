import 'package:flutter/foundation.dart';

enum AuthProvider { google, email }

@immutable
class AuthUser {
  const AuthUser({required this.id, required this.email, required this.displayName, required this.provider});

  final String id;
  final String email;
  final String displayName;
  final AuthProvider provider;

  String get initials {
    final parts = displayName.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty);
    final letters = parts.take(2).map((p) => p[0].toUpperCase()).join();
    return letters.isEmpty ? '?' : letters;
  }
}

/// A failure the UI can show as-is (never a raw provider error).
class AuthFailure implements Exception {
  const AuthFailure(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Client-side checks only; the auth provider re-validates everything.
abstract final class AuthValidators {
  static const minPasswordLength = 8;
  static final _email = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');

  static String? email(String? value) {
    final v = value?.trim() ?? '';
    if (v.isEmpty) return 'Enter your email address.';
    if (v.length > 254 || !_email.hasMatch(v)) return 'Enter a valid email address.';
    return null;
  }

  static String? password(String? value, {bool isSignUp = false}) {
    final v = value ?? '';
    if (v.isEmpty) return 'Enter your password.';
    if (isSignUp && v.length < minPasswordLength) return 'Use at least $minPasswordLength characters.';
    if (v.length > 128) return 'Use 128 characters or fewer.';
    return null;
  }

  static String? name(String? value) {
    final v = value?.trim() ?? '';
    if (v.isEmpty) return 'Enter your name.';
    if (v.length > 80) return 'Use 80 characters or fewer.';
    return null;
  }
}
