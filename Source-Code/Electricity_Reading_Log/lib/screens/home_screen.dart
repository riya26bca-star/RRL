import 'package:flutter/material.dart';

import '../models/budget_settings.dart';
import '../models/electricity_reading.dart';
import '../services/auth_service.dart';
import '../services/budget_service.dart';
import '../services/reading_service.dart';
import '../utils/app_constants.dart';
import '../utils/date_formatter.dart';
import '../widgets/budget_card.dart';
import '../widgets/empty_readings_view.dart';
import '../widgets/reading_card.dart';
import '../widgets/summary_header.dart';
import 'add_reading_screen.dart';
import 'budget_settings_screen.dart';

/// Primary screen displaying summary stats, monthly budget, and electricity readings.
class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    this.readingService,
    this.budgetService,
    this.referenceDate,
    this.userId,
    this.onLogout,
  });

  final ReadingService? readingService;
  final BudgetService? budgetService;
  final DateTime? referenceDate;
  final int? userId;
  final Future<void> Function()? onLogout;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late final ReadingService _readingService;
  late final BudgetService _budgetService;
  List<ElectricityReading> _readings = const [];
  BudgetSettings _budgetSettings = const BudgetSettings.empty();
  bool _isLoading = true;
  String? _errorMessage;

  DateTime get _currentMonthReference => widget.referenceDate ?? DateTime.now();

  @override
  void initState() {
    super.initState();
    _readingService = widget.readingService ??
        SqliteReadingService(
          userId: widget.userId ?? (throw ArgumentError('A local account is required.')),
        );
    _budgetService = widget.budgetService ??
        SqliteBudgetService(
          userId: widget.userId ?? (throw ArgumentError('A local account is required.')),
        );
    _loadData();
  }

  Future<void> _loadData({bool notifyOnBudgetThreshold = false}) async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final results = await Future.wait<Object>([
        _readingService.getAllReadings(),
        _budgetService.getSettings(),
      ]);
      final readings = results[0] as List<ElectricityReading>;
      final settings = results[1] as BudgetSettings;
      if (!mounted) {
        return;
      }
      setState(() {
        _readings = readings;
        _budgetSettings = settings;
        _isLoading = false;
      });
      if (notifyOnBudgetThreshold) {
        final summary = BudgetService.computeSummary(
          readings: readings,
          settings: settings,
          referenceDate: _currentMonthReference,
        );
        _showThresholdSnackBarIfNeeded(summary);
      }
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _errorMessage = 'Failed to load data: $error';
        _isLoading = false;
      });
    }
  }

  void _showThresholdSnackBarIfNeeded(MonthlyBudgetSummary summary) {
    if (!mounted || (!summary.isWarning && !summary.isExceeded)) {
      return;
    }
    final symbol = summary.settings.currencySymbol;
    final percentText = DateFormatter.formatPercentage(summary.utilizationPercentage);
    final message = summary.isExceeded
        ? 'Budget exceeded! Over by '
            '${DateFormatter.formatCurrency(summary.remainingBudget.abs(), symbol)} '
            '($percentText used).'
        : 'Budget warning: You have reached $percentText of your monthly budget.';

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: summary.isExceeded
              ? Theme.of(context).colorScheme.error
              : const Color(0xFFD97706),
        ),
      );
  }

  Future<void> _openReadingForm({ElectricityReading? existingReading}) async {
    final result = await Navigator.of(context).push<ElectricityReading>(
      MaterialPageRoute<ElectricityReading>(
        builder: (context) => AddReadingScreen(existingReading: existingReading),
      ),
    );
    if (result == null) {
      return;
    }

    try {
      if (existingReading == null) {
        await _readingService.addReading(result);
      } else {
        await _readingService.updateReading(result);
      }
      await _loadData(notifyOnBudgetThreshold: true);
    } catch (error) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not save reading: $error')),
      );
    }
  }

  Future<void> _openBudgetSettings() async {
    final updated = await Navigator.of(context).push<BudgetSettings>(
      MaterialPageRoute<BudgetSettings>(
        builder: (context) => BudgetSettingsScreen(
          initialSettings: _budgetSettings,
          readings: _readings,
          referenceDate: _currentMonthReference,
        ),
      ),
    );
    if (updated == null) {
      return;
    }

    try {
      await _budgetService.saveSettings(updated);
      await _loadData(notifyOnBudgetThreshold: true);
    } catch (error) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not save budget settings: $error')),
      );
    }
  }

  Future<void> _confirmDelete(ElectricityReading reading) async {
    final id = reading.id;
    if (id == null) {
      return;
    }

    Future<void> _confirmLogout() async {
      final onLogout = widget.onLogout;
      if (onLogout == null) {
        return;
      }
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Log out?'),
          content: const Text('You will need your password to sign in again.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Log out'),
            ),
          ],
        ),
      );
      if (confirmed != true) {
        return;
      }
      try {
        await onLogout();
      } on AuthStorageException catch (error) {
        if (!mounted) {
          return;
        }
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(error.message)),
        );
      }
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete reading?'),
        content: const Text('This reading will be permanently removed from your log.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) {
      return;
    }

    try {
      await _readingService.deleteReading(id);
      await _loadData();
    } catch (error) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not delete reading: $error')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final entries = ReadingService.computeEntries(_readings);
    final totalConsumption = ReadingService.computeTotalConsumption(_readings);
    final latestValue = entries.isNotEmpty ? entries.first.reading.meterValue : null;
    final budgetSummary = BudgetService.computeSummary(
      readings: _readings,
      settings: _budgetSettings,
      referenceDate: _currentMonthReference,
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text(AppConstants.appName),
        actions: [
          IconButton(
            tooltip: 'Budget settings',
            onPressed: _openBudgetSettings,
            icon: const Icon(Icons.account_balance_wallet_outlined),
          ),
          if (widget.onLogout != null)
            IconButton(
              tooltip: 'Log out',
              onPressed: _confirmLogout,
              icon: const Icon(Icons.logout),
            ),
        ],
      ),
      body: _buildBody(entries, latestValue, totalConsumption, budgetSummary),
      floatingActionButton: _readings.isEmpty
          ? null
          : FloatingActionButton.extended(
              onPressed: () => _openReadingForm(),
              icon: const Icon(Icons.add),
              label: const Text('Add Reading'),
            ),
    );
  }

  Widget _buildBody(
    List<ReadingEntry> entries,
    double? latestValue,
    double totalConsumption,
    MonthlyBudgetSummary budgetSummary,
  ) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_errorMessage != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_errorMessage!, textAlign: TextAlign.center),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: _loadData,
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
      );
    }

    if (entries.isEmpty) {
      return Column(
        children: [
          BudgetCard(
            summary: budgetSummary,
            onConfigurePressed: _openBudgetSettings,
          ),
          Expanded(
            child: EmptyReadingsView(
              onAddPressed: () => _openReadingForm(),
            ),
          ),
        ],
      );
    }

    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
          child: SummaryHeader(
            readingCount: entries.length,
            latestValue: latestValue,
            totalConsumption: totalConsumption,
          ),
        ),
        SliverToBoxAdapter(
          child: BudgetCard(
            summary: budgetSummary,
            onConfigurePressed: _openBudgetSettings,
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.only(bottom: 88),
          sliver: SliverList.builder(
            itemCount: entries.length,
            itemBuilder: (context, index) {
              final entry = entries[index];
              return ReadingCard(
                entry: entry,
                onEdit: () => _openReadingForm(existingReading: entry.reading),
                onDelete: () => _confirmDelete(entry.reading),
              );
            },
          ),
        ),
      ],
    );
  }
}
