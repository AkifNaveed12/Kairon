import 'package:flutter_test/flutter_test.dart';
import 'package:kairon/features/auth/domain/auth_models.dart';

void main() {
  test('email validation', () {
    expect(AuthValidators.email(''), isNotNull);
    expect(AuthValidators.email('no-at-sign'), isNotNull);
    expect(AuthValidators.email('a@b'), isNotNull);
    expect(AuthValidators.email(' ayesha@example.com '), isNull);
  });

  test('password length only enforced on sign-up', () {
    expect(AuthValidators.password('short', isSignUp: true), 'Use at least 8 characters.');
    expect(AuthValidators.password('short'), isNull);
    expect(AuthValidators.password(''), isNotNull);
    expect(AuthValidators.password('x' * 129), isNotNull);
  });

  test('initials from display name', () {
    const user = AuthUser(id: '1', email: 'a@b.co', displayName: 'ayesha khan', provider: AuthProvider.email);
    expect(user.initials, 'AK');
  });
}
