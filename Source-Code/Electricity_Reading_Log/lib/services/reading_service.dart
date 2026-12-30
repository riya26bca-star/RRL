import '../database/database_helper.dart';
import '../models/electricity_reading.dart';
import '../utils/app_constants.dart';

/// Data-access contract for electricity readings to simplify testing and updates.
abstract class ReadingService {
  Future<List<ElectricityReading>> getAllReadings();

  Future<ElectricityReading> addReading(ElectricityReading reading);

  Future<void> updateReading(ElectricityReading reading);

  Future<void> deleteReading(int id);

  /// Returns entries ordered newest-first with usage delta from the previous reading.
  static List<ReadingEntry> computeEntries(List<ElectricityReading> readings) {
    final chronological = List<ElectricityReading>.from(readings)
      ..sort((a, b) {
        final dateComparison = a.recordedAt.compareTo(b.recordedAt);
        if (dateComparison != 0) {
          return dateComparison;
        }
        return (a.id ?? 0).compareTo(b.id ?? 0);
      });

    final entries = <ReadingEntry>[];
    for (var i = 0; i < chronological.length; i++) {
      final current = chronological[i];
      final previous = i > 0 ? chronological[i - 1] : null;
      final delta = previous != null ? current.meterValue - previous.meterValue : null;
      entries.add(ReadingEntry(reading: current, unitsUsed: delta));
    }

    return entries.reversed.toList();
  }

  /// Calculates total kWh consumed across chronological readings.
  static double computeTotalConsumption(List<ElectricityReading> readings) {
    if (readings.length < 2) {
      return 0;
    }
    final sorted = List<ElectricityReading>.from(readings)
      ..sort((a, b) => a.recordedAt.compareTo(b.recordedAt));
    var total = 0.0;
    for (var i = 1; i < sorted.length; i++) {
      final delta = sorted[i].meterValue - sorted[i - 1].meterValue;
      if (delta > 0) {
        total += delta;
      }
    }
    return total;
  }
}

/// SQLite-backed implementation of [ReadingService].
class SqliteReadingService implements ReadingService {
  SqliteReadingService({
    required int userId,
    DatabaseHelper? databaseHelper,
  })  : _databaseHelper = databaseHelper ?? DatabaseHelper.instance,
        _userId = userId;

  final DatabaseHelper _databaseHelper;
  final int _userId;

  @override
  Future<List<ElectricityReading>> getAllReadings() async {
    final db = await _databaseHelper.database;
    final rows = await db.query(
      AppConstants.readingsTable,
      where: 'user_id = ?',
      whereArgs: [_userId],
      orderBy: 'recorded_at DESC, id DESC',
    );
    return rows.map(ElectricityReading.fromMap).toList();
  }

  @override
  Future<ElectricityReading> addReading(ElectricityReading reading) async {
    final db = await _databaseHelper.database;
    final id = await db.insert(
      AppConstants.readingsTable,
      {...reading.toMap(), 'user_id': _userId},
    );
    return reading.copyWith(id: id);
  }

  @override
  Future<void> updateReading(ElectricityReading reading) async {
    final id = reading.id;
    if (id == null) {
      throw ArgumentError('Cannot update a reading without an id.');
    }
    final db = await _databaseHelper.database;
    await db.update(
      AppConstants.readingsTable,
      reading.toMap(),
      where: 'id = ? AND user_id = ?',
      whereArgs: <Object?>[id, _userId],
    );
  }

  @override
  Future<void> deleteReading(int id) async {
    final db = await _databaseHelper.database;
    await db.delete(
      AppConstants.readingsTable,
      where: 'id = ? AND user_id = ?',
      whereArgs: <Object?>[id, _userId],
    );
  }
}
