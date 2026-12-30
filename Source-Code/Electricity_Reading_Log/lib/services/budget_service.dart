import 'package:sqflite/sqflite.dart';

import '../database/database_helper.dart';
import '../models/budget_settings.dart';
import '../models/electricity_reading.dart';
import '../utils/app_constants.dart';

/// Persistence and calculation contract for the monthly electricity budget feature.
abstract class BudgetService {
  Future<BudgetSettings> getSettings();

  Future<void> saveSettings(BudgetSettings settings);

  /// Calculates positive kWh consumption whose ending reading falls in [year]-[month].
  static double computeMonthlyConsumption(
    List<ElectricityReading> readings, {
    required int year,
    required int month,
  }) {
    if (readings.length < 2) {
      return 0;
    }

    final sorted = List<ElectricityReading>.from(readings)
      ..sort((a, b) {
        final dateComparison = a.recordedAt.compareTo(b.recordedAt);
        if (dateComparison != 0) {
          return dateComparison;
        }
        return (a.id ?? 0).compareTo(b.id ?? 0);
      });

    var monthlyTotal = 0.0;
    for (var i = 1; i < sorted.length; i++) {
      final current = sorted[i];
      final previous = sorted[i - 1];
      if (current.recordedAt.year == year && current.recordedAt.month == month) {
        final delta = current.meterValue - previous.meterValue;
        if (delta > 0) {
          monthlyTotal += delta;
        }
      }
    }

    return monthlyTotal;
  }

  /// Computes spending, remaining budget, utilization percentage, and alert status.
  static MonthlyBudgetSummary computeSummary({
    required List<ElectricityReading> readings,
    required BudgetSettings settings,
    required DateTime referenceDate,
  }) {
    final monthlyUnits = computeMonthlyConsumption(
      readings,
      year: referenceDate.year,
      month: referenceDate.month,
    );

    if (!settings.isConfigured) {
      return MonthlyBudgetSummary(
        settings: settings,
        year: referenceDate.year,
        month: referenceDate.month,
        monthlyUnits: monthlyUnits,
        estimatedSpending: 0,
        remainingBudget: 0,
        utilizationPercentage: 0,
        status: BudgetStatusLevel.notConfigured,
      );
    }

    final estimatedSpending = monthlyUnits * settings.ratePerUnit;
    final remainingBudget = settings.monthlyBudget - estimatedSpending;
    final utilizationPercentage = (estimatedSpending / settings.monthlyBudget) * 100;

    final BudgetStatusLevel status;
    if (estimatedSpending > settings.monthlyBudget) {
      status = BudgetStatusLevel.exceeded;
    } else if (utilizationPercentage >= AppConstants.budgetWarningThresholdPercent) {
      status = BudgetStatusLevel.warning;
    } else {
      status = BudgetStatusLevel.normal;
    }

    return MonthlyBudgetSummary(
      settings: settings,
      year: referenceDate.year,
      month: referenceDate.month,
      monthlyUnits: monthlyUnits,
      estimatedSpending: estimatedSpending,
      remainingBudget: remainingBudget,
      utilizationPercentage: utilizationPercentage,
      status: status,
    );
  }
}

/// SQLite-backed implementation of [BudgetService].
class SqliteBudgetService implements BudgetService {
  SqliteBudgetService({
    required int userId,
    DatabaseHelper? databaseHelper,
  })  : _databaseHelper = databaseHelper ?? DatabaseHelper.instance,
        _userId = userId;

  final DatabaseHelper _databaseHelper;
  final int _userId;

  @override
  Future<BudgetSettings> getSettings() async {
    final db = await _databaseHelper.database;
    final rows = await db.query(
      AppConstants.budgetSettingsTable,
      where: 'user_id = ?',
      whereArgs: <Object?>[_userId],
      limit: 1,
    );
    if (rows.isEmpty) {
      return const BudgetSettings.empty();
    }
    return BudgetSettings.fromMap(rows.first);
  }

  @override
  Future<void> saveSettings(BudgetSettings settings) async {
    final db = await _databaseHelper.database;
    final updated = settings.copyWith(updatedAt: DateTime.now());
    await db.insert(
      AppConstants.budgetSettingsTable,
      updated.toMap(userId: _userId),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }
}
