/// Application-wide constants.
abstract final class AppConstants {
  static const String appName = 'Electricity Reading Log';
  static const String databaseName = 'electricity_reading_log.db';
  static const int databaseVersion = 4;
  static const String readingsTable = 'electricity_readings';
  static const String budgetSettingsTable = 'user_budget_settings';
  static const String legacyBudgetSettingsTable = 'budget_settings';
  static const String usersTable = 'local_users';
  static const String sessionTable = 'auth_session';
  static const String unitLabel = 'kWh';
  static const double budgetWarningThresholdPercent = 80.0;
  static const List<String> supportedCurrencies = <String>['\$', '₹', '€', '£'];
}
