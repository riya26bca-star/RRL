import 'package:electricity_reading_log/models/local_user.dart';
import 'package:electricity_reading_log/screens/register_screen.dart';
import 'package:electricity_reading_log/services/auth_service.dart';
import 'package:electricity_reading_log/services/password_hasher.dart';
import 'package:electricity_reading_log/utils/validators.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _UnusedAuthService implements AuthService {
  @override
  Future<LocalUser?> restoreSession() async => null;

  @override
  Future<LocalUser> register({
    required String name,
    required String email,
    required String password,
  }) async {
    throw UnimplementedError();
  }

  @override
  Future<LocalUser> login({
    required String email,
    required String password,
  }) async {
    throw UnimplementedError();
  }

  @override
  Future<void> logout() async {}
}

void main() {
  test('Registration validators reject invalid email and weak passwords', () {
    expect(Validators.validateName('  '), isNotNull);
    expect(Validators.validateEmail('not-an-email'), isNotNull);
    expect(Validators.validateEmail('person@example.com'), isNull);
    expect(Validators.validatePassword('short'), isNotNull);
    expect(Validators.validatePassword('electricity-42'), isNull);
    expect(
      Validators.validatePasswordConfirmation('electricity-42', 'different'),
      isNotNull,
    );
  });

  test('Password hashes use distinct salts and verify only the matching password', () async {
    final hasher = PasswordHasher(iterations: 1000);
    final first = await hasher.hash('electricity-42');
    final second = await hasher.hash('electricity-42');

    expect(first.salt, isNot(second.salt));
    expect(first.hash, isNot('electricity-42'));
    expect(
      await hasher.verify(
        password: 'electricity-42',
        encodedHash: first.hash,
        encodedSalt: first.salt,
        iterations: first.iterations,
      ),
      isTrue,
    );
    expect(
      await hasher.verify(
        password: 'incorrect-password',
        encodedHash: first.hash,
        encodedSalt: first.salt,
        iterations: first.iterations,
      ),
      isFalse,
    );
  });

  testWidgets('Registration screen shows required fields and validation feedback', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: RegisterScreen(
          authService: _UnusedAuthService(),
          onAuthenticated: (_) {},
        ),
      ),
    );

    expect(find.byType(TextFormField), findsNWidgets(4));
    expect(find.textContaining('Password recovery is unavailable'), findsOneWidget);

    final createButton = find.widgetWithText(FilledButton, 'Create account');
    await tester.ensureVisible(createButton);
    await tester.tap(createButton);
    await tester.pumpAndSettle();

    expect(find.text('Enter your name.'), findsOneWidget);
    expect(find.text('Enter your email address.'), findsOneWidget);
    expect(find.text('Enter a password.'), findsOneWidget);
    expect(find.text('Confirm your password.'), findsOneWidget);
  });
}
