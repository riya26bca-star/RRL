# Electricity Reading Log

Android-only Flutter app for recording electricity meter readings, estimating
usage and cost, and tracking a monthly budget. Accounts and app data are stored
locally on the device.

## Features

- Register and sign in with a local name, email, and password.
- Store passwords as salted PBKDF2-HMAC-SHA-256 hashes; never store plaintext passwords.
- Restore the signed-in session after restarting the app and log out from the dashboard.
- Keep each account's meter readings and budget settings separate.
- Add, edit, and delete readings with a date, time, and optional notes.
- View latest meter value, consumption, estimated monthly spending, and budget alerts.
- Show users that password recovery is unavailable for device-only accounts.

## Build and run

Install Flutter, the Flutter and Dart plugins for Android Studio, and an Android
SDK/emulator. From this directory, run:

```powershell
flutter pub get
flutter test
flutter run
```

The Android Gradle project loads Flutter's Gradle plugins and packages the
`sqflite` Android plugin. SQLite stores account profiles, readings, budgets, and
the persistent local session. Password hashes use PBKDF2-HMAC-SHA-256 with a
random per-account salt and 600,000 iterations. Accounts are not synchronized
or recoverable through a server.
