import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:terralogic/core/cloudinary_service.dart';
import 'package:terralogic/core/farm_session_service.dart';
import 'package:terralogic/core/terra_theme.dart';
import 'package:terralogic/account_settings_screen.dart';
import 'package:terralogic/auth_screens.dart';
import 'package:terralogic/general_settings_screen.dart';
import 'package:terralogic/features/management/presentation/screens/farm_settings_screen.dart';

class TerraDrawer extends StatefulWidget {
  final bool isArabic;
  final ValueChanged<int>? onNavigateTab;

  const TerraDrawer({super.key, required this.isArabic, this.onNavigateTab});

  @override
  State<TerraDrawer> createState() => _TerraDrawerState();
}

class _TerraDrawerState extends State<TerraDrawer> {
  final ImagePicker _imagePicker = ImagePicker();
  bool _isUploadingImage = false;
  bool _isEnteringFarm = false;
  String? _selectedFarmCode;
  String? _farmOptionsKey;
  Future<List<_FarmChoice>>? _farmOptionsFuture;

  @override
  Widget build(BuildContext context) {
    final isAr = widget.isArabic;
    final theme = Theme.of(context);
    final isDark = TerraTheme.isDark(context);
    final profile = FarmSessionService.currentUserProfile.value;
    final user = FirebaseAuth.instance.currentUser;
    final isSignedIn = user != null;
    final hasFarm =
        isSignedIn && FarmSessionService.currentFarmCode.trim().isNotEmpty;
    final farmName = hasFarm
        ? (FarmSessionService.currentFarmData.value?['farm_name']?.toString() ??
              profile?['farm_name']?.toString() ??
              '')
        : '';
    final name = isSignedIn
        ? (profile?['name']?.toString() ?? user.displayName ?? '')
        : (isAr ? '---' : '...');
    final photoUrl = isSignedIn
        ? (profile?['photo_url']?.toString() ?? '')
        : '';
    final phone = profile?['phone']?.toString().trim().isNotEmpty == true
        ? profile!['phone'].toString()
        : user?.phoneNumber ?? '';
    final email = user?.email ?? profile?['email']?.toString() ?? '';
    final contact = phone.isNotEmpty ? phone : email;

    return Directionality(
      textDirection: isAr ? TextDirection.rtl : TextDirection.ltr,
      child: Drawer(
        backgroundColor: theme.colorScheme.surface,
        child: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: ListView(
                  padding: EdgeInsets.zero,
                  children: [
                    InkWell(
                      onTap: isSignedIn
                          ? () => _chooseProfileImage(isAr)
                          : null,
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.fromLTRB(24, 26, 24, 22),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: isDark
                                ? [
                                    TerraTheme.darkRaisedSurface,
                                    TerraTheme.darkSurface,
                                  ]
                                : [
                                    const Color(0xFFE5F0E5),
                                    const Color(0xFFF4F8F1),
                                  ],
                            begin: Alignment.topRight,
                            end: Alignment.bottomLeft,
                          ),
                        ),
                        child: Column(
                          children: [
                            Row(
                              children: [
                                Stack(
                                  alignment: Alignment.bottomRight,
                                  children: [
                                    CircleAvatar(
                                      radius: 36,
                                      backgroundColor: isDark
                                          ? TerraTheme.darkRaisedSurface
                                          : TerraTheme.sage,
                                      child: ClipOval(
                                        child: photoUrl.isEmpty
                                            ? SizedBox(
                                                width: 72,
                                                height: 72,
                                                child: Icon(
                                                  Icons.person_rounded,
                                                  size: 38,
                                                  color:
                                                      theme.colorScheme.primary,
                                                ),
                                              )
                                            : Image.network(
                                                photoUrl,
                                                width: 72,
                                                height: 72,
                                                fit: BoxFit.cover,
                                                loadingBuilder:
                                                    (context, child, progress) {
                                                      if (progress == null) {
                                                        return child;
                                                      }
                                                      return SizedBox(
                                                        width: 72,
                                                        height: 72,
                                                        child: Center(
                                                          child:
                                                              CircularProgressIndicator(
                                                                strokeWidth: 2,
                                                                color: theme
                                                                    .colorScheme
                                                                    .primary,
                                                              ),
                                                        ),
                                                      );
                                                    },
                                                errorBuilder:
                                                    (
                                                      context,
                                                      error,
                                                      stack,
                                                    ) => SizedBox(
                                                      width: 72,
                                                      height: 72,
                                                      child: Icon(
                                                        Icons.person_rounded,
                                                        size: 38,
                                                        color: theme
                                                            .colorScheme
                                                            .primary,
                                                      ),
                                                    ),
                                              ),
                                      ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.all(5),
                                      decoration: BoxDecoration(
                                        color: theme.colorScheme.primary,
                                        shape: BoxShape.circle,
                                      ),
                                      child: _isUploadingImage
                                          ? SizedBox(
                                              width: 12,
                                              height: 12,
                                              child: CircularProgressIndicator(
                                                strokeWidth: 2,
                                                color:
                                                    theme.colorScheme.onPrimary,
                                              ),
                                            )
                                          : Icon(
                                              Icons.camera_alt_rounded,
                                              size: 12,
                                              color:
                                                  theme.colorScheme.onPrimary,
                                            ),
                                    ),
                                  ],
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      Text(
                                        name,
                                        textAlign: TextAlign.right,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontWeight: FontWeight.w800,
                                          color: theme.colorScheme.onSurface,
                                          fontSize: 15,
                                        ),
                                      ),
                                      if (contact.isNotEmpty) ...[
                                        const SizedBox(height: 4),
                                        Text(
                                          contact,
                                          textAlign: TextAlign.right,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            color: theme
                                                .colorScheme
                                                .onSurfaceVariant,
                                            fontSize: 12,
                                          ),
                                        ),
                                      ],
                                      if (hasFarm &&
                                          farmName.trim().isNotEmpty) ...[
                                        const SizedBox(height: 7),
                                        Text(
                                          farmName,
                                          textAlign: TextAlign.right,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontWeight: FontWeight.w700,
                                            color: theme.colorScheme.onSurface,
                                            fontSize: 13,
                                          ),
                                        ),
                                      ],
                                      if (hasFarm) ...[
                                        const SizedBox(height: 7),
                                        Align(
                                          alignment:
                                              AlignmentDirectional.centerEnd,
                                          child: _roleBadge(context, isAr),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            if (isSignedIn) ...[
                              const SizedBox(height: 8),
                              Text(
                                isAr
                                    ? 'اضغط على الصورة لتغييرها'
                                    : 'Tap the photo to change it',
                                style: TextStyle(
                                  color: theme.colorScheme.onSurfaceVariant,
                                  fontSize: 10,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                    if (isSignedIn && !hasFarm) _buildFarmSelector(isAr, user),
                    if (isSignedIn) ...[
                      _sectionTitle(context, isAr ? 'الحساب' : 'Account'),
                      _item(
                        context,
                        Icons.manage_accounts_outlined,
                        isAr ? 'إعدادات الحساب' : 'Account settings',
                        () => _open(
                          context,
                          AccountSettingsScreen(isArabic: isAr),
                        ),
                      ),
                    ],
                    _buildGeneralSettings(isAr),
                    if (isSignedIn && FarmSessionService.canManageFarmSettings)
                      _item(
                        context,
                        Icons.admin_panel_settings_outlined,
                        isAr ? 'إعدادات المزرعة' : 'Farm settings',
                        () =>
                            _open(context, FarmSettingsScreen(isArabic: isAr)),
                      ),
                  ],
                ),
              ),
              Divider(height: 1, color: theme.colorScheme.outlineVariant),
              ListTile(
                dense: true,
                contentPadding: const EdgeInsets.symmetric(horizontal: 24),
                leading: Icon(
                  Icons.info_outline_rounded,
                  color: theme.colorScheme.primary,
                ),
                title: Text(
                  isAr ? 'عن التطبيق' : 'About',
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: theme.colorScheme.onSurface,
                  ),
                ),
                subtitle: const Text('TerraLogic · v1.0.0'),
                onTap: () => showAboutDialog(
                  context: context,
                  applicationName: 'TerraLogic',
                  applicationVersion: 'v1.0.0',
                ),
              ),
              if (!isSignedIn)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                  child: SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: () {
                        Navigator.pop(context);
                        Navigator.push(
                          context,
                          MaterialPageRoute<void>(
                            builder: (_) => const LoginScreen(),
                          ),
                        );
                      },
                      icon: const Icon(Icons.login_rounded),
                      label: Text(isAr ? 'تسجيل الدخول' : 'Log in'),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFarmSelector(bool isAr, User user) {
    final memberships = FirebaseFirestore.instance
        .collection('farm_members')
        .where('user_uid', isEqualTo: user.uid)
        .snapshots();

    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: memberships,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return ListTile(
            dense: true,
            leading: const Icon(Icons.error_outline, color: Colors.redAccent),
            title: Text(
              isAr ? 'تعذر تحميل المزارع' : 'Could not load farms',
              style: const TextStyle(fontSize: 13),
            ),
          );
        }
        if (!snapshot.hasData) {
          return const ListTile(
            dense: true,
            leading: SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          );
        }

        final membershipsByCode =
            <String, QueryDocumentSnapshot<Map<String, dynamic>>>{};
        for (final membership in snapshot.data!.docs) {
          final code = membership.data()['farm_code']?.toString().trim() ?? '';
          if (code.isNotEmpty) {
            membershipsByCode.putIfAbsent(code, () => membership);
          }
        }
        final farmMemberships = membershipsByCode.values.toList();
        if (farmMemberships.isEmpty) {
          return Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(24, 10, 24, 4),
            child: Text(
              isAr ? 'لا توجد مزارع منضم إليها' : 'No joined farms',
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
                fontSize: 13,
              ),
            ),
          );
        }

        final key = farmMemberships.map((membership) {
          final data = membership.data();
          return '${data['farm_code']}:${data['role']}:${data['farm_name']}';
        }).toList()..sort();
        final optionsKey = key.join('|');
        if (_farmOptionsKey != optionsKey) {
          _farmOptionsKey = optionsKey;
          _farmOptionsFuture = _loadFarmChoices(farmMemberships);
        }

        return FutureBuilder<List<_FarmChoice>>(
          future: _farmOptionsFuture,
          builder: (context, farmSnapshot) {
            if (farmSnapshot.hasError) {
              return ListTile(
                dense: true,
                leading: const Icon(
                  Icons.error_outline,
                  color: Colors.redAccent,
                ),
                title: Text(
                  isAr
                      ? 'تعذر تحميل أسماء المزارع'
                      : 'Could not load farm names',
                  style: const TextStyle(fontSize: 13),
                ),
              );
            }
            final choices = farmSnapshot.data;
            if (choices == null) {
              return const ListTile(
                dense: true,
                leading: SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              );
            }
            final selectedCode =
                choices.any((choice) => choice.code == _selectedFarmCode)
                ? _selectedFarmCode
                : null;

            return Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(16, 8, 16, 4),
              child: Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: selectedCode,
                      isExpanded: true,
                      decoration: InputDecoration(
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 12,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      hint: Text(
                        isAr ? 'اختر المزرعة' : 'Choose a farm',
                        overflow: TextOverflow.ellipsis,
                      ),
                      items: choices
                          .map(
                            (choice) => DropdownMenuItem<String>(
                              value: choice.code,
                              child: Text(
                                choice.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: (code) =>
                          setState(() => _selectedFarmCode = code),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: selectedCode == null || _isEnteringFarm
                        ? null
                        : () => _enterFarm(
                            isAr,
                            choices.firstWhere(
                              (choice) => choice.code == selectedCode,
                            ),
                          ),
                    child: _isEnteringFarm
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : Text(isAr ? 'دخول' : 'Enter'),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Future<List<_FarmChoice>> _loadFarmChoices(
    List<QueryDocumentSnapshot<Map<String, dynamic>>> memberships,
  ) async {
    return Future.wait(
      memberships.map((membership) async {
        final data = membership.data();
        final code = data['farm_code']?.toString().trim() ?? '';
        final farm = await FirebaseFirestore.instance
            .collection('farms')
            .doc(code)
            .get();
        final farmData = farm.data() ?? const <String, dynamic>{};
        return _FarmChoice(
          code: code,
          name: farmData['farm_name']?.toString().trim().isNotEmpty == true
              ? farmData['farm_name'].toString()
              : data['farm_name']?.toString().trim().isNotEmpty == true
              ? data['farm_name'].toString()
              : code,
          role: data['role']?.toString() ?? 'worker',
        );
      }),
    );
  }

  Future<void> _enterFarm(bool isAr, _FarmChoice farm) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || _isEnteringFarm) return;

    setState(() => _isEnteringFarm = true);
    try {
      await FirebaseFirestore.instance.collection('users').doc(user.uid).set({
        'farm_code': farm.code,
        'farm_name': farm.name,
        'role': farm.role,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
      final updated =
          Map<String, dynamic>.from(
              FarmSessionService.currentUserProfile.value ??
                  <String, dynamic>{},
            )
            ..['farm_code'] = farm.code
            ..['farm_name'] = farm.name
            ..['role'] = farm.role;
      FarmSessionService.currentUserProfile.value = updated;
      if (mounted) Navigator.pop(context);
    } on FirebaseException {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isAr ? 'تعذر دخول المزرعة.' : 'Could not enter the farm.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isEnteringFarm = false);
    }
  }

  Widget _buildGeneralSettings(bool isAr) {
    return _item(
      context,
      Icons.settings_outlined,
      isAr ? 'الإعدادات العامة' : 'General settings',
      () => _open(context, GeneralSettingsScreen(isArabic: isAr)),
    );
  }

  Widget _sectionTitle(BuildContext context, String title) => Padding(
    padding: const EdgeInsets.fromLTRB(22, 16, 22, 6),
    child: Text(
      title,
      style: TextStyle(
        color: Theme.of(context).colorScheme.primary,
        fontWeight: FontWeight.w800,
        fontSize: 14,
      ),
    ),
  );

  Widget _roleBadge(BuildContext context, bool isAr) {
    final role = FarmSessionService.currentUserProfile.value?['role']
        ?.toString()
        .toLowerCase();
    final theme = Theme.of(context);
    final label = role == 'owner'
        ? (isAr ? 'مالك المزرعة' : 'Farm owner')
        : role == 'manager' || role == 'admin'
        ? (isAr ? 'مدير المزرعة' : 'Farm manager')
        : (isAr ? 'عضو مزرعة' : 'Farm member');
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: theme.colorScheme.primary.withValues(alpha: .18),
        borderRadius: BorderRadius.circular(9),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: theme.colorScheme.primary,
          fontSize: 10,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  Widget _item(
    BuildContext context,
    IconData icon,
    String title,
    VoidCallback onTap, {
    Color? color,
  }) => ListTile(
    contentPadding: const EdgeInsets.symmetric(horizontal: 24),
    leading: Icon(icon, color: color ?? Theme.of(context).colorScheme.primary),
    title: Text(
      title,
      style: TextStyle(
        fontWeight: FontWeight.w600,
        color: Theme.of(context).colorScheme.onSurface,
      ),
    ),
    onTap: onTap,
  );

  void _open(BuildContext context, Widget screen) {
    Navigator.pop(context);
    Navigator.push(context, MaterialPageRoute(builder: (_) => screen));
  }

  Future<void> _chooseProfileImage(bool isAr) async {
    if (_isUploadingImage) return;
    final hasPhoto =
        (FarmSessionService.currentUserProfile.value?['photo_url']
                ?.toString()
                .trim()
                .isNotEmpty ??
            false) &&
        FirebaseAuth.instance.currentUser != null;
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(Icons.camera_alt_rounded),
              title: Text(isAr ? 'التقاط صورة' : 'Take a photo'),
              onTap: () => Navigator.pop(sheetContext, ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_rounded),
              title: Text(isAr ? 'اختيار من المعرض' : 'Choose from gallery'),
              onTap: () => Navigator.pop(sheetContext, ImageSource.gallery),
            ),
            if (hasPhoto)
              ListTile(
                leading: Icon(
                  Icons.delete_outline_rounded,
                  color: Colors.red.shade700,
                ),
                title: Text(
                  isAr ? 'حذف الصورة الشخصية' : 'Remove profile picture',
                  style: TextStyle(color: Colors.red.shade700),
                ),
                onTap: () {
                  Navigator.pop(sheetContext);
                  _removeProfileImage(isAr);
                },
              ),
          ],
        ),
      ),
    );
    if (source == null) return;
    XFile? picked;
    try {
      picked = await _imagePicker.pickImage(source: source, imageQuality: 85);
    } on PlatformException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isAr
                  ? 'تعذر فتح معرض الصور: ${error.message ?? error.code}'
                  : 'Could not open the image picker: ${error.message ?? error.code}',
            ),
          ),
        );
      }
      return;
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isAr
                  ? 'تعذر اختيار الصورة: $error'
                  : 'Could not choose image: $error',
            ),
          ),
        );
      }
      return;
    }
    final user = FirebaseAuth.instance.currentUser;
    if (picked == null || user == null) return;

    setState(() => _isUploadingImage = true);
    try {
      final url = await const CloudinaryService().uploadImage(
        File(picked.path),
      );
      if (url == null) {
        throw const FormatException('Cloudinary returned no secure_url.');
      }
      await FirebaseFirestore.instance.collection('users').doc(user.uid).set({
        'photo_url': url,
      }, SetOptions(merge: true));
      final updated = Map<String, dynamic>.from(
        FarmSessionService.currentUserProfile.value ?? <String, dynamic>{},
      );
      updated['photo_url'] = url;
      FarmSessionService.currentUserProfile.value = updated;
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isAr
                  ? 'تعذر تحديث الصورة: $e'
                  : 'Could not update profile photo: $e',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isUploadingImage = false);
    }
  }

  Future<void> _removeProfileImage(bool isAr) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || _isUploadingImage) return;

    setState(() => _isUploadingImage = true);
    try {
      await FirebaseFirestore.instance.collection('users').doc(user.uid).set({
        'photo_url': FieldValue.delete(),
      }, SetOptions(merge: true));
      final updated = Map<String, dynamic>.from(
        FarmSessionService.currentUserProfile.value ?? <String, dynamic>{},
      )..remove('photo_url');
      FarmSessionService.currentUserProfile.value = updated;
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isAr ? 'تم حذف الصورة الشخصية' : 'Profile picture removed',
            ),
          ),
        );
      }
    } on FirebaseException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isAr
                  ? 'تعذر حذف الصورة: ${error.message ?? error.code}'
                  : 'Could not remove the profile picture: ${error.message ?? error.code}',
            ),
          ),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isAr
                  ? 'تعذر حذف الصورة: $error'
                  : 'Could not remove the profile picture: $error',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isUploadingImage = false);
    }
  }
}

class _FarmChoice {
  const _FarmChoice({
    required this.code,
    required this.name,
    required this.role,
  });

  final String code;
  final String name;
  final String role;
}
