import 'package:flutter_test/flutter_test.dart';
import 'package:terralogic/core/phone_auth_service.dart';

void main() {
  test('normalizes Jordanian local numbers using the default country code', () {
    expect(
      PhoneAuthService.normalizePhoneNumber('079 123 4567'),
      '+962791234567',
    );
    expect(
      PhoneAuthService.normalizePhoneNumber('7-9123-4567'),
      '+962791234567',
    );
    expect(
      PhoneAuthService.normalizePhoneNumber('962791234567'),
      '+962791234567',
    );
    expect(
      PhoneAuthService.normalizePhoneNumber('+962 7 9123 4567'),
      '+962791234567',
    );
  });

  test(
    'preserves international country codes and converts international dial prefixes',
    () {
      expect(
        PhoneAuthService.normalizePhoneNumber('+1 (415) 555-2671'),
        '+14155552671',
      );
      expect(
        PhoneAuthService.normalizePhoneNumber('00442079460000'),
        '+442079460000',
      );
    },
  );

  test('validates normalized phone numbers in E.164 format', () {
    for (final phone in [
      '07 9123 4567',
      '7-9123-4567',
      '962 7 9123 4567',
      '+962 7 9123 4567',
    ]) {
      expect(PhoneAuthService.isValidPhoneNumber(phone), isTrue);
    }
    expect(PhoneAuthService.isValidPhoneNumber('+14155552671'), isTrue);
    expect(PhoneAuthService.isValidPhoneNumber('123'), isFalse);
  });

  test('provides legacy email aliases for old phone/password accounts', () {
    expect(PhoneAuthService.legacyEmailCandidatesForPhone('+962791234567'), [
      'phone_962791234567@terralogic.app',
      'phone_791234567@terralogic.app',
      'phone_0791234567@terralogic.app',
    ]);
    expect(PhoneAuthService.legacyEmailCandidatesForPhone('7-9123-4567'), [
      'phone_962791234567@terralogic.app',
      'phone_791234567@terralogic.app',
      'phone_0791234567@terralogic.app',
    ]);
  });
}
