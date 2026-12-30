import 'package:intl/intl.dart';

/// Formatting helpers for dates, times, and meter values.
abstract final class DateFormatter {
  static final DateFormat _dateFormat = DateFormat('dd MMM yyyy');
  static final DateFormat _dateTimeFormat = DateFormat('dd MMM yyyy, hh:mm a');
  static final DateFormat _monthYearFormat = DateFormat('MMMM yyyy');
  static final NumberFormat _valueFormat = NumberFormat('#,##0.##');
  static final NumberFormat _currencyFormat = NumberFormat('#,##0.00');
  static final NumberFormat _percentFormat = NumberFormat('0.#');

  static String formatDate(DateTime dateTime) => _dateFormat.format(dateTime);

  static String formatDateTime(DateTime dateTime) => _dateTimeFormat.format(dateTime);

  static String formatMonthYear(DateTime dateTime) => _monthYearFormat.format(dateTime);

  static String formatMeterValue(double value) => _valueFormat.format(value);

  static String formatCurrency(double amount, String symbol) {
    final formatted = _currencyFormat.format(amount.abs());
    return amount < 0 ? '-$symbol$formatted' : '$symbol$formatted';
  }

  static String formatPercentage(double percentage) => '${_percentFormat.format(percentage)}%';

  static String formatDelta(double delta) {
    final prefix = delta >= 0 ? '+' : '';
    return '$prefix${_valueFormat.format(delta)}';
  }
}
