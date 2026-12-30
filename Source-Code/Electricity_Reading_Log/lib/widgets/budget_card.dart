import 'package:flutter/material.dart';

import '../models/budget_settings.dart';
import '../utils/app_constants.dart';
import '../utils/date_formatter.dart';

/// Displays monthly budget spending, remaining balance, utilization, and threshold alerts.
class BudgetCard extends StatelessWidget {
  const BudgetCard({
    super.key,
    required this.summary,
    required this.onConfigurePressed,
  });

  final MonthlyBudgetSummary summary;
  final VoidCallback onConfigurePressed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    if (!summary.settings.isConfigured) {
      return Card(
        margin: const EdgeInsets.fromLTRB(16, 4, 16, 8),
        elevation: 0,
        color: colorScheme.surfaceContainerHighest,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Icon(
                Icons.account_balance_wallet_outlined,
                color: colorScheme.primary,
                size: 32,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Monthly Budget',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Set a budget and electricity rate to track spending.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              FilledButton.tonal(
                onPressed: onConfigurePressed,
                child: const Text('Set Budget'),
              ),
            ],
          ),
        ),
      );
    }

    final symbol = summary.settings.currencySymbol;
    final palette = _BudgetPalette.fromStatus(summary.status, theme);
    final clampedProgress = (summary.utilizationPercentage / 100).clamp(0.0, 1.0);
    final isOverBudget = summary.remainingBudget < 0;

    return Card(
      margin: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Monthly Budget',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        DateFormatter.formatMonthYear(summary.monthDate),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                Text(
                  '${DateFormatter.formatPercentage(summary.utilizationPercentage)} used',
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: palette.accent,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                IconButton(
                  tooltip: 'Edit budget settings',
                  onPressed: onConfigurePressed,
                  icon: const Icon(Icons.edit_outlined),
                ),
              ],
            ),
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: clampedProgress,
                minHeight: 10,
                backgroundColor: colorScheme.surfaceContainerHighest,
                valueColor: AlwaysStoppedAnimation<Color>(palette.accent),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: _BudgetMetric(
                    label: 'Est. Spending',
                    value: DateFormatter.formatCurrency(summary.estimatedSpending, symbol),
                    valueColor: palette.accent,
                  ),
                ),
                Expanded(
                  child: _BudgetMetric(
                    label: 'Budget',
                    value: DateFormatter.formatCurrency(summary.settings.monthlyBudget, symbol),
                  ),
                ),
                Expanded(
                  child: _BudgetMetric(
                    label: isOverBudget ? 'Over Budget' : 'Remaining',
                    value: DateFormatter.formatCurrency(
                      isOverBudget ? summary.remainingBudget.abs() : summary.remainingBudget,
                      symbol,
                    ),
                    valueColor: isOverBudget ? colorScheme.error : null,
                    alignment: CrossAxisAlignment.end,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              'Usage: ${DateFormatter.formatMeterValue(summary.monthlyUnits)} ${AppConstants.unitLabel} '
              '× ${DateFormatter.formatCurrency(summary.settings.ratePerUnit, symbol)}/${AppConstants.unitLabel}',
              style: theme.textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            if (summary.isWarning || summary.isExceeded) ...[
              const SizedBox(height: 12),
              _BudgetAlertBanner(
                summary: summary,
                palette: palette,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _BudgetMetric extends StatelessWidget {
  const _BudgetMetric({
    required this.label,
    required this.value,
    this.valueColor,
    this.alignment = CrossAxisAlignment.start,
  });

  final String label;
  final String value;
  final Color? valueColor;
  final CrossAxisAlignment alignment;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: alignment,
      children: [
        Text(
          label,
          style: theme.textTheme.labelSmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w700,
            color: valueColor,
          ),
        ),
      ],
    );
  }
}

class _BudgetAlertBanner extends StatelessWidget {
  const _BudgetAlertBanner({
    required this.summary,
    required this.palette,
  });

  final MonthlyBudgetSummary summary;
  final _BudgetPalette palette;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final symbol = summary.settings.currencySymbol;
    final percentText = DateFormatter.formatPercentage(summary.utilizationPercentage);
    final message = summary.isExceeded
        ? 'Alert: Budget exceeded by '
            '${DateFormatter.formatCurrency(summary.remainingBudget.abs(), symbol)} '
            '($percentText used).'
        : 'Warning: You have reached $percentText of your monthly budget.';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: palette.bannerBackground,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            summary.isExceeded ? Icons.error_outline : Icons.warning_amber_rounded,
            size: 18,
            color: palette.bannerForeground,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: theme.textTheme.bodySmall?.copyWith(
                color: palette.bannerForeground,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BudgetPalette {
  const _BudgetPalette({
    required this.accent,
    required this.bannerBackground,
    required this.bannerForeground,
  });

  final Color accent;
  final Color bannerBackground;
  final Color bannerForeground;

  factory _BudgetPalette.fromStatus(BudgetStatusLevel status, ThemeData theme) {
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    switch (status) {
      case BudgetStatusLevel.exceeded:
        return _BudgetPalette(
          accent: colorScheme.error,
          bannerBackground: colorScheme.errorContainer,
          bannerForeground: colorScheme.onErrorContainer,
        );
      case BudgetStatusLevel.warning:
        return _BudgetPalette(
          accent: isDark ? const Color(0xFFF59E0B) : const Color(0xFFD97706),
          bannerBackground: isDark ? const Color(0xFF451A03) : const Color(0xFFFEF3C7),
          bannerForeground: isDark ? const Color(0xFFFCD34D) : const Color(0xFF92400E),
        );
      case BudgetStatusLevel.normal:
      case BudgetStatusLevel.notConfigured:
        return _BudgetPalette(
          accent: colorScheme.primary,
          bannerBackground: colorScheme.primaryContainer,
          bannerForeground: colorScheme.onPrimaryContainer,
        );
    }
  }
}
