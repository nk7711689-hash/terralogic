import 'package:firebase_auth/firebase_auth.dart';

class PhoneAuthService {
  const PhoneAuthService._();

  static const defaultCountryCode = '+962';
  static final _e164Pattern = RegExp(r'^\+[1-9]\d{7,14}$');

  static String normalizePhoneNumber(String input) {
    final compact = input.trim().replaceAll(RegExp(r'[\s()-]'), '');
    if (compact.startsWith('+')) return compact;
    if (compact.startsWith('00')) return '+${compact.substring(2)}';

    final digits = compact.replaceAll(RegExp(r'\D'), '');
    if (digits.startsWith('962')) return '+$digits';
    return '$defaultCountryCode${digits.startsWith('0') ? digits.substring(1) : digits}';
  }

  static bool isValidPhoneNumber(String input) =>
      _e164Pattern.hasMatch(normalizePhoneNumber(input));

  static List<String> legacyEmailCandidatesForPhone(String input) {
    final digits = normalizePhoneNumber(input).replaceAll(RegExp(r'\D'), '');
    final candidates = <String>{'phone_$digits@terralogic.app'};
    if (digits.startsWith('962')) {
      final nationalDigits = digits.substring(3);
      candidates
        ..add('phone_$nationalDigits@terralogic.app')
        ..add('phone_0$nationalDigits@terralogic.app');
    }
    return candidates.toList();
  }

  static Future<void> verifyPhoneNumber({
    required String phoneNumber,
    required void Function(PhoneAuthCredential credential)
    onVerificationCompleted,
    required void Function(FirebaseAuthException error) onVerificationFailed,
    required void Function(String verificationId, int? resendToken) onCodeSent,
    required void Function(String verificationId) onCodeAutoRetrievalTimeout,
    int? forceResendingToken,
  }) {
    return FirebaseAuth.instance.verifyPhoneNumber(
      phoneNumber: normalizePhoneNumber(phoneNumber),
      timeout: const Duration(seconds: 60),
      forceResendingToken: forceResendingToken,
      verificationCompleted: onVerificationCompleted,
      verificationFailed: onVerificationFailed,
      codeSent: onCodeSent,
      codeAutoRetrievalTimeout: onCodeAutoRetrievalTimeout,
    );
  }

  static PhoneAuthCredential credentialFromCode({
    required String verificationId,
    required String smsCode,
  }) {
    return PhoneAuthProvider.credential(
      verificationId: verificationId,
      smsCode: smsCode.trim(),
    );
  }
}
