import 'package:flutter/services.dart';

class InputGuard {
  // Email: only characters that can legally appear in a normal email
  static final _emailAllowed = RegExp(r'[a-zA-Z0-9@._+\-]');
  static final _emailRegex = RegExp(
    r'^[a-zA-Z0-9._+\-]+@[a-zA-Z0-9\-]+(\.[a-zA-Z0-9\-]+)+$',
  );

  // Characters commonly used in XSS / SQL / command injection
  static final _dangerous = RegExp(r'''[<>"'`;\\{}\[\]|$%^*()=]''');
  // Control characters (null byte, newline, tab, etc.)
  static final _control = RegExp(r'[\u0000-\u001F\u007F]');

  /// Blocks bad characters as the user types (they simply don't appear)
  static List<TextInputFormatter> email() => [
    FilteringTextInputFormatter.allow(_emailAllowed),
    LengthLimitingTextInputFormatter(100),
    FilteringTextInputFormatter.deny(RegExp(r'\s')),
  ];

  static List<TextInputFormatter> password() => [
    FilteringTextInputFormatter.deny(_control),
    FilteringTextInputFormatter.deny(RegExp(r'\s')),
    LengthLimitingTextInputFormatter(64),
  ];

  // ---- Validators (run on submit, also catch paste/autofill) ----
  static String? validateEmail(String? v) {
    final value = v?.trim() ?? '';
    if (value.isEmpty) return 'Email is required';
    if (_dangerous.hasMatch(value) || _control.hasMatch(value)) {
      return 'Email contains invalid characters';
    }
    if (!_emailRegex.hasMatch(value)) return 'Enter a valid email';
    return null;
  }

  static String? validatePassword(String? v) {
    final value = v ?? '';
    if (value.isEmpty) return 'Password is required';
    if (value.length < 6) return 'Password must be at least 6 characters';
    if (_control.hasMatch(value)) return 'Password contains invalid characters';
    return null;
  }
}
