import 'package:sqflite/sqflite.dart';

import '../database/database_helper.dart';
import '../models/local_user.dart';
import '../utils/app_constants.dart';
import '../utils/validators.dart';
import 'password_hasher.dart';

abstract interface class AuthService {
  Future<LocalUser?> restoreSession();

  Future<LocalUser> register({
    required String name,
    required String email,
    required String password,
  });

  Future<LocalUser> login({
    required String email,
    required String password,
  });

  Future<void> logout();
}

class SqliteAuthService implements AuthService {
  SqliteAuthService({
    DatabaseHelper? databaseHelper,
    PasswordHasher? passwordHasher,
  })  : _databaseHelper = databaseHelper ?? DatabaseHelper.instance,
        _passwordHasher = passwordHasher ?? PasswordHasher();

  final DatabaseHelper _databaseHelper;
  final PasswordHasher _passwordHasher;

  @override
  Future<LocalUser?> restoreSession() async {
    try {
      final db = await _databaseHelper.database;
      final rows = await db.rawQuery('''
        SELECT users.id, users.name, users.email
        FROM ${AppConstants.sessionTable} AS session
        JOIN ${AppConstants.usersTable} AS users ON users.id = session.user_id
        WHERE session.id = 1
        LIMIT 1
      ''');
      if (rows.isEmpty) {
        await db.delete(AppConstants.sessionTable, where: 'id = ?', whereArgs: const [1]);
        return null;
      }
      return LocalUser.fromMap(rows.first);
    } on DatabaseException {
      throw const AuthStorageException('Could not restore the local login session.');
    } on TypeError {
      throw const AuthStorageException('The saved local account profile is invalid.');
    }
  }

  @override
  Future<LocalUser> register({
    required String name,
    required String email,
    required String password,
  }) async {
    final nameError = Validators.validateName(name);
    if (nameError != null) {
      throw AuthValidationException(nameError);
    }
    final emailError = Validators.validateEmail(email);
    if (emailError != null) {
      throw AuthValidationException(emailError);
    }
    final passwordError = Validators.validatePassword(password);
    if (passwordError != null) {
      throw AuthValidationException(passwordError);
    }

    final normalizedEmail = email.trim().toLowerCase();
    late final Database db;
    try {
      db = await _databaseHelper.database;
      final existing = await db.query(
        AppConstants.usersTable,
        columns: const ['id'],
        where: 'email = ?',
        whereArgs: [normalizedEmail],
        limit: 1,
      );
      if (existing.isNotEmpty) {
        throw const DuplicateEmailException();
      }
    } on DuplicateEmailException {
      rethrow;
    } on DatabaseException {
      throw const AuthStorageException('Could not check local account details.');
    }

    final passwordHash = await _passwordHasher.hash(password);
    try {
      return await db.transaction((transaction) async {
        final existingUsers = await transaction.query(
          AppConstants.usersTable,
          columns: const ['id'],
          orderBy: 'id ASC',
          limit: 1,
        );
        final existing = await transaction.query(
          AppConstants.usersTable,
          columns: const ['id'],
          where: 'email = ?',
          whereArgs: [normalizedEmail],
          limit: 1,
        );
        if (existing.isNotEmpty) {
          throw const DuplicateEmailException();
        }

        final now = DateTime.now().toUtc().toIso8601String();
        final id = await transaction.insert(AppConstants.usersTable, {
          'name': name.trim(),
          'email': normalizedEmail,
          'password_hash': passwordHash.hash,
          'password_salt': passwordHash.salt,
          'password_algorithm': PasswordHasher.algorithmId,
          'hash_iterations': passwordHash.iterations,
          'created_at': now,
        });
        await _saveSession(transaction, id, now);
        if (existingUsers.isEmpty) {
          await transaction.update(
            AppConstants.readingsTable,
            {'user_id': id},
            where: 'user_id IS NULL',
          );
          await transaction.rawInsert('''
            INSERT OR IGNORE INTO ${AppConstants.budgetSettingsTable}
              (user_id, monthly_budget, rate_per_unit, currency_symbol, updated_at)
            SELECT ?, monthly_budget, rate_per_unit, currency_symbol, updated_at
            FROM ${AppConstants.legacyBudgetSettingsTable}
            WHERE id = 1
          ''', [id]);
        }
        return LocalUser(id: id, name: name.trim(), email: normalizedEmail);
      });
    } on DuplicateEmailException {
      rethrow;
    } on DatabaseException catch (error) {
      if (error.toString().contains(
        'UNIQUE constraint failed: ${AppConstants.usersTable}.email',
      )) {
        throw const DuplicateEmailException();
      }
      throw const AuthStorageException('Could not save the local account.');
    }
  }

  @override
  Future<LocalUser> login({
    required String email,
    required String password,
  }) async {
    final normalizedEmail = email.trim().toLowerCase();
    if (password.isEmpty || Validators.validateEmail(normalizedEmail) != null) {
      throw const InvalidCredentialsException();
    }

    try {
      final db = await _databaseHelper.database;
      final rows = await db.query(
        AppConstants.usersTable,
        where: 'email = ?',
        whereArgs: [normalizedEmail],
        limit: 1,
      );
      if (rows.isEmpty) {
        throw const InvalidCredentialsException();
      }

      final row = rows.first;
      if (row['password_algorithm'] != PasswordHasher.algorithmId) {
        throw const AuthStorageException('The local account uses an unsupported password hash.');
      }
      final iterationsValue = row['hash_iterations'];
      final encodedHash = row['password_hash'];
      final encodedSalt = row['password_salt'];
      final idValue = row['id'];
      final nameValue = row['name'];
      if (iterationsValue is! int ||
          encodedHash is! String ||
          encodedSalt is! String ||
          idValue is! int ||
          nameValue is! String) {
        throw const AuthStorageException('The local account data is invalid.');
      }
      final iterations = iterationsValue;
      final verified = await _passwordHasher.verify(
        password: password,
        encodedHash: encodedHash,
        encodedSalt: encodedSalt,
        iterations: iterations,
      );
      if (!verified) {
        throw const InvalidCredentialsException();
      }

      final id = idValue;
      final name = nameValue;
      final now = DateTime.now().toUtc().toIso8601String();
      await db.transaction((transaction) async {
        if (iterations < PasswordHasher.defaultIterations) {
          final upgradedHash = await _passwordHasher.hash(password);
          await transaction.update(
            AppConstants.usersTable,
            {
              'password_hash': upgradedHash.hash,
              'password_salt': upgradedHash.salt,
              'password_algorithm': PasswordHasher.algorithmId,
              'hash_iterations': upgradedHash.iterations,
            },
            where: 'id = ?',
            whereArgs: [id],
          );
        }
        await _saveSession(transaction, id, now);
      });
      return LocalUser(id: id, name: name, email: normalizedEmail);
    } on InvalidCredentialsException {
      rethrow;
    } on DatabaseException {
      throw const AuthStorageException('Could not sign in using local account data.');
    } on FormatException {
      throw const AuthStorageException('The local account data is invalid.');
    } on TypeError {
      throw const AuthStorageException('The local account data is invalid.');
    }
  }

  @override
  Future<void> logout() async {
    try {
      final db = await _databaseHelper.database;
      await db.delete(AppConstants.sessionTable, where: 'id = ?', whereArgs: const [1]);
    } on DatabaseException {
      throw const AuthStorageException('Could not clear the local login session.');
    }
  }

  Future<void> _saveSession(DatabaseExecutor executor, int userId, String now) async {
    await executor.insert(
      AppConstants.sessionTable,
      {'id': 1, 'user_id': userId, 'created_at': now},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }
}

class AuthValidationException implements Exception {
  const AuthValidationException(this.message);

  final String message;
}

class DuplicateEmailException implements Exception {
  const DuplicateEmailException();
}

class InvalidCredentialsException implements Exception {
  const InvalidCredentialsException();
}

class AuthStorageException implements Exception {
  const AuthStorageException(this.message);

  final String message;
}
