String normalizeJordanPhoneNumber(String phoneNumber) {
  final digits = phoneNumber.replaceAll(RegExp(r'\D'), '');
  if (digits.isEmpty) return '';

  final trimmed = phoneNumber.trim();
  if (trimmed.startsWith('+')) {
    return '+$digits';
  }
  if (digits.startsWith('00')) {
    return '+${digits.substring(2)}';
  }
  if (digits.startsWith('962')) {
    return '+$digits';
  }
  if (digits.startsWith('0')) {
    return '+962${digits.substring(1)}';
  }
  return '+962$digits';
}

String jordanPhoneKey(String phoneNumber) =>
    normalizeJordanPhoneNumber(phoneNumber).replaceAll(RegExp(r'\D'), '');

String jordanPhoneAuthEmail(String phoneNumber) =>
    'phone_${jordanPhoneKey(phoneNumber)}@terralogic.app';

String? jordanPhoneFromAuthEmail(String email) {
  final normalizedEmail = email.trim().toLowerCase();
  const prefix = 'phone_';
  const suffix = '@terralogic.app';
  if (!normalizedEmail.startsWith(prefix) ||
      !normalizedEmail.endsWith(suffix)) {
    return null;
  }

  final digits = normalizedEmail.substring(
    prefix.length,
    normalizedEmail.length - suffix.length,
  );
  if (digits.isEmpty || !RegExp(r'^\d+$').hasMatch(digits)) return null;
  return normalizeJordanPhoneNumber(digits);
}

bool matchesJordanPhoneAccount({
  required String phoneNumber,
  String? profilePhone,
  String? authPhone,
  String? authEmail,
}) {
  final phoneKey = jordanPhoneKey(phoneNumber);
  if (phoneKey.isEmpty) return false;

  final authEmailPhone = jordanPhoneFromAuthEmail(authEmail ?? '');
  return [profilePhone, authPhone, authEmailPhone].whereType<String>().any((
    candidate,
  ) {
    return jordanPhoneKey(candidate) == phoneKey;
  });
}

List<String> jordanPhoneLookupVariants(String phoneNumber) {
  final normalized = normalizeJordanPhoneNumber(phoneNumber);
  if (normalized.isEmpty) return [phoneNumber.trim()];

  final digits = normalized.substring(1);
  final variants = <String>{normalized, digits};
  if (digits.startsWith('962')) {
    final nationalDigits = digits.substring(3);
    variants
      ..add(nationalDigits)
      ..add('0$nationalDigits');
  }
  variants.add(phoneNumber.trim());
  return variants.toList();
}
