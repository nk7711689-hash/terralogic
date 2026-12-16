import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:terralogic/core/farm_session_service.dart';
import 'package:terralogic/core/language_controller.dart';
import 'package:terralogic/core/terra_theme.dart';

class GeneralSettingsScreen extends StatefulWidget {
  const GeneralSettingsScreen({super.key, required this.isArabic});

  final bool isArabic;

  @override
  State<GeneralSettingsScreen> createState() => _GeneralSettingsScreenState();
}

class _GeneralSettingsScreenState extends State<GeneralSettingsScreen> {
  bool _isWorking = false;

  @override
  Widget build(BuildContext context) {
    final isAr = widget.isArabic;
    final isSignedIn = FirebaseAuth.instance.currentUser != null;
    final hasFarm = FarmSessionService.currentFarmCode.trim().isNotEmpty;

    return Directionality(
      textDirection: isAr ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        appBar: AppBar(
          title: Text(isAr ? 'الإعدادات العامة' : 'General settings'),
        ),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            ValueListenableBuilder<bool>(
              valueListenable: TerraTheme.isDarkMode,
              builder: (context, isDarkMode, _) => SwitchListTile(
                secondary: const Icon(Icons.dark_mode_outlined),
                title: Text(isAr ? 'المظهر الداكن' : 'Dark mode'),
                value: isDarkMode,
                onChanged: (value) => TerraTheme.isDarkMode.value = value,
              ),
            ),
            ListTile(
              leading: const Icon(Icons.translate_rounded),
              title: Text(isAr ? 'اللغة' : 'Language'),
              subtitle: Text(isAr ? 'العربية' : 'English'),
              onTap: () {
                AppLanguage.toggleLanguage();
                Navigator.pop(context);
              },
            ),
            if (isSignedIn && hasFarm)
              ListTile(
                leading: const Icon(Icons.logout_outlined),
                title: Text(
                  isAr ? 'تسجيل الخروج من المزرعة' : 'Exit farm session',
                ),
                onTap: _isWorking ? null : () => _confirmExitFarmSession(isAr),
              ),
            if (isSignedIn)
              ListTile(
                leading: Icon(Icons.logout_rounded, color: Colors.red.shade700),
                title: Text(
                  isAr ? 'تسجيل خروج من الحساب' : 'Sign out of account',
                  style: TextStyle(color: Colors.red.shade700),
                ),
                onTap: _isWorking ? null : () => _confirmSignOut(isAr),
              ),
            if (_isWorking)
              const Padding(
                padding: EdgeInsets.all(20),
                child: Center(child: CircularProgressIndicator()),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmExitFarmSession(bool isAr) async {
    final farmCode = FarmSessionService.currentFarmCode.trim();
    if (farmCode.isEmpty || FirebaseAuth.instance.currentUser == null) return;

    final shouldLeave = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(isAr ? 'تسجيل الخروج من المزرعة' : 'Exit farm session'),
        content: Text(
          isAr
              ? 'سيتم إغلاق جلسة المزرعة الحالية فقط. ستبقى عضويتك وسجلّك ضمن فريق المزرعة ويمكنك العودة لاحقاً من إعدادات الحساب.'
              : 'Only the current farm session will end. Your membership and staff record stay intact, and you can re-enter later from Account Settings.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(isAr ? 'إلغاء' : 'Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(isAr ? 'تسجيل الخروج من المزرعة' : 'Exit farm'),
          ),
        ],
      ),
    );
    if (shouldLeave != true || !mounted) return;

    setState(() => _isWorking = true);
    try {
      await FarmSessionService.exitActiveFarmSession();
      if (!mounted) return;
      Navigator.pop(context);
    } on FirebaseException catch (error) {
      _showMessage(
        error.message ??
            (isAr
                ? 'تعذر تسجيل الخروج من المزرعة.'
                : 'Could not exit the farm.'),
      );
    } catch (_) {
      _showMessage(
        isAr ? 'تعذر تسجيل الخروج من المزرعة.' : 'Could not exit the farm.',
      );
    } finally {
      if (mounted) setState(() => _isWorking = false);
    }
  }

  Future<void> _confirmSignOut(bool isAr) async {
    final shouldSignOut = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(isAr ? 'تسجيل الخروج' : 'Sign out'),
        content: Text(
          isAr
              ? 'سيبقى انضمامك إلى المزارع محفوظاً. هل تريد تسجيل الخروج؟'
              : 'Your farm memberships will be kept. Do you want to sign out?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(isAr ? 'إلغاء' : 'Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(isAr ? 'تسجيل الخروج' : 'Sign out'),
          ),
        ],
      ),
    );
    if (shouldSignOut != true || !mounted) return;

    setState(() => _isWorking = true);
    try {
      await FirebaseAuth.instance.signOut();
      if (mounted) {
        Navigator.of(context).popUntil((route) => route.isFirst);
      }
    } on FirebaseAuthException catch (error) {
      _showMessage(
        error.message ?? (isAr ? 'تعذر تسجيل الخروج.' : 'Could not sign out.'),
      );
    } finally {
      if (mounted) setState(() => _isWorking = false);
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }
}
