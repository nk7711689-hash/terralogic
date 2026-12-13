import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:terralogic/auth_screens.dart';
import 'package:terralogic/core/phone_number.dart';
import 'package:terralogic/core/language_controller.dart';
import 'package:terralogic/shared/widgets/terra_auth_visuals.dart';
import 'package:terralogic/signup_screen.dart';

void main() {
  setUp(() => AppLanguage.setLanguage(true));

  test(
    'normalizes Jordanian phone numbers and keeps legacy lookup formats',
    () {
      expect(normalizeJordanPhoneNumber('079 123 4567'), '+962791234567');
      expect(normalizeJordanPhoneNumber('+962 79 123 4567'), '+962791234567');
      expect(jordanPhoneLookupVariants('079 123 4567'), [
        '079 123 4567',
        '+962791234567',
        '0791234567',
      ]);
    },
  );

  testWidgets('welcome screen presents the brand without a call to action', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: WelcomeScreen()));

    expect(find.text('تيرا لوجيك • TerraLogic'), findsOneWidget);
    expect(find.text('مستقبلك الزراعي بين يديك'), findsOneWidget);
    expect(find.text('ابدأ الآن'), findsNothing);
    expect(find.byType(TerraLogoMark), findsOneWidget);
  });

  testWidgets('login screen retains account and farm-code inputs', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: LoginScreen()));

    expect(find.text('تسجيل الدخول'), findsNWidgets(2));
    expect(find.text('رقم الهاتف أو البريد الإلكتروني *'), findsOneWidget);
    expect(find.text('كلمة المرور *'), findsOneWidget);
    expect(find.text('كود المزرعة (اختياري)'), findsOneWidget);
    expect(find.text('هل نسيت كلمة المرور؟'), findsOneWidget);
    expect(find.text('ليس لديك حساب؟ '), findsOneWidget);
  });

  testWidgets('sign-up screen shows required fields and optional email', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: SignUpScreen()));

    expect(find.text('إنشاء حساب جديد'), findsOneWidget);
    expect(find.text('الاسم الكامل *'), findsOneWidget);
    expect(find.text('رقم الهاتف *'), findsOneWidget);
    expect(find.text('البريد الإلكتروني (اختياري)'), findsOneWidget);
    expect(find.text('كلمة المرور *'), findsOneWidget);
    expect(find.text('تأكيد كلمة المرور *'), findsOneWidget);
    expect(find.text('+962'), findsOneWidget);
    expect(find.text('سجل دخولك'), findsOneWidget);
  });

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
