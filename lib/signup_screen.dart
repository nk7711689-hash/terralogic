import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:terralogic/core/farm_session_service.dart';
import 'package:terralogic/core/notification_service.dart';
import 'package:terralogic/core/phone_auth_service.dart';
import 'package:terralogic/main.dart';

class SignUpScreen extends StatefulWidget {
  const SignUpScreen({super.key});

  @override
  State<SignUpScreen> createState() => _SignUpScreenState();
}

class _SignUpScreenState extends State<SignUpScreen> {
  final _name = TextEditingController();
  final _phone = TextEditingController(
    text: PhoneAuthService.defaultCountryCode,
  );
  final _email = TextEditingController();
  final _otp = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _loading = false;
  bool _obscure = true;
  bool _codeSent = false;
  bool _authCompletionStarted = false;
  String? _verificationId;
  int? _resendToken;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _email.dispose();
    _otp.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _createAccount() async {
    final name = _name.text.trim();
    final phone = PhoneAuthService.normalizePhoneNumber(_phone.text);
    final email = _email.text.trim();
    final password = _password.text;
    final confirm = _confirm.text;

    if (name.isEmpty || !PhoneAuthService.isValidPhoneNumber(phone)) {
      _message('أدخل الاسم ورقم هاتف صحيحاً مع مفتاح الدولة، مثل +962.');
      return;
    }
    if (email.isNotEmpty &&
        !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
      _message('أدخل بريداً إلكترونياً صحيحاً أو اترك الحقل فارغاً.');
      return;
    }
    if (password.isNotEmpty && email.isEmpty) {
      _message('أدخل البريد الإلكتروني لاستخدام كلمة المرور لتسجيل الدخول.');
      return;
    }
    if (password.isNotEmpty && password != confirm) {
      _message('كلمتا المرور غير متطابقتين.');
      return;
    }
    if (password.isNotEmpty && password.length < 6) {
      _message('يجب ألا تقل كلمة المرور عن 6 أحرف.');
      return;
    }

    await _sendVerificationCode(phone);
  }

  Future<void> _sendVerificationCode(String phone) async {
    setState(() {
      _loading = true;
      _authCompletionStarted = false;
    });
    try {
      await PhoneAuthService.verifyPhoneNumber(
        phoneNumber: phone,
        forceResendingToken: _resendToken,
        onVerificationCompleted: _completeAccount,
        onVerificationFailed: (error) {
          _authCompletionStarted = false;
          if (mounted) setState(() => _loading = false);
          _message(error.message ?? 'تعذر التحقق من رقم الهاتف.');
        },
        onCodeSent: (verificationId, resendToken) {
          if (!mounted || _authCompletionStarted) return;
          setState(() {
            _verificationId = verificationId;
            _resendToken = resendToken;
            _codeSent = true;
            _loading = false;
          });
          _message('أُرسل رمز التحقق إلى هاتفك.');
        },
        onCodeAutoRetrievalTimeout: (verificationId) {
          _verificationId = verificationId;
        },
      );
    } on FirebaseAuthException catch (error) {
      if (mounted) setState(() => _loading = false);
      _message(error.message ?? 'تعذر إرسال رمز التحقق.');
    } catch (error) {
      if (mounted) setState(() => _loading = false);
      _message('تعذر إرسال رمز التحقق: $error');
    }
  }

  Future<void> _verifyCode() async {
    final verificationId = _verificationId;
    final smsCode = _otp.text.trim();
    if (verificationId == null || smsCode.isEmpty) {
      _message('أدخل رمز التحقق المرسل إلى هاتفك.');
      return;
    }
    await _completeAccount(
      PhoneAuthService.credentialFromCode(
        verificationId: verificationId,
        smsCode: smsCode,
      ),
    );
  }

  Future<void> _completeAccount(PhoneAuthCredential credential) async {
    if (_authCompletionStarted) return;
    _authCompletionStarted = true;
    if (mounted) setState(() => _loading = true);

    try {
      UserCredential userCredential;
      var emailLinked = false;
      final email = _email.text.trim();
      final password = _password.text;
      if (email.isNotEmpty && password.isNotEmpty) {
        try {
          userCredential = await FirebaseAuth.instance
              .signInWithEmailAndPassword(email: email, password: password);
          final emailUser = userCredential.user;
          if (emailUser == null) {
            throw StateError('Email sign-in returned no user.');
          }
          final linkedPhone = emailUser.phoneNumber;
          if (linkedPhone == null) {
            userCredential = await emailUser.linkWithCredential(credential);
          } else if (PhoneAuthService.normalizePhoneNumber(linkedPhone) !=
              PhoneAuthService.normalizePhoneNumber(_phone.text)) {
            throw FirebaseAuthException(
              code: 'account-mismatch',
              message: 'رقم الهاتف الموثّق لا يطابق الحساب.',
            );
          }
          emailLinked = true;
        } on FirebaseAuthException catch (error) {
          if (error.code != 'user-not-found') rethrow;
          userCredential = await FirebaseAuth.instance.signInWithCredential(
            credential,
          );
        }
      } else {
        userCredential = await FirebaseAuth.instance.signInWithCredential(
          credential,
        );
      }
      var user = userCredential.user;
      if (user == null) throw StateError('Account creation returned no user.');

      if (email.isNotEmpty && password.isNotEmpty && !emailLinked) {
        userCredential = await user.linkWithCredential(
          EmailAuthProvider.credential(email: email, password: password),
        );
        user = userCredential.user;
        if (user == null) throw StateError('Email link returned no user.');
      }

      final profileRef = FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid);
      final profile = await profileRef.get();
      final profileData = profile.data() ?? <String, dynamic>{};
      final payload = <String, dynamic>{
        'uid': user.uid,
        'name': profileData['name'] ?? _name.text.trim(),
        'phone': PhoneAuthService.normalizePhoneNumber(_phone.text),
        'role': profileData['role'] ?? 'worker',
      };
      if (email.isNotEmpty) payload['email'] = email;
      if (!profile.exists) payload['createdAt'] = FieldValue.serverTimestamp();
      await profileRef.set(payload, SetOptions(merge: true));

      if (mounted) {
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => const MainNavigationScreen()),
          (_) => false,
        );
      }
    } on FirebaseAuthException catch (error) {
      _authCompletionStarted = false;
      _message(error.message ?? 'تعذر إنشاء الحساب.');
    } catch (error) {
      _authCompletionStarted = false;
      _message('حدث خطأ أثناء إنشاء الحساب: $error');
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
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(title: const Text('إنشاء حساب')),
        body: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            _field(_name, 'الاسم *', Icons.person_outline),
            const SizedBox(height: 12),
            _field(
              _phone,
              'رقم الهاتف *',
              Icons.phone_outlined,
              keyboardType: TextInputType.phone,
              hintText: '+962 7X XXX XXXX',
              onChanged: (_) {
                if (_codeSent) {
                  setState(() {
                    _codeSent = false;
                    _verificationId = null;
                    _resendToken = null;
                    _otp.clear();
                  });
                }
              },
            ),
            const SizedBox(height: 12),
            _field(
              _email,
              'البريد الإلكتروني (اختياري)',
              Icons.email_outlined,
              keyboardType: TextInputType.emailAddress,
            ),
            const SizedBox(height: 12),
            _field(
              _password,
              'كلمة المرور للبريد (اختيارية)',
              Icons.lock_outline,
              obscure: _obscure,
            ),
            const SizedBox(height: 12),
            _field(
              _confirm,
              'تأكيد كلمة المرور',
              Icons.lock_reset_outlined,
              obscure: _obscure,
            ),
            if (_codeSent) ...[
              const SizedBox(height: 12),
              _field(
                _otp,
                'رمز التحقق',
                Icons.sms_outlined,
                keyboardType: TextInputType.number,
              ),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  onPressed: _loading
                      ? null
                      : () => _sendVerificationCode(
                          PhoneAuthService.normalizePhoneNumber(_phone.text),
                        ),
                  child: const Text('إعادة إرسال الرمز'),
                ),
              ),
            ],
            const SizedBox(height: 20),
            SizedBox(
              height: 50,
              child: ElevatedButton(
                onPressed: _loading
                    ? null
                    : _codeSent
                    ? _verifyCode
                    : _createAccount,
                child: _loading
                    ? const CircularProgressIndicator(color: Colors.white)
                    : Text(
                        _codeSent ? 'تحقق وأنشئ الحساب' : 'إرسال رمز التحقق',
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _field(
    TextEditingController controller,
    String label,
    IconData icon, {
    bool obscure = false,
    TextInputType keyboardType = TextInputType.text,
    String? hintText,
    ValueChanged<String>? onChanged,
  }) {
    return TextField(
      controller: controller,
      obscureText: obscure,
      keyboardType: keyboardType,
      onChanged: onChanged,
      decoration: InputDecoration(
        labelText: label,
        hintText: hintText,
        prefixIcon: Icon(icon),
        suffixIcon: obscure
            ? IconButton(
                icon: Icon(_obscure ? Icons.visibility : Icons.visibility_off),
                onPressed: () => setState(() => _obscure = !_obscure),
              )
            : null,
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

  @override
  void initState() {
    super.initState();
    final user = FirebaseAuth.instance.currentUser;
    final phone =
        user?.phoneNumber ??
        FarmSessionService.currentUserProfile.value?['phone']?.toString();
    if (phone != null && phone.isNotEmpty) _contact.text = phone;
  }

  String _code(String prefix) {
    const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final random = Random.secure();
    return '$prefix-${List.generate(4, (_) => chars[random.nextInt(chars.length)]).join()}';
  }

  String _authEmail(String contact) {
    if (contact.contains('@')) return contact;
    final digits = contact.replaceAll(RegExp(r'[^0-9]'), '');
    return 'phone_$digits@terralogic.app';
  }

  Future<void> _resetPassword() async {
    final contact = _contact.text.trim();
    final email =
        FirebaseAuth.instance.currentUser?.email ??
        FarmSessionService.currentUserProfile.value?['email']?.toString() ??
        (contact.isEmpty ? '' : _authEmail(contact));
    if (email.isEmpty) {
      _show('أدخل رقم الهاتف أو البريد الإلكتروني أولاً');
      return;
    }
    try {
      await FirebaseAuth.instance.sendPasswordResetEmail(email: email);
      _show('تم إرسال رابط إعادة تعيين كلمة المرور');
    } on FirebaseAuthException catch (error) {
      _show(error.message ?? 'تعذر إرسال رابط إعادة التعيين');
    } catch (error) {
      _show('تعذر إرسال رابط إعادة التعيين: $error');
    }
  }

  Future<void> _createFarm() async {
    final farmName = _farmName.text.trim();
    final contact = _contact.text.trim();
    final password = _password.text;
    if (farmName.isEmpty) {
      _show('أكمل جميع الحقول المطلوبة');
      return;
    }

    setState(() => _loading = true);
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) {
        throw StateError('سجّل الدخول برقم هاتف موثّق قبل إنشاء المزرعة.');
      }
      if (user.phoneNumber != null) {
        final enteredPhone = contact.isEmpty
            ? user.phoneNumber!
            : PhoneAuthService.normalizePhoneNumber(contact);
        if (PhoneAuthService.normalizePhoneNumber(user.phoneNumber!) !=
            enteredPhone) {
          throw FirebaseAuthException(
            code: 'account-mismatch',
            message: 'رقم الهاتف لا يطابق الحساب الموثّق.',
          );
        }
      } else {
        final accountEmail = user.email;
        if (accountEmail == null || password.isEmpty) {
          throw StateError('سجّل الدخول برقم هاتف موثّق قبل إنشاء المزرعة.');
        }
        await user.reauthenticateWithCredential(
          EmailAuthProvider.credential(email: accountEmail, password: password),
        );
      }

      final profile = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .get();
      final ownerName = profile.data()?['name']?.toString() ?? 'مالك المزرعة';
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
      batch.set(firestore.collection('users').doc(user.uid), {
        'farm_code': farmCode,
        'farm_name': farmName,
        'role': 'owner',
        'phone': user.phoneNumber ?? contact,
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
            'phone': user.phoneNumber ?? contact,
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
      if (mounted) _showCodes(farmCode, adminCode);
    } catch (error) {
      _show('تعذر إنشاء المزرعة: $error');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _show(String text) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
    }
  }

  void _showCodes(String farmCode, String adminCode) {
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: const Text('تم إنشاء المزرعة'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _codeRow('كود المزرعة / العمال', farmCode),
            const SizedBox(height: 10),
            _codeRow('كود المدراء', adminCode),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              Navigator.pop(context);
            },
            child: const Text('تم'),
          ),
        ],
      ),
    );
  }

  Widget _codeRow(String label, String code) {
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
          tooltip: 'نسخ',
          icon: const Icon(Icons.copy),
          onPressed: () async {
            await Clipboard.setData(ClipboardData(text: code));
            _show('تم النسخ');
          },
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(title: const Text('إنشاء مزرعة')),
        body: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            TextField(
              controller: _farmName,
              decoration: const InputDecoration(
                labelText: 'اسم المزرعة *',
                prefixIcon: Icon(Icons.agriculture),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _contact,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(
                labelText: 'رقم الهاتف المرتبط بالحساب',
                prefixIcon: Icon(Icons.contact_phone),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _password,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: 'كلمة المرور للحسابات السابقة',
                prefixIcon: Icon(Icons.lock_outline),
              ),
            ),
            const SizedBox(height: 20),
            SizedBox(
              height: 50,
              child: ElevatedButton(
                onPressed: _loading ? null : _createFarm,
                child: _loading
                    ? const CircularProgressIndicator(color: Colors.white)
                    : const Text('إنشاء مزرعة'),
              ),
            ),
            TextButton(
              onPressed: _loading ? null : _resetPassword,
              style: TextButton.styleFrom(
                visualDensity: VisualDensity.compact,
                foregroundColor: Colors.grey.shade700,
                textStyle: const TextStyle(fontSize: 12),
              ),
              child: const Text('نسيت كلمة المرور؟'),
            ),
          ],
        ),
      ),
    );
  }
}
