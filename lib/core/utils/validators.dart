class Validators {
  Validators._();

  static String? email(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Email is required';
    }
    final emailRegex = RegExp(r'^[\w.+-]+@[\w-]+\.[a-zA-Z]{2,}$');
    if (!emailRegex.hasMatch(value.trim())) {
      return 'Enter a valid email address';
    }
    return null;
  }

  /// For the log-in boxes: only that something was typed. Firebase checks
  /// the password. A strict rule here would stop a person with an older,
  /// shorter password from even trying.
  static String? password(String? value) {
    if (value == null || value.isEmpty) {
      return 'Password is required';
    }
    return null;
  }

  /// For a new donor password: 8 or more, with a letter and a number.
  static String? newPassword(String? value) {
    if (value == null || value.isEmpty) {
      return 'Password is required';
    }
    if (value.length < 8) {
      return 'Password must be at least 8 characters';
    }
    if (!RegExp(r'[A-Za-z]').hasMatch(value) ||
        !RegExp(r'\d').hasMatch(value)) {
      return 'Use at least one letter and one number';
    }
    return null;
  }

  /// For staff and admin passwords: 10 or more, with a small letter, a
  /// capital, a number and a symbol. These accounts can see and change more.
  static String? staffPassword(String? value) {
    if (value == null || value.isEmpty) {
      return 'Password is required';
    }
    if (value.length < 10) {
      return 'Password must be at least 10 characters';
    }
    if (!RegExp(r'[a-z]').hasMatch(value) ||
        !RegExp(r'[A-Z]').hasMatch(value) ||
        !RegExp(r'\d').hasMatch(value) ||
        !RegExp(r'[^A-Za-z0-9]').hasMatch(value)) {
      return 'Use a small letter, a capital, a number and a symbol';
    }
    return null;
  }

  static String? confirmPassword(String? value, String original) {
    if (value == null || value.isEmpty) {
      return 'Please confirm your password';
    }
    if (value != original) {
      return 'Passwords do not match';
    }
    return null;
  }

  static String? required(String? value, {String fieldName = 'This field'}) {
    if (value == null || value.trim().isEmpty) {
      return '$fieldName is required';
    }
    return null;
  }

  static String? name(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Name is required';
    }
    if (value.trim().length < 2) {
      return 'Name must be at least 2 characters';
    }
    return null;
  }

  static String? phone(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Phone number is required';
    }
    // Malaysian number: 0 or +60 first, then 8 to 10 digits (e.g. 011-12345678).
    final phoneRegex = RegExp(r'^(?:\+?60|0)[0-9]{8,10}$');
    if (!phoneRegex.hasMatch(value.trim().replaceAll(RegExp(r'[\s-]'), ''))) {
      return 'Enter a Malaysian number, like 011-12345678';
    }
    return null;
  }

  /// Keys allowed while typing a phone number, and the longest it can be.
  static final phoneAllowed = RegExp(r'[0-9+\- ]');
  static const phoneMaxLength = 15;

  /// An IC number is exactly 12 digits, so nothing else can be typed.
  static final icAllowed = RegExp(r'[0-9]');
  static const icMaxLength = 12;

  /// The first 6 digits of an IC are the birth date (YYMMDD). Returns an error
  /// when they differ from the date the donor picked, or null when they match.
  static String? icMatchesBirthDate(String? ic, DateTime? dob) {
    if (dob == null || ic == null) return null;
    final digits = ic.replaceAll('-', '').trim();
    if (digits.length < 6) return null;
    String two(int n) => n.toString().padLeft(2, '0');
    final expected = '${two(dob.year % 100)}${two(dob.month)}${two(dob.day)}';
    if (digits.substring(0, 6) != expected) {
      return 'IC does not match your date of birth';
    }
    return null;
  }

  static String? bloodGroup(String? value) {
    if (value == null || value.isEmpty) {
      return 'Please select your blood group';
    }
    return null;
  }

  static String? icNumber(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'IC number is required';
    }
    // Malaysian IC: 12 digits (YYMMDD-PB-XXXX)
    final icRegex = RegExp(r'^\d{12}$');
    final cleaned = value.trim().replaceAll('-', '');
    if (!icRegex.hasMatch(cleaned)) {
      return 'Enter a valid 12-digit IC number';
    }
    return null;
  }
}
