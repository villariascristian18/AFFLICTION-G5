import 'dart:io' show Platform;

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

/// Security validation, error sanitization, and rate-limiting helpers.
class SecurityUtils {
  static const int maxNameLength = 80;
  static const int maxWordLength = 120;
  static const int maxTranslationLength = 600;
  static const int maxNotesLength = 1000;
  static const int maxReportLength = 1500;
  static const int maxFailedAttempts = 5;
  static const Duration lockoutDuration = Duration(seconds: 60);

  /// Returns true only inside automated `flutter test` runs on non-web targets.
  static bool get isTestEnvironment {
    if (kIsWeb) return false;
    try {
      return Platform.environment['FLUTTER_TEST'] == 'true';
    } catch (_) {
      return false;
    }
  }

  /// Strips control characters and normalizes surrounding whitespace.
  static String sanitizeInput(String raw, {int? maxLength}) {
    final cleaned = raw
        .replaceAll(RegExp(r'[\x00-\x08\x0B\x0C\x0E-\x1F\x7F]'), '')
        .trim();
    if (maxLength != null && cleaned.length > maxLength) {
      return cleaned.substring(0, maxLength);
    }
    return cleaned;
  }

  /// Normalizes lexicon keys for duplicate checks.
  static String normalizeLexiconKey(String value) {
    return value
        .trim()
        .toLowerCase()
        .replaceAll(RegExp(r'\s+'), ' ');
  }

  /// Validates email format without leaking regex internals.
  static bool isValidEmail(String email) {
    final clean = email.trim();
    if (clean.isEmpty || clean.length > 254) return false;
    return RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(clean);
  }

  /// Evaluates password rules and returns unmet requirements, or null when valid.
  static String? validatePasswordStrength(String password) {
    if (password.length < 8) {
      return 'Password must be at least 8 characters long.';
    }
    if (!RegExp(r'[A-Z]').hasMatch(password)) {
      return 'Password must include an uppercase letter.';
    }
    if (!RegExp(r'[a-z]').hasMatch(password)) {
      return 'Password must include a lowercase letter.';
    }
    if (!RegExp(r'[0-9]').hasMatch(password)) {
      return 'Password must include a number.';
    }
    if (!RegExp(r'[!@#\$%^&*(),.?":{}|<>\-_=+\[\]\\/;~`]').hasMatch(password)) {
      return 'Password must include a symbol (such as !, @, #, or \$).';
    }
    return null;
  }

  /// Individual checklist flags for password strength UI.
  static PasswordChecks checkPasswordRules(String password) {
    return PasswordChecks(
      hasMinLength: password.length >= 8,
      hasUppercase: RegExp(r'[A-Z]').hasMatch(password),
      hasLowercase: RegExp(r'[a-z]').hasMatch(password),
      hasDigit: RegExp(r'[0-9]').hasMatch(password),
      hasSymbol: RegExp(
        r'[!@#\$%^&*(),.?":{}|<>\-_=+\[\]\\/;~`]',
      ).hasMatch(password),
    );
  }

  /// Converts exceptions into user-safe messages without exposing internal details.
  static String safeErrorMessage(
    Object error, {
    String fallback = 'Something went wrong. Please try again.',
  }) {
    if (error is FirebaseAuthException) {
      return switch (error.code) {
        'invalid-credential' || 'wrong-password' || 'user-not-found' =>
          'Email or password is incorrect. Use Forgot password if needed.',
        'too-many-requests' =>
          'Too many attempts. Wait a moment and try again.',
        'network-request-failed' =>
          'Network error. Check your internet connection and try again.',
        'user-disabled' =>
          'This account is disabled. Contact the administrator.',
        'email-already-in-use' =>
          'An account already uses this email. Sign in or reset its password.',
        'operation-not-allowed' =>
          'This sign-in method is disabled. Contact the administrator.',
        'weak-password' || 'too-short-password' =>
          'Choose a stronger password and try again.',
        'invalid-email' => 'Enter a valid email address.',
        'requires-recent-login' =>
          'Verify your current password and try again.',
        'deleted-account-recreation-needs-password' =>
          'This email already has an account. Use its existing password or reset it first.',
        _ => fallback,
      };
    }
    if (error is FirebaseException) {
      return switch (error.code) {
        'permission-denied' =>
          'You do not have permission for this action.',
        'unavailable' || 'deadline-exceeded' =>
          'Service is temporarily unavailable. Check your connection and try again.',
        'not-found' => 'The requested record no longer exists.',
        'unauthenticated' => 'Sign in to continue.',
        _ => fallback,
      };
    }
    if (error is ArgumentError) {
      final msg = error.message;
      if (msg is String && msg.trim().isNotEmpty && msg.length < 160) {
        return msg.trim();
      }
      return fallback;
    }
    if (error is FormatException) {
      return 'The provided data format is invalid.';
    }
    return fallback;
  }
}

class PasswordChecks {
  final bool hasMinLength;
  final bool hasUppercase;
  final bool hasLowercase;
  final bool hasDigit;
  final bool hasSymbol;

  const PasswordChecks({
    required this.hasMinLength,
    required this.hasUppercase,
    required this.hasLowercase,
    required this.hasDigit,
    required this.hasSymbol,
  });

  bool get allPassed =>
      hasMinLength &&
      hasUppercase &&
      hasLowercase &&
      hasDigit &&
      hasSymbol;
}

/// Tracks consecutive failed sign-in attempts and enforces a temporary cooldown.
class LoginRateLimiter {
  int _failedAttempts = 0;
  DateTime? _lockedUntil;

  int get failedAttempts => _failedAttempts;

  bool get isLocked {
    final until = _lockedUntil;
    if (until == null) return false;
    if (DateTime.now().isAfter(until)) {
      _lockedUntil = null;
      _failedAttempts = 0;
      return false;
    }
    return true;
  }

  int get remainingSeconds {
    final until = _lockedUntil;
    if (until == null) return 0;
    final diff = until.difference(DateTime.now()).inSeconds;
    return diff > 0 ? diff : 0;
  }

  /// Records a failed attempt and returns true when lockout starts.
  bool recordFailure() {
    if (isLocked) return true;
    _failedAttempts++;
    if (_failedAttempts >= SecurityUtils.maxFailedAttempts) {
      _lockedUntil = DateTime.now().add(SecurityUtils.lockoutDuration);
      return true;
    }
    return false;
  }

  void reset() {
    _failedAttempts = 0;
    _lockedUntil = null;
  }
}
