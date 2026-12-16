import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:terralogic/auth_screens.dart';
import 'package:terralogic/core/phone_number.dart';
import 'package:terralogic/core/language_controller.dart';
import 'package:terralogic/shared/widgets/terra_splash_screen.dart';
import 'package:terralogic/signup_screen.dart';

void main() {
  setUp(() => AppLanguage.setLanguage(true));

  test('normalizes common Jordanian phone formats to one canonical number', () {
    expect(normalizeJordanPhoneNumber('079 123 4567'), '+962791234567');
    expect(normalizeJordanPhoneNumber('+962 79 123 4567'), '+962791234567');
    expect(normalizeJordanPhoneNumber('7-9123-4567'), '+962791234567');
    expect(normalizeJordanPhoneNumber('962 7 9123 4567'), '+962791234567');
    expect(jordanPhoneLookupVariants('079 123 4567'), [
      '+962791234567',
      '962791234567',
      '791234567',
      '0791234567',
      '079 123 4567',
    ]);
    expect(jordanPhoneKey('7-9123-4567'), '962791234567');
  });

  test('matches phone numbers against profile and legacy auth identifiers', () {
    expect(
      matchesJordanPhoneAccount(
        phoneNumber: '7 9123 4567',
        profilePhone: '079-123-4567',
      ),
      isTrue,
    );
    expect(
      matchesJordanPhoneAccount(
        phoneNumber: '+962791234567',
        authEmail: 'phone_0791234567@terralogic.app',
      ),
      isTrue,
    );
    expect(
      jordanPhoneAuthEmail('07 9123-4567'),
      'phone_962791234567@terralogic.app',
    );
  });

  test('accepts email, phone, or both as sign-up contact methods', () {
    expect(
      signUpContactValidationError(
        phone: '',
        email: 'farmer@example.com',
        isArabic: false,
      ),
      isNull,
    );
    expect(
      signUpContactValidationError(
        phone: '0791234567',
        email: '',
        isArabic: false,
      ),
      isNull,
    );
    expect(
      signUpContactValidationError(
        phone: '0791234567',
        email: 'farmer@example.com',
        isArabic: false,
      ),
      isNull,
    );
  });

  test('validates each provided sign-up contact in the selected language', () {
    expect(
      signUpContactValidationError(phone: '', email: '', isArabic: true),
      'أدخل البريد الإلكتروني أو رقم الهاتف على الأقل',
    );
    expect(
      signUpContactValidationError(
        phone: 'invalid',
        email: '',
        isArabic: false,
      ),
      'Enter a valid phone number.',
    );
    expect(
      signUpContactValidationError(
        phone: '',
        email: 'not-an-email',
        isArabic: false,
      ),
      'Enter a valid email address.',
    );
    expect(
      signUpContactValidationError(
        phone: '0791234567',
        email: 'not-an-email',
        isArabic: false,
      ),
      'Enter a valid email address.',
    );
  });

  testWidgets('splash screen uses the full-screen artwork asset', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: TerraSplashScreen()));

    final splashImage = tester.widget<Image>(find.byType(Image));
    expect(
      splashImage.image,
      isA<AssetImage>().having(
        (image) => image.assetName,
        'assetName',
        'assets/images/splash_screen.png',
      ),
    );
    expect(splashImage.fit, BoxFit.cover);
  });

  testWidgets('login screen retains account and farm-code inputs', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: LoginScreen()));

    expect(find.text('تسجيل الدخول'), findsNWidgets(2));
    expect(find.text('البريد الإلكتروني أو رقم الهاتف *'), findsOneWidget);
    expect(find.text('كلمة المرور *'), findsOneWidget);
    expect(find.text('كود المزرعة (اختياري)'), findsOneWidget);
    expect(find.text('هل نسيت كلمة المرور؟'), findsOneWidget);
    expect(find.text('ليس لديك حساب؟ '), findsOneWidget);
  });

  testWidgets(
    'sign-up screen marks contact fields optional with clear guidance',
    (tester) async {
      await tester.pumpWidget(const MaterialApp(home: SignUpScreen()));

      expect(find.text('إنشاء حساب جديد'), findsOneWidget);
      expect(find.text('الاسم الكامل *'), findsOneWidget);
      expect(find.text('رقم الهاتف (اختياري)'), findsOneWidget);
      expect(find.text('البريد الإلكتروني (اختياري)'), findsOneWidget);
      expect(
        find.text('أدخل البريد الإلكتروني أو رقم الهاتف، أو كليهما'),
        findsOneWidget,
      );
      expect(find.text('كلمة المرور *'), findsOneWidget);
      expect(find.text('تأكيد كلمة المرور *'), findsOneWidget);
      expect(find.text('+962'), findsOneWidget);
      expect(find.text('سجل دخولك'), findsOneWidget);
    },
  );

  testWidgets('OTP panel submits all six digits through its callback', (
    tester,
  ) async {
    String? submittedCode;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: OtpVerificationPanel(
            onVerify: (code) => submittedCode = code,
            onResend: () {},
          ),
        ),
      ),
    );

    for (var index = 0; index < 6; index++) {
      await tester.enterText(
        find.byKey(ValueKey('otp-digit-$index')),
        '${index + 1}',
      );
    }

    await tester.tap(find.text('تأكيد والتحقق'));
    expect(submittedCode, '123456');
    expect(find.text('إعادة الإرسال خلال 24 ثانية'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
  });
}
