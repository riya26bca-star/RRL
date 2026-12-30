import 'package:electricity_reading_log/app.dart';
import 'package:electricity_reading_log/models/budget_settings.dart';
import 'package:electricity_reading_log/models/electricity_reading.dart';
import 'package:electricity_reading_log/services/budget_service.dart';
import 'package:electricity_reading_log/services/reading_service.dart';
import 'package:electricity_reading_log/utils/date_formatter.dart';
import 'package:electricity_reading_log/utils/validators.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _InMemoryReadingService implements ReadingService {
  _InMemoryReadingService([List<ElectricityReading>? initial])
      : _items = List<ElectricityReading>.from(initial ?? const []);

  final List<ElectricityReading> _items;
  int _nextId = 1;

  @override
  Future<List<ElectricityReading>> getAllReadings() async {
    return List<ElectricityReading>.from(_items);
  }

  @override
  Future<ElectricityReading> addReading(ElectricityReading reading) async {
    final created = reading.copyWith(id: _nextId++);
    _items.add(created);
    return created;
  }

  @override
  Future<void> updateReading(ElectricityReading reading) async {
    final index = _items.indexWhere((item) => item.id == reading.id);
    if (index != -1) {
      _items[index] = reading;
    }
  }

  @override
  Future<void> deleteReading(int id) async {
    _items.removeWhere((item) => item.id == id);
  }
}

class _InMemoryBudgetService implements BudgetService {
  _InMemoryBudgetService([this._settings = const BudgetSettings.empty()]);

  BudgetSettings _settings;

  @override
  Future<BudgetSettings> getSettings() async => _settings;

  @override
  Future<void> saveSettings(BudgetSettings settings) async {
    _settings = settings;
  }
}

void main() {
  test('Validators reject invalid meter values and non-positive budget values', () {
    expect(Validators.validateMeterValue(''), isNotNull);
    expect(Validators.validateMeterValue('abc'), isNotNull);
    expect(Validators.validateMeterValue('-5'), isNotNull);
    expect(Validators.validateMeterValue('1200.5'), isNull);

    expect(Validators.validatePositiveNumber('', fieldName: 'monthly budget'), isNotNull);
    expect(Validators.validatePositiveNumber('0', fieldName: 'monthly budget'), isNotNull);
    expect(Validators.validatePositiveNumber('-10', fieldName: 'electricity rate'), isNotNull);
    expect(Validators.validatePositiveNumber('1500', fieldName: 'monthly budget'), isNull);
  });

  test('DateFormatter formats currency and negative amounts cleanly', () {
    expect(DateFormatter.formatCurrency(1250.5, '\$'), '\$1,250.50');
    expect(DateFormatter.formatCurrency(-42.25, '₹'), '-₹42.25');
    expect(DateFormatter.formatPercentage(80), '80%');
    expect(DateFormatter.formatPercentage(84.56), '84.6%');
  });

  test('ReadingService computes chronological deltas and total consumption', () {
    final readings = [
      ElectricityReading(
        id: 1,
        meterValue: 1000,
        recordedAt: DateTime(2026, 1, 1),
      ),
      ElectricityReading(
        id: 2,
        meterValue: 1125.5,
        recordedAt: DateTime(2026, 2, 1),
      ),
    ];

    final entries = ReadingService.computeEntries(readings);
    expect(entries.length, 2);
    expect(entries.first.reading.id, 2);
    expect(entries.first.unitsUsed, 125.5);
    expect(entries.last.unitsUsed, isNull);
    expect(ReadingService.computeTotalConsumption(readings), 125.5);
  });

  test('BudgetService computes monthly usage across month boundaries', () {
    final readings = [
      ElectricityReading(id: 1, meterValue: 1000, recordedAt: DateTime(2026, 1, 10)),
      ElectricityReading(id: 2, meterValue: 1050, recordedAt: DateTime(2026, 1, 31)),
      ElectricityReading(id: 3, meterValue: 1130, recordedAt: DateTime(2026, 2, 12)),
      ElectricityReading(id: 4, meterValue: 1200, recordedAt: DateTime(2026, 2, 25)),
    ];

    final febUnits = BudgetService.computeMonthlyConsumption(readings, year: 2026, month: 2);
    expect(febUnits, 150);
  });

  test('BudgetService reports normal, 80% warning, and exceeded alert states', () {
    final readings = [
      ElectricityReading(id: 1, meterValue: 100, recordedAt: DateTime(2026, 12, 1)),
      ElectricityReading(id: 2, meterValue: 180, recordedAt: DateTime(2026, 12, 15)),
    ];
    final refDate = DateTime(2026, 12, 28);

    final unconfigured = BudgetService.computeSummary(
      readings: readings,
      settings: const BudgetSettings.empty(),
      referenceDate: refDate,
    );
    expect(unconfigured.status, BudgetStatusLevel.notConfigured);

    final normal = BudgetService.computeSummary(
      readings: readings,
      settings: const BudgetSettings(monthlyBudget: 1000, ratePerUnit: 5),
      referenceDate: refDate,
    );
    expect(normal.status, BudgetStatusLevel.normal);
    expect(normal.estimatedSpending, 400);
    expect(normal.remainingBudget, 600);
    expect(normal.utilizationPercentage, 40);

    final warning = BudgetService.computeSummary(
      readings: readings,
      settings: const BudgetSettings(monthlyBudget: 1000, ratePerUnit: 10),
      referenceDate: refDate,
    );
    expect(warning.status, BudgetStatusLevel.warning);
    expect(warning.estimatedSpending, 800);
    expect(warning.remainingBudget, 200);
    expect(warning.utilizationPercentage, 80);

    final exceeded = BudgetService.computeSummary(
      readings: readings,
      settings: const BudgetSettings(monthlyBudget: 1000, ratePerUnit: 15),
      referenceDate: refDate,
    );
    expect(exceeded.status, BudgetStatusLevel.exceeded);
    expect(exceeded.estimatedSpending, 1200);
    expect(exceeded.remainingBudget, -200);
    expect(exceeded.utilizationPercentage, 120);
  });

  testWidgets('HomeScreen displays empty state and Set Budget prompt when unconfigured', (tester) async {
    await tester.pumpWidget(
      ElectricityReadingApp(
        requireAuthentication: false,
        readingService: _InMemoryReadingService(),
        budgetService: _InMemoryBudgetService(),
        referenceDate: DateTime(2026, 12, 28),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Electricity Reading Log'), findsOneWidget);
    expect(find.text('No readings yet'), findsOneWidget);
    expect(find.text('Set Budget'), findsOneWidget);
  });

  testWidgets('HomeScreen shows 80% warning banner when spending reaches threshold', (tester) async {
    final readings = [
      ElectricityReading(id: 1, meterValue: 500, recordedAt: DateTime(2026, 12, 1)),
      ElectricityReading(id: 2, meterValue: 585, recordedAt: DateTime(2026, 12, 20)),
    ];
    final budgetService = _InMemoryBudgetService(
      const BudgetSettings(monthlyBudget: 1000, ratePerUnit: 10, currencySymbol: '₹'),
    );

    await tester.pumpWidget(
      ElectricityReadingApp(
        requireAuthentication: false,
        readingService: _InMemoryReadingService(readings),
        budgetService: budgetService,
        referenceDate: DateTime(2026, 12, 28),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('85% used'), findsOneWidget);
    expect(find.text('₹850.00'), findsOneWidget);
    expect(find.text('₹150.00'), findsOneWidget);
    expect(find.textContaining('Warning: You have reached 85%'), findsOneWidget);
  });

  testWidgets('HomeScreen shows exceeded alert and updates when budget rate changes', (tester) async {
    final readings = [
      ElectricityReading(id: 1, meterValue: 500, recordedAt: DateTime(2026, 12, 1)),
      ElectricityReading(id: 2, meterValue: 610, recordedAt: DateTime(2026, 12, 20)),
    ];
    final budgetService = _InMemoryBudgetService(
      const BudgetSettings(monthlyBudget: 1000, ratePerUnit: 10, currencySymbol: '\$'),
    );

    await tester.pumpWidget(
      ElectricityReadingApp(
        requireAuthentication: false,
        readingService: _InMemoryReadingService(readings),
        budgetService: budgetService,
        referenceDate: DateTime(2026, 12, 28),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('110% used'), findsOneWidget);
    expect(find.text('Over Budget'), findsOneWidget);
    expect(find.textContaining('Alert: Budget exceeded by \$100.00'), findsOneWidget);

    await tester.tap(find.byTooltip('Edit budget settings'));
    await tester.pumpAndSettle();

    final rateField = find.widgetWithText(TextFormField, 'Electricity Rate (\$ per kWh)');
    await tester.enterText(rateField, '5');
    final saveButton = find.text('Save Budget Settings');
    await tester.ensureVisible(saveButton);
    await tester.tap(saveButton);
    await tester.pumpAndSettle();

    expect(find.text('55% used'), findsOneWidget);
    expect(find.text('\$550.00'), findsOneWidget);
    expect(find.text('\$450.00'), findsOneWidget);
    expect(find.textContaining('Alert: Budget exceeded'), findsNothing);
  });
}
