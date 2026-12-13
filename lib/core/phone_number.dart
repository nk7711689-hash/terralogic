String normalizeJordanPhoneNumber(String phoneNumber) {
  final digits = phoneNumber.replaceAll(RegExp(r'\D'), '');
  if (digits.isEmpty) return '';

  if (digits.startsWith('00962')) {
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

List<String> jordanPhoneLookupVariants(String phoneNumber) {
  final normalized = normalizeJordanPhoneNumber(phoneNumber);
  final variants = <String>[phoneNumber.trim()];
  if (normalized.isEmpty) return variants;

  variants.add(normalized);
  final digits = normalized.substring(1);
  if (digits.startsWith('962')) {
    variants.add('0${digits.substring(3)}');
  }
  return variants.toSet().toList();
}
