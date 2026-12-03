class DialCode {
  const DialCode(
    this.countryCode,
    this.code,
    this.label, {
    required this.nationalLength,
  });

  final String countryCode;
  final String code;
  final String label;

  /// Expected national digit count after stripping a leading trunk `0`.
  final int nationalLength;
}

abstract final class PhoneNumberRules {
  static final _e164 = RegExp(r'^\+[1-9]\d{7,14}$');
  static final _indiaMobile = RegExp(r'^[6-9]\d{9}$');

  static const dialCodes = [
    DialCode('IN', '+91', 'India', nationalLength: 10),
    DialCode('US', '+1', 'United States', nationalLength: 10),
    DialCode('CA', '+1', 'Canada', nationalLength: 10),
    DialCode('GB', '+44', 'United Kingdom', nationalLength: 10),
    DialCode('AE', '+971', 'United Arab Emirates', nationalLength: 9),
    DialCode('SA', '+966', 'Saudi Arabia', nationalLength: 9),
    DialCode('AU', '+61', 'Australia', nationalLength: 9),
    DialCode('SG', '+65', 'Singapore', nationalLength: 8),
    DialCode('PK', '+92', 'Pakistan', nationalLength: 10),
    DialCode('BD', '+880', 'Bangladesh', nationalLength: 10),
    DialCode('NP', '+977', 'Nepal', nationalLength: 10),
  ];

  static DialCode? findDialCode(String dialCode) {
    for (final item in dialCodes) {
      if (item.code == dialCode) return item;
    }
    return null;
  }

  static String normalize(String raw) =>
      raw.replaceAll(RegExp(r'[\s\-()]'), '');

  /// Joins a dial code and a national number, dropping a leading trunk `0`.
  static String combine(String dialCode, String nationalNumber) {
    final digits = normalize(nationalNumber).replaceFirst(RegExp(r'^0+'), '');
    return '$dialCode$digits';
  }

  static bool isValid(String raw) => _e164.hasMatch(normalize(raw));

  /// Validates national digits for the selected country, then E.164.
  static bool isValidNational({
    required String dialCode,
    required String nationalNumber,
  }) {
    final rule = findDialCode(dialCode);
    final digits = normalize(nationalNumber).replaceFirst(RegExp(r'^0+'), '');
    if (rule != null) {
      if (digits.length != rule.nationalLength) return false;
      if (rule.countryCode == 'IN' && !_indiaMobile.hasMatch(digits)) {
        return false;
      }
    } else if (digits.length < 7 || digits.length > 14) {
      return false;
    }
    return isValid(combine(dialCode, digits));
  }

  static String? validationMessage({
    required String dialCode,
    required String nationalNumber,
  }) {
    if (isValidNational(dialCode: dialCode, nationalNumber: nationalNumber)) {
      return null;
    }
    final rule = findDialCode(dialCode);
    if (rule?.countryCode == 'IN') {
      return 'Enter a valid 10-digit Indian mobile number.';
    }
    if (rule != null) {
      return 'Enter a valid ${rule.nationalLength}-digit number for ${rule.label}.';
    }
    return 'Enter a valid mobile number.';
  }
}
