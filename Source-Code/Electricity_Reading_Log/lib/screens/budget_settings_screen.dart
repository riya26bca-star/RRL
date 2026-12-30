import 'package:flutter/material.dart';

import '../models/budget_settings.dart';
import '../models/electricity_reading.dart';
import '../services/budget_service.dart';
import '../utils/app_constants.dart';
import '../utils/date_formatter.dart';
import '../utils/validators.dart';

/// Form screen for configuring the monthly electricity budget and rate per kWh.
class BudgetSettingsScreen extends StatefulWidget {
  const BudgetSettingsScreen({
    super.key,
    required this.initialSettings,
    required this.readings,
    required this.referenceDate,
  });

  final BudgetSettings initialSettings;
  final List<ElectricityReading> readings;
  final DateTime referenceDate;

  @override
  State<BudgetSettingsScreen> createState() => _BudgetSettingsScreenState();
}

class _BudgetSettingsScreenState extends State<BudgetSettingsScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _budgetController;
  late final TextEditingController _rateController;
  late String _selectedCurrency;

  @override
  void initState() {
    super.initState();
    final initial = widget.initialSettings;
    _budgetController = TextEditingController(
      text: initial.monthlyBudget > 0 ? initial.monthlyBudget.toString() : '',
    );
    _rateController = TextEditingController(
      text: initial.ratePerUnit > 0 ? initial.ratePerUnit.toString() : '',
    );
    _selectedCurrency = AppConstants.supportedCurrencies.contains(initial.currencySymbol)
        ? initial.currencySymbol
        : AppConstants.supportedCurrencies.first;

    _budgetController.addListener(_onInputChanged);
    _rateController.addListener(_onInputChanged);
  }

  @override
  void dispose() {
    _budgetController
      ..removeListener(_onInputChanged)
      ..dispose();
    _rateController
      ..removeListener(_onInputChanged)
      ..dispose();
    super.dispose();
  }

  void _onInputChanged() {
    setState(() {});
  }

  MonthlyBudgetSummary _buildPreviewSummary() {
    final budget = double.tryParse(_budgetController.text.trim()) ?? 0;
    final rate = double.tryParse(_rateController.text.trim()) ?? 0;
    final previewSettings = BudgetSettings(
      monthlyBudget: budget > 0 ? budget : 0,
      ratePerUnit: rate > 0 ? rate : 0,
      currencySymbol: _selectedCurrency,
    );
    return BudgetService.computeSummary(
      readings: widget.readings,
      settings: previewSettings,
      referenceDate: widget.referenceDate,
    );
  }

  void _saveSettings() {
    final formState = _formKey.currentState;
    if (formState == null || !formState.validate()) {
      return;
    }

    final settings = BudgetSettings(
      monthlyBudget: double.parse(_budgetController.text.trim()),
      ratePerUnit: double.parse(_rateController.text.trim()),
      currencySymbol: _selectedCurrency,
      updatedAt: DateTime.now(),
    );
    Navigator.of(context).pop(settings);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final preview = _buildPreviewSummary();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Monthly Budget Settings'),
      ),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              DropdownButtonFormField<String>(
                value: _selectedCurrency,
                decoration: const InputDecoration(
                  labelText: 'Currency Symbol',
                  prefixIcon: Icon(Icons.currency_exchange_outlined),
                ),
                items: AppConstants.supportedCurrencies
                    .map(
                      (symbol) => DropdownMenuItem<String>(
                        value: symbol,
                        child: Text(symbol),
                      ),
                    )
                    .toList(),
                onChanged: (value) {
                  if (value != null) {
                    setState(() {
                      _selectedCurrency = value;
                    });
                  }
                },
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _budgetController,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                textInputAction: TextInputAction.next,
                decoration: InputDecoration(
                  labelText: 'Monthly Budget ($_selectedCurrency)',
                  hintText: 'e.g. 1500',
                  prefixIcon: const Icon(Icons.account_balance_wallet_outlined),
                ),
                validator: (value) => Validators.validatePositiveNumber(
                  value,
                  fieldName: 'monthly budget',
                ),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _rateController,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                textInputAction: TextInputAction.done,
                decoration: InputDecoration(
                  labelText: 'Electricity Rate ($_selectedCurrency per ${AppConstants.unitLabel})',
                  hintText: 'e.g. 8.50',
                  prefixIcon: const Icon(Icons.bolt_outlined),
                ),
                validator: (value) => Validators.validatePositiveNumber(
                  value,
                  fieldName: 'electricity rate',
                ),
              ),
              const SizedBox(height: 20),
              Card(
                elevation: 0,
                color: colorScheme.surfaceContainerHighest,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Preview (${DateFormatter.formatMonthYear(widget.referenceDate)})',
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Current month usage: '
                        '${DateFormatter.formatMeterValue(preview.monthlyUnits)} ${AppConstants.unitLabel}',
                        style: theme.textTheme.bodyMedium,
                      ),
                      if (preview.settings.isConfigured) ...[
                        const SizedBox(height: 4),
                        Text(
                          'Estimated spending: '
                          '${DateFormatter.formatCurrency(preview.estimatedSpending, _selectedCurrency)} '
                          '(${DateFormatter.formatPercentage(preview.utilizationPercentage)})',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                            color: preview.isExceeded
                                ? colorScheme.error
                                : colorScheme.onSurface,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          preview.remainingBudget < 0
                              ? 'Over budget by ${DateFormatter.formatCurrency(preview.remainingBudget.abs(), _selectedCurrency)}'
                              : 'Remaining: ${DateFormatter.formatCurrency(preview.remainingBudget, _selectedCurrency)}',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: preview.isExceeded
                                ? colorScheme.error
                                : colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ] else ...[
                        const SizedBox(height: 4),
                        Text(
                          'Enter a valid budget and rate to preview monthly spending.',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),
              FilledButton.icon(
                onPressed: _saveSettings,
                icon: const Icon(Icons.save_outlined),
                label: const Text('Save Budget Settings'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
