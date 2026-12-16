/// Input validation helpers for user forms.
class AppValidators {
  AppValidators._();

  /// Validates the user's full name.
  static String? validateName(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) {
      return 'Please enter a name';
    }
    if (trimmed.length < 2) {
      return 'Name must be at least 2 characters';
    }
    return null;
  }

  /// Normalizes a phone number string by stripping whitespace, hyphens, and parentheses.
  static String normalizePhone(String phone) {
    return phone.replaceAll(RegExp(r'[\s\-\(\)]'), '').trim();
  }

  /// Validates a phone number (10 to 15 digits, optional leading '+').
  static String? validatePhoneNumber(String? value) {
    final raw = value?.trim() ?? '';
    if (raw.isEmpty) {
      return 'Please enter a phone number';
    }
    final normalized = normalizePhone(raw);
    final phoneRegex = RegExp(r'^\+?[0-9]{10,15}$');
    if (!phoneRegex.hasMatch(normalized)) {
      return 'Enter a valid phone number (10-15 digits)';
    }
    return null;
  }

  /// Validates date of birth text/date selection.
  static String? validateDateOfBirth(DateTime? dob) {
    if (dob == null) {
      return 'Please select date of birth';
    }
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final selected = DateTime(dob.year, dob.month, dob.day);
    if (selected.isAfter(today)) {
      return 'Date of birth cannot be in the future';
    }
    if (dob.year < 1900) {
      return 'Please enter a valid birth year';
    }
    return null;
  }
}

