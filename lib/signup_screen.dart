import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:terralogic/core/language_controller.dart';
import 'package:terralogic/core/phone_number.dart';
import 'package:terralogic/core/phone_auth_service.dart';
import 'package:terralogic/core/notification_service.dart';
import 'package:terralogic/core/farm_session_service.dart';
import 'package:terralogic/core/terra_theme.dart';
import 'package:terralogic/shared/widgets/terra_auth_visuals.dart';

String? signUpContactValidationError({
  required String phone,
  required String email,
  required bool isArabic,
}) {
  final hasPhone = phone.trim().isNotEmpty;
  final hasEmail = email.trim().isNotEmpty;

  if (!hasPhone && !hasEmail) {
    return isArabic
        ? 'أدخل البريد الإلكتروني أو رقم الهاتف على الأقل'
        : 'Enter an email address or phone number.';
  }
  if (hasPhone && !PhoneAuthService.isValidPhoneNumber(phone.trim())) {
    return isArabic ? 'أدخل رقم هاتف صحيحاً' : 'Enter a valid phone number.';
  }
  if (hasEmail &&
      !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email.trim())) {
    return isArabic
        ? 'أدخل بريداً إلكترونياً صحيحاً'
        : 'Enter a valid email address.';
  }
  return null;
}

class SignUpScreen extends StatefulWidget {
  const SignUpScreen({super.key});

  @override
  State<SignUpScreen> createState() => _SignUpScreenState();
}

class _SignUpScreenState extends State<SignUpScreen> {
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _loading = false;
  bool _obscure = true;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _email.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  String _authEmail(String phone, String email) {
    if (email.isNotEmpty) return email;
    return jordanPhoneAuthEmail(phone);
  }

  Future<void> _createAccount(bool isAr) async {
    final name = _name.text.trim();
    final phone = normalizeJordanPhoneNumber(_phone.text.trim());
    final emailAddress = _email.text.trim();
    final password = _password.text;
    final confirm = _confirm.text;

    if (name.isEmpty) {
      _message(isAr ? 'أدخل الاسم الكامل' : 'Enter your full name.');
      return;
    }

    final contactError = signUpContactValidationError(
      phone: _phone.text,
      email: emailAddress,
      isArabic: isAr,
    );
    if (contactError != null) {
      _message(contactError);
      return;
    }
    if (password.isEmpty) {
      _message(isAr ? 'أدخل كلمة المرور' : 'Enter a password.');
      return;
    }
    if (confirm.isEmpty) {
      _message(isAr ? 'أكد كلمة المرور' : 'Confirm your password.');
      return;
    }
    if (password != confirm) {
      _message(isAr ? 'كلمتا المرور غير متطابقتين' : 'Passwords do not match');
      return;
    }

    setState(() => _loading = true);
    try {
      final email = _authEmail(phone, emailAddress);
      final credential = await FirebaseAuth.instance
          .createUserWithEmailAndPassword(email: email, password: password);
      final user = credential.user;
      if (user == null) throw StateError('Account creation returned no user.');

      await FirebaseFirestore.instance.collection('users').doc(user.uid).set({
        'uid': user.uid,
        'name': name,
        'phone': phone,
        'email': email,
        'role': 'worker',
        'createdAt': FieldValue.serverTimestamp(),
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isAr ? 'تم إنشاء الحساب بنجاح' : 'Account created successfully',
            ),
          ),
        );
        Navigator.pop(context);
      }
    } on FirebaseAuthException catch (error) {
      _message(
        error.message ??
            (isAr ? 'تعذر إنشاء الحساب' : 'Could not create account'),
      );
    } catch (error) {
      _message(isAr ? 'حدث خطأ: $error' : 'Error: $error');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _message(String text) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
    }
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: AppLanguage.isArabic,
      builder: (context, isArabic, _) {
        return Directionality(
          textDirection: isArabic ? TextDirection.rtl : TextDirection.ltr,
          child: Scaffold(
            backgroundColor: TerraTheme.pageBackground(context),
            body: SafeArea(
              child: Column(
                children: [
                  TerraAuthHeader(
                    title: isArabic
                        ? 'إنشاء حساب جديد'
                        : 'Create a new account',
                    leading: IconButton(
                      icon: const Icon(
                        Icons.arrow_back_rounded,
                        color: Colors.white,
                      ),
                      tooltip: isArabic ? 'رجوع' : 'Back',
                      onPressed: () => Navigator.pop(context),
                    ),
                    trailing: const LanguageToggleButton(color: Colors.white),
                  ),
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _field(
                            _name,
                            isArabic ? 'الاسم الكامل *' : 'Full name *',
                            Icons.person_outline_rounded,
                            keyboardType: TextInputType.name,
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: _phone,
                            keyboardType: TextInputType.phone,
                            textDirection: TextDirection.ltr,
                            textAlign: TextAlign.left,
                            inputFormatters: [
                              FilteringTextInputFormatter.allow(
                                RegExp(r'[0-9+()\-\s]'),
                              ),
                            ],
                            decoration: InputDecoration(
                              labelText: isArabic
                                  ? 'رقم الهاتف (اختياري)'
                                  : 'Phone number (optional)',
                              prefixIcon: SizedBox(
                                width: 92,
                                child: Directionality(
                                  textDirection: TextDirection.ltr,
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      const Text(
                                        '🇯🇴',
                                        style: TextStyle(fontSize: 16),
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        '+962',
                                        style: TextStyle(
                                          color: Theme.of(
                                            context,
                                          ).colorScheme.onSurfaceVariant,
                                          fontWeight: FontWeight.w600,
                                          fontSize: 13,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              prefixIconConstraints: const BoxConstraints(
                                minWidth: 92,
                                minHeight: 48,
                              ),
                              suffixIcon: const Icon(Icons.call_outlined),
                            ),
                          ),
                          const SizedBox(height: 12),
                          _field(
                            _email,
                            isArabic
                                ? 'البريد الإلكتروني (اختياري)'
                                : 'Email address (optional)',
                            Icons.mail_outline_rounded,
                            keyboardType: TextInputType.emailAddress,
                            helperText: isArabic
                                ? 'أدخل البريد الإلكتروني أو رقم الهاتف، أو كليهما'
                                : 'Enter an email address, phone number, or both.',
                          ),
                          const SizedBox(height: 12),
                          _field(
                            _password,
                            isArabic ? 'كلمة المرور *' : 'Password *',
                            Icons.lock_outline_rounded,
                            obscure: _obscure,
                            keyboardType: TextInputType.visiblePassword,
                            suffix: IconButton(
                              icon: Icon(
                                _obscure
                                    ? Icons.visibility_outlined
                                    : Icons.visibility_off_outlined,
                              ),
                              onPressed: () =>
                                  setState(() => _obscure = !_obscure),
                            ),
                          ),
                          const SizedBox(height: 12),
                          _field(
                            _confirm,
                            isArabic
                                ? 'تأكيد كلمة المرور *'
                                : 'Confirm password *',
                            Icons.lock_reset_rounded,
                            obscure: _obscure,
                            keyboardType: TextInputType.visiblePassword,
                            suffix: IconButton(
                              icon: Icon(
                                _obscure
                                    ? Icons.visibility_outlined
                                    : Icons.visibility_off_outlined,
                              ),
                              onPressed: () =>
                                  setState(() => _obscure = !_obscure),
                            ),
                          ),
                          const SizedBox(height: 18),
                          SizedBox(
                            height: 50,
                            child: ElevatedButton(
                              onPressed: _loading
                                  ? null
                                  : () => _createAccount(isArabic),
                              child: _loading
                                  ? const SizedBox(
                                      width: 20,
                                      height: 20,
                                      child: CircularProgressIndicator(
                                        color: Colors.white,
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : Text(
                                      isArabic
                                          ? 'إنشاء حساب'
                                          : 'Create account',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            alignment: WrapAlignment.center,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(
                                isArabic
                                    ? 'إذا لديك حساب بالفعل؟ '
                                    : 'Already have an account? ',
                                style: TextStyle(
                                  color: Theme.of(
                                    context,
                                  ).colorScheme.onSurfaceVariant,
                                  fontSize: 12,
                                ),
                              ),
                              TextButton(
                                onPressed: () => Navigator.pop(context),
                                style: TextButton.styleFrom(
                                  visualDensity: VisualDensity.compact,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 2,
                                  ),
                                ),
                                child: Text(
                                  isArabic ? 'سجل دخولك' : 'Sign in',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _field(
    TextEditingController controller,
    String label,
    IconData icon, {
    bool obscure = false,
    TextInputType keyboardType = TextInputType.text,
    Widget? suffix,
    String? helperText,
  }) {
    return TextField(
      controller: controller,
      obscureText: obscure,
      keyboardType: keyboardType,
      decoration: InputDecoration(
        labelText: label,
        helperText: helperText,
        prefixIcon: Icon(icon),
        suffixIcon: suffix,
      ),
    );
  }
}

class CreateFarmScreen extends StatefulWidget {
  const CreateFarmScreen({super.key});

  @override
  State<CreateFarmScreen> createState() => _CreateFarmScreenState();
}

class _CreateFarmScreenState extends State<CreateFarmScreen> {
  final _farmName = TextEditingController();
  final _contact = TextEditingController();
  final _password = TextEditingController();
  bool _loading = false;

  @override
  void dispose() {
    _farmName.dispose();
    _contact.dispose();
    _password.dispose();
    super.dispose();
  }

  String _code(String prefix) {
    const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final random = Random.secure();
    return '$prefix-${List.generate(4, (_) => chars[random.nextInt(chars.length)]).join()}';
  }

  String _authEmail(String contact) {
    if (contact.contains('@')) return contact.trim().toLowerCase();
    return jordanPhoneAuthEmail(contact);
  }

  Future<List<String>> _authEmailCandidates(String contact) async {
    if (contact.contains('@')) return [_authEmail(contact)];

    final profileEmail = await FarmSessionService.findAuthEmailForPhone(
      contact,
    );
    return {
      if (profileEmail != null) profileEmail,
      ...PhoneAuthService.legacyEmailCandidatesForPhone(contact),
    }.toList();
  }

  String? _contactValidationError(String contact, bool isAr) {
    if (contact.contains('@')) {
      if (RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(contact)) return null;
      return isAr
          ? 'أدخل بريداً إلكترونياً صحيحاً'
          : 'Enter a valid email address.';
    }
    if (PhoneAuthService.isValidPhoneNumber(contact)) return null;
    return isAr ? 'أدخل رقم هاتف صحيحاً' : 'Enter a valid phone number.';
  }

  Future<void> _resetPassword() async {
    final contact = _contact.text.trim();
    final isAr = AppLanguage.isArabic.value;
    if (contact.isEmpty) {
      _show(
        isAr
            ? 'أدخل رقم الهاتف أو البريد الإلكتروني أولاً'
            : 'Enter your phone number or email first.',
      );
      return;
    }
    final validationError = _contactValidationError(contact, isAr);
    if (validationError != null) {
      _show(validationError);
      return;
    }
    try {
      final email = (await _authEmailCandidates(contact)).first;
      if (email.endsWith('@terralogic.app')) {
        _show(
          isAr
              ? 'لا يوجد بريد إلكتروني لاستعادة كلمة المرور لهذا الحساب'
              : 'No recovery email is available for this account.',
        );
        return;
      }
      await FirebaseAuth.instance.sendPasswordResetEmail(email: email);
      _show(
        isAr
            ? 'تم إرسال رابط إعادة تعيين كلمة المرور'
            : 'Password reset link sent.',
      );
    } on FirebaseAuthException catch (error) {
      _show(
        isAr
            ? error.message ?? 'تعذر إرسال رابط إعادة التعيين'
            : error.message ?? 'Could not send the password reset link.',
      );
    } catch (_) {
      _show(
        isAr
            ? 'تعذر إرسال رابط إعادة التعيين'
            : 'Could not send the password reset link.',
      );
    }
  }

  Future<void> _createFarm() async {
    final farmName = _farmName.text.trim();
    final contact = _contact.text.trim();
    final password = _password.text;
    final isAr = AppLanguage.isArabic.value;
    if (farmName.isEmpty || contact.isEmpty || password.isEmpty) {
      _show(
        isAr ? 'أكمل جميع الحقول المطلوبة' : 'Complete all required fields.',
      );
      return;
    }
    final validationError = _contactValidationError(contact, isAr);
    if (validationError != null) {
      _show(validationError);
      return;
    }

    setState(() => _loading = true);
    try {
      var user = FirebaseAuth.instance.currentUser;
      final emailCandidates = user == null
          ? await _authEmailCandidates(contact)
          : [
              _authEmail(contact),
              if (!contact.contains('@'))
                ...PhoneAuthService.legacyEmailCandidatesForPhone(contact),
            ];
      final accountEmail = emailCandidates.first;
      if (user == null) {
        FirebaseAuthException? accountNotFound;
        for (final email in emailCandidates) {
          try {
            final credential = await FirebaseAuth.instance
                .signInWithEmailAndPassword(email: email, password: password);
            user = credential.user;
            break;
          } on FirebaseAuthException catch (error) {
            if (error.code != 'user-not-found') rethrow;
            accountNotFound = error;
          }
        }
        if (user == null && accountNotFound != null) {
          throw accountNotFound;
        }
      } else {
        final profileSnapshot = await FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .get();
        final profile = profileSnapshot.data() ?? <String, dynamic>{};
        final matchesCurrentAccount = contact.contains('@')
            ? user.email?.trim().toLowerCase() == contact.toLowerCase()
            : FarmSessionService.currentUserMatchesPhone(contact) ||
                  matchesJordanPhoneAccount(
                    phoneNumber: contact,
                    profilePhone: profile['phone']?.toString(),
                    authPhone: user.phoneNumber,
                    authEmail: user.email,
                  );
        if (!matchesCurrentAccount) {
          _show(
            isAr
                ? 'رقم الهاتف أو البريد لا يطابق الحساب الحالي'
                : 'The phone number or email does not match the current account.',
          );
          return;
        }
        await user.reauthenticateWithCredential(
          EmailAuthProvider.credential(
            email: user.email ?? accountEmail,
            password: password,
          ),
        );
      }
      if (user == null) {
        throw StateError(
          isAr
              ? 'تعذر تحديد حساب المالك'
              : 'Could not identify the owner account.',
        );
      }

      final profile = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .get();
      final profileData = profile.data() ?? <String, dynamic>{};
      final ownerName =
          profileData['name']?.toString() ??
          (isAr ? 'مالك المزرعة' : 'Farm owner');
      final storedPhone = normalizeJordanPhoneNumber(
        contact.contains('@')
            ? profileData['phone']?.toString() ?? ''
            : contact,
      );
      final farmCode = _code('FARM');
      final adminCode = _code('ADM');
      final firestore = FirebaseFirestore.instance;
      final batch = firestore.batch();
      batch.set(firestore.collection('farms').doc(farmCode), {
        'farm_code': farmCode,
        'farm_name': farmName,
        'admin_key': adminCode,
        'manager_code': adminCode,
        'worker_code': farmCode,
        'owner_uid': user.uid,
        'owner_name': ownerName,
        'allow_worker_diagnosis': true,
        'allow_worker_crop_edit': true,
        'createdAt': FieldValue.serverTimestamp(),
      });
      batch.set(firestore.collection('farm_code_registry').doc(farmCode), {
        'farm_code': farmCode,
        'code_types': ['worker', 'farm_id'],
        'createdAt': FieldValue.serverTimestamp(),
      });
      batch.set(firestore.collection('farm_code_registry').doc(adminCode), {
        'farm_code': farmCode,
        'code_types': ['manager'],
        'createdAt': FieldValue.serverTimestamp(),
      });
      batch.set(firestore.collection('users').doc(user.uid), {
        'farm_code': farmCode,
        'farm_name': farmName,
        'role': 'owner',
        'phone': storedPhone,
      }, SetOptions(merge: true));
      batch.set(
        firestore.collection('farm_members').doc('${farmCode}_${user.uid}'),
        {
          'farm_code': farmCode,
          'user_uid': user.uid,
          'role': 'owner',
          'createdAt': FieldValue.serverTimestamp(),
        },
      );
      batch
          .set(firestore.collection('workers').doc('${farmCode}_${user.uid}'), {
            'uid': user.uid,
            'name': ownerName,
            'phone': storedPhone,
            'role': 'owner',
            'salary': 0,
            'farm_code': farmCode,
            'createdAt': FieldValue.serverTimestamp(),
          });
      await batch.commit();
      await FarmNotificationService.sendNotification(
        farmCode: farmCode,
        titleAr: 'تم إنشاء المزرعة',
        titleEn: 'Farm created',
        bodyAr: 'تم إنشاء مزرعة $farmName',
        bodyEn: 'Farm $farmName was created',
        type: NotificationType.generalAlert,
      );
      if (mounted) _showCodes(farmCode, adminCode, isAr);
    } on FirebaseAuthException catch (error) {
      _show(
        isAr
            ? error.message ?? 'تعذر إنشاء المزرعة'
            : error.message ?? 'Could not create the farm.',
      );
    } catch (_) {
      _show(isAr ? 'تعذر إنشاء المزرعة' : 'Could not create the farm.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _show(String text) {
    if (mounted)
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  void _showCodes(String farmCode, String adminCode, bool isAr) {
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: Text(isAr ? 'تم إنشاء المزرعة' : 'Farm created'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _codeRow(
              isAr ? 'كود المزرعة / العمال' : 'Farm / worker code',
              farmCode,
              isAr,
            ),
            const SizedBox(height: 10),
            _codeRow(isAr ? 'كود المدراء' : 'Manager code', adminCode, isAr),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              Navigator.pop(context);
            },
            child: Text(isAr ? 'تم' : 'Done'),
          ),
        ],
      ),
    );
  }

  Widget _codeRow(String label, String code, bool isAr) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: const TextStyle(fontWeight: FontWeight.bold)),
              Text(code, style: const TextStyle(letterSpacing: 1.2)),
            ],
          ),
        ),
        IconButton(
          tooltip: isAr ? 'نسخ' : 'Copy',
          icon: const Icon(Icons.copy),
          onPressed: () async {
            await Clipboard.setData(ClipboardData(text: code));
            _show(isAr ? 'تم النسخ' : 'Copied');
          },
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: AppLanguage.isArabic,
      builder: (context, isAr, _) => Directionality(
        textDirection: isAr ? TextDirection.rtl : TextDirection.ltr,
        child: Scaffold(
          appBar: AppBar(
            title: Text(isAr ? 'إنشاء مزرعة' : 'Create a farm'),
            actions: const [LanguageToggleButton()],
          ),
          body: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              TextField(
                controller: _farmName,
                decoration: InputDecoration(
                  labelText: isAr ? 'اسم المزرعة *' : 'Farm name *',
                  prefixIcon: const Icon(Icons.agriculture),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _contact,
                keyboardType: TextInputType.emailAddress,
                textDirection: TextDirection.ltr,
                decoration: InputDecoration(
                  labelText: isAr
                      ? 'رقم الهاتف أو البريد الإلكتروني *'
                      : 'Phone number or email *',
                  prefixIcon: const Icon(Icons.contact_phone),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _password,
                obscureText: true,
                decoration: InputDecoration(
                  labelText: isAr ? 'كلمة المرور *' : 'Password *',
                  prefixIcon: const Icon(Icons.lock_outline),
                ),
              ),
              const SizedBox(height: 20),
              SizedBox(
                height: 50,
                child: ElevatedButton(
                  onPressed: _loading ? null : _createFarm,
                  child: _loading
                      ? const CircularProgressIndicator(color: Colors.white)
                      : Text(isAr ? 'إنشاء مزرعة' : 'Create farm'),
                ),
              ),
              TextButton(
                onPressed: _loading ? null : _resetPassword,
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  foregroundColor: Theme.of(
                    context,
                  ).colorScheme.onSurfaceVariant,
                  textStyle: const TextStyle(fontSize: 12),
                ),
                child: Text(isAr ? 'نسيت كلمة المرور؟' : 'Forgot password?'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
