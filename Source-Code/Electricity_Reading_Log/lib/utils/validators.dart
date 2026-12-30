/// Form validation helpers for meter reading and budget inputs.
abstract final class Validators {
  static String? validateName(String? rawValue) {
    final name = rawValue?.trim() ?? '';
    if (name.isEmpty) {
      return 'Enter your name.';
    }
    if (name.length > 80) {
      return 'Name must be 80 characters or fewer.';
    }
    return null;
  }

  static String? validateEmail(String? rawValue) {
    final email = rawValue?.trim() ?? '';
    if (email.isEmpty) {
      return 'Enter your email address.';
    }
    if (email.length > 254 ||
        !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
      return 'Enter a valid email address.';
    }
    return null;
  }

  static String? validatePassword(String? rawValue) {
    final password = rawValue ?? '';
    if (password.isEmpty) {
      return 'Enter a password.';
    }
    if (password.length < 8) {
      return 'Password must be at least 8 characters.';
    }
    if (password.length > 128) {
      return 'Password must be 128 characters or fewer.';
    }
    return null;
  }

  static String? validatePasswordConfirmation(
    String? password,
    String? confirmation,
  ) {
    if ((confirmation ?? '').isEmpty) {
      return 'Confirm your password.';
    }
    if (password != confirmation) {
      return 'Passwords do not match.';
    }
    return null;
  }

  static String? validateMeterValue(String? rawValue) {
    final trimmed = rawValue?.trim() ?? '';
    if (trimmed.isEmpty) {
      return 'Enter the electricity meter reading.';
    }
    final parsed = double.tryParse(trimmed);
    if (parsed == null) {
      return 'Enter a valid numeric value.';
    }
    if (parsed < 0) {
      return 'Meter reading cannot be negative.';
    }
    return null;
  }

  static String? validatePositiveNumber(
    String? rawValue, {
    required String fieldName,
  }) {
    final trimmed = rawValue?.trim() ?? '';
    if (trimmed.isEmpty) {
      return 'Enter a $fieldName.';
    }
    final parsed = double.tryParse(trimmed);
    if (parsed == null) {
      return 'Enter a valid numeric value.';
    }
    if (parsed <= 0) {
      return '$fieldName must be greater than zero.';
    }
    return null;
  }
}
