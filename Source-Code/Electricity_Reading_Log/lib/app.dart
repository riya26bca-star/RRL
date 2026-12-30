import 'dart:async';

import 'package:flutter/material.dart';

import 'models/local_user.dart';
import 'screens/home_screen.dart';
import 'screens/login_screen.dart';
import 'services/auth_service.dart';
import 'services/budget_service.dart';
import 'services/reading_service.dart';
import 'utils/app_constants.dart';
import 'utils/app_theme.dart';

class ElectricityReadingApp extends StatefulWidget {
  const ElectricityReadingApp({
    super.key,
    this.authService,
    this.requireAuthentication = true,
    this.readingService,
    this.budgetService,
    this.referenceDate,
  });

  final AuthService? authService;
  final bool requireAuthentication;
  final ReadingService? readingService;
  final BudgetService? budgetService;
  final DateTime? referenceDate;

  @override
  State<ElectricityReadingApp> createState() => _ElectricityReadingAppState();
}

class _ElectricityReadingAppState extends State<ElectricityReadingApp> {
  late final AuthService _authService;

  @override
  void initState() {
    super.initState();
    _authService = widget.authService ?? SqliteAuthService();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: AppConstants.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: ThemeMode.system,
      home: widget.requireAuthentication
          ? _AuthGate(
              authService: _authService,
              readingService: widget.readingService,
              budgetService: widget.budgetService,
              referenceDate: widget.referenceDate,
            )
          : HomeScreen(
              readingService: widget.readingService,
              budgetService: widget.budgetService,
              referenceDate: widget.referenceDate,
            ),
    );
  }
}

class _AuthGate extends StatefulWidget {
  const _AuthGate({
    required this.authService,
    this.readingService,
    this.budgetService,
    this.referenceDate,
  });

  final AuthService authService;
  final ReadingService? readingService;
  final BudgetService? budgetService;
  final DateTime? referenceDate;

  @override
  State<_AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<_AuthGate> {
  LocalUser? _user;
  AuthStorageException? _restoreError;
  bool _isRestoring = true;

  @override
  void initState() {
    super.initState();
    unawaited(_restoreSession());
  }

  Future<void> _restoreSession() async {
    setState(() {
      _isRestoring = true;
      _restoreError = null;
    });
    try {
      final user = await widget.authService.restoreSession();
      if (!mounted) {
        return;
      }
      setState(() {
        _user = user;
        _isRestoring = false;
      });
    } on AuthStorageException catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _restoreError = error;
        _isRestoring = false;
      });
    }
  }

  void _onAuthenticated(LocalUser user) {
    setState(() => _user = user);
  }

  Future<void> _logout() async {
    await widget.authService.logout();
    if (mounted) {
      setState(() => _user = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isRestoring) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }
    final restoreError = _restoreError;
    if (restoreError != null) {
      return Scaffold(
        appBar: AppBar(title: const Text(AppConstants.appName)),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(restoreError.message, textAlign: TextAlign.center),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: _restoreSession,
                  child: const Text('Retry'),
                ),
              ],
            ),
          ),
        ),
      );
    }
    final user = _user;
    if (user != null) {
      return HomeScreen(
        readingService: widget.readingService,
        budgetService: widget.budgetService,
        referenceDate: widget.referenceDate,
        userId: user.id,
        onLogout: _logout,
      );
    }
    return LoginScreen(
      authService: widget.authService,
      onAuthenticated: _onAuthenticated,
    );
  }
}
