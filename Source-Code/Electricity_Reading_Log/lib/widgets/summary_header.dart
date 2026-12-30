import 'package:flutter/material.dart';

import '../utils/app_constants.dart';
import '../utils/date_formatter.dart';

/// Summary card showing latest reading, total recorded usage, and entry count.
class SummaryHeader extends StatelessWidget {
  const SummaryHeader({
    super.key,
    required this.readingCount,
    required this.latestValue,
    required this.totalConsumption,
  });

  final int readingCount;
  final double? latestValue;
  final double totalConsumption;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Card(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      color: colorScheme.primaryContainer,
      elevation: 0,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Expanded(
              child: _MetricColumn(
                label: 'Latest Reading',
                value: latestValue != null
                    ? '${DateFormatter.formatMeterValue(latestValue!)} ${AppConstants.unitLabel}'
                    : '--',
                valueStyle: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: colorScheme.onPrimaryContainer,
                ),
                labelStyle: theme.textTheme.labelMedium?.copyWith(
                  color: colorScheme.onPrimaryContainer,
                ),
              ),
            ),
            Expanded(
              child: _MetricColumn(
                label: 'Total Usage',
                value: '${DateFormatter.formatMeterValue(totalConsumption)} ${AppConstants.unitLabel}',
                valueStyle: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: colorScheme.onPrimaryContainer,
                ),
                labelStyle: theme.textTheme.labelMedium?.copyWith(
                  color: colorScheme.onPrimaryContainer,
                ),
              ),
            ),
            _MetricColumn(
              label: 'Entries',
              value: '$readingCount',
              valueStyle: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
                color: colorScheme.onPrimaryContainer,
              ),
              labelStyle: theme.textTheme.labelMedium?.copyWith(
                color: colorScheme.onPrimaryContainer,
              ),
              alignment: CrossAxisAlignment.end,
            ),
          ],
        ),
      ),
    );
  }
}

class _MetricColumn extends StatelessWidget {
  const _MetricColumn({
    required this.label,
    required this.value,
    required this.valueStyle,
    required this.labelStyle,
    this.alignment = CrossAxisAlignment.start,
  });

  final String label;
  final String value;
  final TextStyle? valueStyle;
  final TextStyle? labelStyle;
  final CrossAxisAlignment alignment;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: alignment,
      children: [
        Text(label, style: labelStyle),
        const SizedBox(height: 4),
        Text(value, style: valueStyle),
      ],
    );
  }
}
