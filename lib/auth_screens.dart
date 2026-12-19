import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'core/phone_auth_service.dart';
import 'core/farm_session_service.dart';
import 'core/language_controller.dart';
import 'core/notification_service.dart';
import 'core/terra_theme.dart';
import 'main.dart';
import 'signup_screen.dart';
import 'shared/widgets/terra_auth_visuals.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _identifierController = TextEditingController();
  final _passwordController = TextEditingController();
  final _farmCodeController = TextEditingController(); // كود المدير أو العامل
  bool _isLoading = false;
  bool _obscurePassword = true;

  @override
  void dispose() {
    _identifierController.dispose();
    _passwordController.dispose();
    _farmCodeController.dispose();
    super.dispose();
  }

  Future<List<String>> _resolveEmailCandidates(String identifier) async {
    final trimmedIdentifier = identifier.trim();
    if (trimmedIdentifier.contains('@')) {
      return [trimmedIdentifier.toLowerCase()];
    }

    if (!PhoneAuthService.isValidPhoneNumber(trimmedIdentifier)) {
      throw FirebaseAuthException(
        code: 'invalid-phone-number',
        message: 'Enter a valid phone number.',
      );
    }

    final profileEmail = await FarmSessionService.findAuthEmailForPhone(
      trimmedIdentifier,
    );
    return {
      if (profileEmail != null) profileEmail,
      ...PhoneAuthService.legacyEmailCandidatesForPhone(trimmedIdentifier),
    }.toList();
  }

  Future<String> _resolveEmail(String identifier) async {
    final candidates = await _resolveEmailCandidates(identifier);
    if (candidates.isNotEmpty) return candidates.first;
    throw FirebaseAuthException(
      code: 'user-not-found',
      message: 'Phone number is not registered.',
    );
  }

  Future<void> _resetPassword(bool isArabic) async {
    final identifier = _identifierController.text.trim();
    if (identifier.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isArabic
                ? 'أدخل رقم الهاتف أو البريد الإلكتروني أولاً'
                : 'Enter your phone or email first',
          ),
        ),
      );
      return;
    }
    if (!identifier.contains('@') &&
        !PhoneAuthService.isValidPhoneNumber(identifier)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isArabic ? 'أدخل رقم هاتف صحيحاً' : 'Enter a valid phone number.',
          ),
        ),
      );
      return;
    }

    try {
      final email = await _resolveEmail(identifier);
      if (email.isEmpty) {
        throw FirebaseAuthException(
          code: 'user-not-found',
          message: 'The account has no email address.',
        );
      }
      if (email.endsWith('@terralogic.app')) {
        throw FirebaseAuthException(
          code: 'missing-recovery-email',
          message: isArabic
              ? 'لا يوجد بريد إلكتروني لاستعادة كلمة المرور لهذا الحساب'
              : 'No recovery email is available for this account',
        );
      }
      await FirebaseAuth.instance.sendPasswordResetEmail(email: email);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isArabic
                ? 'تم إرسال رابط إعادة تعيين كلمة المرور'
                : 'Password reset link sent',
          ),
        ),
      );
    } on FirebaseAuthException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            error.message ??
                (isArabic
                    ? 'تعذر إرسال رابط إعادة التعيين'
                    : 'Could not send reset link'),
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isArabic
                ? 'تعذر إرسال رابط إعادة التعيين: $error'
                : 'Could not send reset link: $error',
          ),
        ),
      );
    }
  }

  // تسجيل الدخول برقم الهاتف
  Future<void> _login(bool isArabic) async {
    final identifier = _identifierController.text.trim();
    final password = _passwordController.text.trim();
    final farmCodeInput = _farmCodeController.text.trim().toUpperCase();

    if (identifier.isEmpty || password.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isArabic
                ? 'الرجاء إدخال رقم الهاتف أو البريد وكلمة المرور'
                : 'Please enter your phone or email and password',
          ),
          backgroundColor: Colors.orange.shade800,
        ),
      );
      return;
    }
    if (!identifier.contains('@') &&
        !PhoneAuthService.isValidPhoneNumber(identifier)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isArabic ? 'أدخل رقم هاتف صحيحاً' : 'Enter a valid phone number.',
          ),
          backgroundColor: Colors.orange.shade800,
        ),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      final emailCandidates = await _resolveEmailCandidates(identifier);
      UserCredential? userCredential;
      FirebaseAuthException? accountNotFound;
      for (final email in emailCandidates) {
        try {
          userCredential = await FirebaseAuth.instance
              .signInWithEmailAndPassword(email: email, password: password);
          break;
        } on FirebaseAuthException catch (error) {
          if (error.code != 'user-not-found') rethrow;
          accountNotFound = error;
        }
      }
      if (userCredential == null) {
        throw accountNotFound ??
            FirebaseAuthException(
              code: 'user-not-found',
              message: 'Phone number is not registered.',
            );
      }

      final user = userCredential.user;
      if (user != null) {
        final userDoc = await FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .get();
        if (!userDoc.exists) {
          throw FirebaseAuthException(
            code: 'profile-not-found',
            message: 'User profile was not found.',
          );
        }

        final uData = userDoc.data() ?? <String, dynamic>{};
        DocumentSnapshot<Map<String, dynamic>>? selectedFarm;
        var selectedRole = 'manager';

        if (farmCodeInput.isNotEmpty) {
          final farmQuery = await FirebaseFirestore.instance
              .collection('farms')
              .where('admin_key', isEqualTo: farmCodeInput)
              .limit(1)
              .get();
          if (farmQuery.docs.isNotEmpty) {
            selectedFarm = farmQuery.docs.first;
          } else {
            final workerQuery = await FirebaseFirestore.instance
                .collection('farms')
                .where('worker_code', isEqualTo: farmCodeInput)
                .limit(1)
                .get();
            if (workerQuery.docs.isNotEmpty) {
              selectedFarm = workerQuery.docs.first;
              selectedRole = 'worker';
            } else {
              final farmById = await FirebaseFirestore.instance
                  .collection('farms')
                  .doc(farmCodeInput)
                  .get();
              if (farmById.exists) {
                selectedFarm = farmById;
                selectedRole = 'worker';
              }
            }
          }

          if (selectedFarm == null) {
            await FirebaseAuth.instance.signOut();
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    isArabic
                        ? 'الكود غير صحيح. استخدم كود المدراء أو كود المزرعة/العمال.'
                        : 'Invalid code. Use the admin or farm/worker code.',
                  ),
                  backgroundColor: Colors.red.shade700,
                ),
              );
            }
            return;
          }

          final farmCode = selectedFarm.id;
          final farmData = selectedFarm.data() ?? <String, dynamic>{};
          final name = uData['name']?.toString() ?? 'مستخدم';
          final phone = uData['phone']?.toString() ?? '';
          final email = uData['email']?.toString() ?? user.email ?? '';
          final profileReference = FirebaseFirestore.instance
              .collection('users')
              .doc(user.uid);
          final membershipReference = FirebaseFirestore.instance
              .collection('farm_members')
              .doc('${farmCode}_${user.uid}');
          var isFirstFarmJoin = false;
          await FirebaseFirestore.instance.runTransaction((transaction) async {
            final membership = await transaction.get(membershipReference);
            isFirstFarmJoin = !membership.exists;
            transaction.set(profileReference, {
              'farm_code': farmCode,
              'farm_name': farmData['farm_name'] ?? '',
              'role': selectedRole,
              'updatedAt': FieldValue.serverTimestamp(),
            }, SetOptions(merge: true));
            if (!membership.exists) {
              transaction.set(membershipReference, {
                'farm_code': farmCode,
                'user_uid': user.uid,
                'uid': user.uid,
                'role': selectedRole,
                'name': name,
                'phone': phone,
                'email': email,
                'joined_at': FieldValue.serverTimestamp(),
                'last_used_at': FieldValue.serverTimestamp(),
              });
            }
          });
          await FarmSessionService.upsertFarmMemberWorker(
            farmCode: farmCode,
            uid: user.uid,
            role: selectedRole,
            profile: {
              ...uData,
              'uid': user.uid,
              'user_id': user.uid,
              'name': name,
              'phone': phone,
              'email': email,
            },
          );
          if (isFirstFarmJoin) {
            try {
              await FarmNotificationService.notifyMemberJoined(
                name,
                selectedRole,
                farmCode,
              );
            } catch (_) {
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      isArabic
                          ? 'تم الانضمام، لكن تعذر إرسال إشعار الفريق.'
                          : 'Joined successfully, but the team notification failed.',
                    ),
                  ),
                );
              }
            }
          }
        } else {
          await FirebaseFirestore.instance
              .collection('users')
              .doc(user.uid)
              .set({
                'farm_code': FieldValue.delete(),
                'farm_name': FieldValue.delete(),
                'role': 'worker',
                'updatedAt': FieldValue.serverTimestamp(),
              }, SetOptions(merge: true));
        }
      }

      if (mounted) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (context) => const MainNavigationScreen()),
        );
      }
    } on FirebaseAuthException catch (e) {
      String message = isArabic
          ? 'فشل تسجيل الدخول: ${e.message}'
          : 'Login failed: ${e.message}';
      if (e.code == 'user-not-found') {
        message = isArabic
            ? 'الحساب غير موجود، تأكد من البريد الإلكتروني أو رقم الهاتف'
            : 'Account not found. Check your email or phone number.';
      } else if (e.code == 'wrong-password' || e.code == 'invalid-credential') {
        message = isArabic
            ? 'البريد الإلكتروني أو رقم الهاتف أو كلمة المرور غير صحيحة'
            : 'Email, phone number, or password is incorrect.';
      } else if (e.code == 'invalid-email') {
        message = isArabic
            ? 'صيغة البريد الإلكتروني غير صحيحة'
            : 'Invalid email format';
      } else if (e.code == 'network-request-failed') {
        message = isArabic
            ? 'تأكد من الاتصال بالإنترنت'
            : 'Check your internet connection';
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(message),
            backgroundColor: Colors.red.shade700,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(isArabic ? 'حدث خطأ غير متوقع: $e' : 'Error: $e'),
            backgroundColor: Colors.red.shade700,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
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
                    title: isArabic ? 'تسجيل الدخول' : 'Sign in',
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
                      padding: const EdgeInsets.fromLTRB(24, 18, 24, 28),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          TextField(
                            controller: _identifierController,
                            keyboardType: TextInputType.emailAddress,
                            decoration: InputDecoration(
                              labelText: isArabic
                                  ? 'البريد الإلكتروني أو رقم الهاتف *'
                                  : 'Email address or phone number *',
                              prefixIcon: const Icon(
                                Icons.contact_phone_outlined,
                              ),
                            ),
                          ),
                          const SizedBox(height: 14),
                          TextField(
                            controller: _passwordController,
                            obscureText: _obscurePassword,
                            decoration: InputDecoration(
                              labelText: isArabic
                                  ? 'كلمة المرور *'
                                  : 'Password *',
                              prefixIcon: const Icon(Icons.lock_outline),
                              suffixIcon: IconButton(
                                icon: Icon(
                                  _obscurePassword
                                      ? Icons.visibility_outlined
                                      : Icons.visibility_off_outlined,
                                ),
                                onPressed: () => setState(
                                  () => _obscurePassword = !_obscurePassword,
                                ),
                              ),
                            ),
                          ),
                          Align(
                            alignment: AlignmentDirectional.centerEnd,
                            child: TextButton(
                              onPressed: _isLoading
                                  ? null
                                  : () => _resetPassword(isArabic),
                              child: Text(
                                isArabic
                                    ? 'هل نسيت كلمة المرور؟'
                                    : 'Forgot your password?',
                              ),
                            ),
                          ),
                          TextField(
                            controller: _farmCodeController,
                            textCapitalization: TextCapitalization.characters,
                            decoration: InputDecoration(
                              labelText: isArabic
                                  ? 'كود المزرعة (اختياري)'
                                  : 'Farm code (optional)',
                              hintText: 'ADM-XXXX / FARM-XXXX',
                              prefixIcon: const Icon(Icons.vpn_key_outlined),
                              helperText: isArabic
                                  ? 'اتركه فارغاً للدخول إلى حسابك فقط'
                                  : 'Leave empty to sign in to your account only',
                            ),
                          ),
                          const SizedBox(height: 16),
                          SizedBox(
                            height: 50,
                            child: ElevatedButton(
                              onPressed: _isLoading
                                  ? null
                                  : () => _login(isArabic),
                              child: _isLoading
                                  ? const SizedBox(
                                      width: 20,
                                      height: 20,
                                      child: CircularProgressIndicator(
                                        color: Colors.white,
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : Text(
                                      isArabic ? 'تسجيل الدخول' : 'Sign in',
                                      style: const TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                            ),
                          ),
                          const SizedBox(height: 18),
                          Row(
                            children: [
                              const Expanded(child: Divider()),
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                ),
                                child: Text(
                                  isArabic
                                      ? 'أو الدخول بواسطة'
                                      : 'Or continue with',
                                  style: TextStyle(
                                    color: Theme.of(
                                      context,
                                    ).colorScheme.onSurfaceVariant,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                              const Expanded(child: Divider()),
                            ],
                          ),
                          const SizedBox(height: 12),
                          _buildSocialSignInRow(),
                          const SizedBox(height: 12),
                          Wrap(
                            alignment: WrapAlignment.center,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(
                                isArabic
                                    ? 'ليس لديك حساب؟ '
                                    : "Don't have an account? ",
                                style: TextStyle(
                                  color: Theme.of(
                                    context,
                                  ).colorScheme.onSurfaceVariant,
                                  fontSize: 13,
                                ),
                              ),
                              TextButton(
                                onPressed: () => Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => const SignUpScreen(),
                                  ),
                                ),
                                style: TextButton.styleFrom(
                                  visualDensity: VisualDensity.compact,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 2,
                                  ),
                                ),
                                child: Text(
                                  isArabic ? 'إنشاء حساب' : 'Create account',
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

  Widget _buildSocialSignInRow() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _socialBadge(
          const Icon(Icons.facebook_rounded, color: Color(0xFF1877F2)),
        ),
        const SizedBox(width: 14),
        _socialBadge(
          const Text(
            'G',
            style: TextStyle(
              color: Color(0xFF4285F4),
              fontSize: 23,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        const SizedBox(width: 14),
        _socialBadge(
          Icon(
            Icons.phone_iphone_rounded,
            color: Theme.of(context).colorScheme.onSurface,
          ),
        ),
      ],
    );
  }

  Widget _socialBadge(Widget icon) {
    return Container(
      width: 42,
      height: 42,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: TerraTheme.surfaceColor(context),
        border: Border.all(color: TerraTheme.borderColor(context)),
      ),
      alignment: Alignment.center,
      child: icon,
    );
  }
}

class OtpVerificationScreen extends StatelessWidget {
  const OtpVerificationScreen({
    super.key,
    required this.onVerify,
    required this.onResend,
  });

  final ValueChanged<String> onVerify;
  final VoidCallback onResend;

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: TerraTheme.pageBackground(context),
        body: SafeArea(
          child: Column(
            children: [
              TerraAuthHeader(
                title: 'أدخل رمز التحقق',
                leading: IconButton(
                  icon: const Icon(
                    Icons.arrow_back_rounded,
                    color: Colors.white,
                  ),
                  tooltip: 'رجوع',
                  onPressed: () => Navigator.pop(context),
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
                  child: OtpVerificationPanel(
                    onVerify: onVerify,
                    onResend: onResend,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class OtpVerificationPanel extends StatefulWidget {
  const OtpVerificationPanel({
    super.key,
    required this.onVerify,
    required this.onResend,
  });

  final ValueChanged<String> onVerify;
  final VoidCallback onResend;

  @override
  State<OtpVerificationPanel> createState() => _OtpVerificationPanelState();
}

class _OtpVerificationPanelState extends State<OtpVerificationPanel> {
  static const _codeLength = 6;
  final _controllers = List.generate(
    _codeLength,
    (_) => TextEditingController(),
  );
  final _focusNodes = List.generate(_codeLength, (_) => FocusNode());
  Timer? _resendTimer;
  int _remainingSeconds = 24;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _startResendTimer();
  }

  @override
  void dispose() {
    _resendTimer?.cancel();
    for (final controller in _controllers) {
      controller.dispose();
    }
    for (final focusNode in _focusNodes) {
      focusNode.dispose();
    }
    super.dispose();
  }

  void _startResendTimer() {
    _resendTimer?.cancel();
    _resendTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_remainingSeconds <= 1) {
        timer.cancel();
        setState(() => _remainingSeconds = 0);
      } else {
        setState(() => _remainingSeconds -= 1);
      }
    });
  }

  void _onDigitChanged(int index, String value) {
    if (value.isNotEmpty && index < _codeLength - 1) {
      _focusNodes[index + 1].requestFocus();
    } else if (value.isEmpty && index > 0) {
      _focusNodes[index - 1].requestFocus();
    }
    if (_errorMessage != null) setState(() => _errorMessage = null);
  }

  void _confirm() {
    final code = _controllers.map((controller) => controller.text).join();
    if (code.length != _codeLength) {
      setState(() {
        _errorMessage = 'أدخل رمز التحقق المكوّن من 6 أرقام';
      });
      return;
    }
    widget.onVerify(code);
  }

  void _resend() {
    widget.onResend();
    setState(() => _remainingSeconds = 24);
    _startResendTimer();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'تم إرسال رمز التحقق المكوّن من 6 أرقام إلى هاتفك',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 14, height: 1.6),
        ),
        const SizedBox(height: 22),
        Directionality(
          textDirection: TextDirection.ltr,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(_codeLength, (index) {
              return Padding(
                padding: EdgeInsetsDirectional.only(
                  end: index == _codeLength - 1 ? 0 : 7,
                ),
                child: SizedBox(
                  width: 43,
                  height: 48,
                  child: TextField(
                    key: ValueKey('otp-digit-$index'),
                    controller: _controllers[index],
                    focusNode: _focusNodes[index],
                    keyboardType: TextInputType.number,
                    textAlign: TextAlign.center,
                    maxLength: 1,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(1),
                    ],
                    decoration: InputDecoration(
                      counterText: '',
                      contentPadding: EdgeInsets.zero,
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(7),
                        borderSide: const BorderSide(color: TerraTheme.olive),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(7),
                        borderSide: const BorderSide(
                          color: TerraTheme.forest,
                          width: 1.8,
                        ),
                      ),
                    ),
                    onChanged: (value) => _onDigitChanged(index, value),
                  ),
                ),
              );
            }),
          ),
        ),
        if (_errorMessage != null) ...[
          const SizedBox(height: 8),
          Text(
            _errorMessage!,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.red, fontSize: 12),
          ),
        ],
        const SizedBox(height: 12),
        if (_remainingSeconds > 0)
          Text(
            'إعادة الإرسال خلال $_remainingSeconds ثانية',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              fontSize: 12,
            ),
          )
        else
          TextButton(
            onPressed: _resend,
            child: const Text('إعادة إرسال الرمز'),
          ),
        const SizedBox(height: 20),
        SizedBox(
          height: 48,
          child: ElevatedButton(
            onPressed: _confirm,
            child: const Text(
              'تأكيد والتحقق',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        ),
      ],
    );
  }
}
