/// Locally persisted monthly electricity budget and tariff rate configuration.
class BudgetSettings {
  const BudgetSettings({
    required this.monthlyBudget,
    required this.ratePerUnit,
    this.currencySymbol = '\$',
    this.updatedAt,
  });

  const BudgetSettings.empty()
      : monthlyBudget = 0,
        ratePerUnit = 0,
        currencySymbol = '\$',
        updatedAt = null;

  final double monthlyBudget;
  final double ratePerUnit;
  final String currencySymbol;
  final DateTime? updatedAt;

  bool get isConfigured => monthlyBudget > 0 && ratePerUnit > 0;

  BudgetSettings copyWith({
    double? monthlyBudget,
    double? ratePerUnit,
    String? currencySymbol,
    DateTime? updatedAt,
  }) {
    return BudgetSettings(
      monthlyBudget: monthlyBudget ?? this.monthlyBudget,
      ratePerUnit: ratePerUnit ?? this.ratePerUnit,
      currencySymbol: currencySymbol ?? this.currencySymbol,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, Object?> toMap({required int userId}) {
    return <String, Object?>{
      'user_id': userId,
      'monthly_budget': monthlyBudget,
      'rate_per_unit': ratePerUnit,
      'currency_symbol': currencySymbol,
      'updated_at': updatedAt?.toIso8601String(),
    };
  }

  factory BudgetSettings.fromMap(Map<String, Object?> map) {
    final rawUpdatedAt = map['updated_at'] as String?;
    return BudgetSettings(
      monthlyBudget: (map['monthly_budget'] as num?)?.toDouble() ?? 0,
      ratePerUnit: (map['rate_per_unit'] as num?)?.toDouble() ?? 0,
      currencySymbol: (map['currency_symbol'] as String?) ?? '\$',
      updatedAt: rawUpdatedAt != null ? DateTime.tryParse(rawUpdatedAt) : null,
    );
  }
}

/// Alert state for monthly budget utilization.
enum BudgetStatusLevel {
  notConfigured,
  normal,
  warning,
  exceeded,
}

/// Calculated spending metrics for a specific calendar month.
class MonthlyBudgetSummary {
  const MonthlyBudgetSummary({
    required this.settings,
    required this.year,
    required this.month,
    required this.monthlyUnits,
    required this.estimatedSpending,
    required this.remainingBudget,
    required this.utilizationPercentage,
    required this.status,
  });

  final BudgetSettings settings;
  final int year;
  final int month;
  final double monthlyUnits;
  final double estimatedSpending;
  final double remainingBudget;
  final double utilizationPercentage;
  final BudgetStatusLevel status;

  DateTime get monthDate => DateTime(year, month);

  bool get isWarning => status == BudgetStatusLevel.warning;

  bool get isExceeded => status == BudgetStatusLevel.exceeded;
}
