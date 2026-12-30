import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../utils/app_constants.dart';

/// Singleton helper managing the local SQLite database on Android.
class DatabaseHelper {
  DatabaseHelper._();

  static final DatabaseHelper instance = DatabaseHelper._();

  Database? _database;

  Future<Database> get database async {
    final existing = _database;
    if (existing != null) {
      return existing;
    }
    final db = await _openDatabase();
    _database = db;
    return db;
  }

  Future<Database> _openDatabase() async {
    final databasesPath = await getDatabasesPath();
    final dbPath = p.join(databasesPath, AppConstants.databaseName);

    return openDatabase(
      dbPath,
      version: AppConstants.databaseVersion,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
  }

  Future<void> _onCreate(Database db, int version) async {
    await _createAuthTables(db);
    await db.execute('''
      CREATE TABLE ${AppConstants.readingsTable} (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        user_id INTEGER NOT NULL,
        meter_value REAL NOT NULL,
        recorded_at TEXT NOT NULL,
        notes TEXT NOT NULL DEFAULT '',
        FOREIGN KEY (user_id) REFERENCES ${AppConstants.usersTable}(id) ON DELETE CASCADE
      )
    ''');
    await _createLegacyBudgetSettingsTable(db);
    await _createUserBudgetSettingsTable(db);
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      await _createLegacyBudgetSettingsTable(db);
    }
    if (oldVersion < 3) {
      await _createAuthTables(db);
    }
    if (oldVersion < 4) {
      await _upgradeToUserData(db, oldVersion);
    }
  }

  Future<void> _createLegacyBudgetSettingsTable(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS ${AppConstants.legacyBudgetSettingsTable} (
        id INTEGER PRIMARY KEY CHECK (id = 1),
        monthly_budget REAL NOT NULL DEFAULT 0,
        rate_per_unit REAL NOT NULL DEFAULT 0,
        currency_symbol TEXT NOT NULL DEFAULT '\$',
        updated_at TEXT
      )
    ''');
  }

  Future<void> _createUserBudgetSettingsTable(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS ${AppConstants.budgetSettingsTable} (
        user_id INTEGER PRIMARY KEY,
        monthly_budget REAL NOT NULL DEFAULT 0,
        rate_per_unit REAL NOT NULL DEFAULT 0,
        currency_symbol TEXT NOT NULL DEFAULT '\$',
        updated_at TEXT,
        FOREIGN KEY (user_id) REFERENCES ${AppConstants.usersTable}(id) ON DELETE CASCADE
      )
    ''');
  }

  Future<void> _createAuthTables(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS ${AppConstants.usersTable} (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        email TEXT NOT NULL COLLATE NOCASE UNIQUE,
        password_hash TEXT NOT NULL,
        password_salt TEXT NOT NULL,
        password_algorithm TEXT NOT NULL,
        hash_iterations INTEGER NOT NULL,
        created_at TEXT NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS ${AppConstants.sessionTable} (
        id INTEGER PRIMARY KEY CHECK (id = 1),
        user_id INTEGER NOT NULL,
        created_at TEXT NOT NULL,
        FOREIGN KEY (user_id) REFERENCES ${AppConstants.usersTable}(id) ON DELETE CASCADE
      )
    ''');
  }

  Future<void> _upgradeToUserData(Database db, int oldVersion) async {
    if (oldVersion >= 3) {
      await db.execute('''
        ALTER TABLE ${AppConstants.usersTable}
        ADD COLUMN password_algorithm TEXT NOT NULL DEFAULT 'pbkdf2_hmac_sha256'
      ''');
    }
    await db.execute('''
      ALTER TABLE ${AppConstants.readingsTable}
      ADD COLUMN user_id INTEGER REFERENCES ${AppConstants.usersTable}(id) ON DELETE CASCADE
    ''');
    await _createLegacyBudgetSettingsTable(db);
    await _createUserBudgetSettingsTable(db);

    final users = await db.query(
      AppConstants.usersTable,
      columns: const ['id'],
      orderBy: 'id ASC',
      limit: 1,
    );
    if (users.isEmpty) {
      return;
    }
    final firstUserId = users.first['id']! as int;
    await db.update(
      AppConstants.readingsTable,
      {'user_id': firstUserId},
      where: 'user_id IS NULL',
    );
    await db.rawInsert('''
      INSERT OR IGNORE INTO ${AppConstants.budgetSettingsTable}
        (user_id, monthly_budget, rate_per_unit, currency_symbol, updated_at)
      SELECT ?, monthly_budget, rate_per_unit, currency_symbol, updated_at
      FROM ${AppConstants.legacyBudgetSettingsTable}
      WHERE id = 1
    ''', [firstUserId]);
  }

  Future<void> close() async {
    final db = _database;
    if (db != null) {
      await db.close();
      _database = null;
    }
  }
}
