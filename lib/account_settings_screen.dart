import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:terralogic/core/cloudinary_service.dart';
import 'package:terralogic/core/farm_session_service.dart';
import 'package:terralogic/core/terra_theme.dart';

class AccountSettingsScreen extends StatefulWidget {
  const AccountSettingsScreen({super.key, this.isArabic = true});

  final bool isArabic;

  @override
  State<AccountSettingsScreen> createState() => _AccountSettingsScreenState();
}

class _AccountSettingsScreenState extends State<AccountSettingsScreen> {
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _imagePicker = ImagePicker();
  final Map<String, Future<Map<String, dynamic>?>> _joinedWorkerFutures = {};
  bool _isSaving = false;
  bool _isUploadingPhoto = false;

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isAr = widget.isArabic;
    final user = FirebaseAuth.instance.currentUser;

    return Directionality(
      textDirection: isAr ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        appBar: AppBar(
          title: Text(isAr ? 'إعدادات الحساب' : 'Account settings'),
        ),
        body: user == null
            ? Center(
                child: Text(isAr ? 'يلزم تسجيل الدخول.' : 'Sign in first.'),
              )
            : ValueListenableBuilder<Map<String, dynamic>?>(
                valueListenable: FarmSessionService.currentUserProfile,
                builder: (context, profile, _) {
                  final name =
                      profile?['name']?.toString().trim().isNotEmpty == true
                      ? profile!['name'].toString()
                      : user.displayName ?? (isAr ? 'غير محدد' : 'Not set');
                  final rawEmail =
                      user.email ?? profile?['email']?.toString() ?? '';
                  final email = rawEmail.endsWith('@terralogic.app')
                      ? ''
                      : rawEmail;
                  final phone =
                      profile?['phone']?.toString() ?? user.phoneNumber ?? '';
                  final photoUrl = profile?['photo_url']?.toString() ?? '';

                  return ListView(
                    padding: const EdgeInsets.all(20),
                    children: [
                      Center(
                        child: Stack(
                          alignment: Alignment.bottomRight,
                          children: [
                            CircleAvatar(
                              radius: 54,
                              backgroundColor: TerraTheme.raisedSurfaceColor(
                                context,
                              ),
                              child: ClipOval(
                                child: photoUrl.isEmpty
                                    ? Icon(
                                        Icons.person_rounded,
                                        size: 56,
                                        color: Theme.of(
                                          context,
                                        ).colorScheme.primary,
                                      )
                                    : Image.network(
                                        photoUrl,
                                        width: 108,
                                        height: 108,
                                        fit: BoxFit.cover,
                                        errorBuilder: (_, _, _) => Icon(
                                          Icons.person_rounded,
                                          size: 56,
                                          color: Theme.of(
                                            context,
                                          ).colorScheme.primary,
                                        ),
                                      ),
                              ),
                            ),
                            Material(
                              color: const Color(0xFF1B5E20),
                              shape: const CircleBorder(),
                              child: IconButton(
                                tooltip: isAr
                                    ? 'تغيير الصورة الشخصية'
                                    : 'Change profile photo',
                                onPressed: _isUploadingPhoto
                                    ? null
                                    : () => _changePhoto(isAr),
                                icon: _isUploadingPhoto
                                    ? const SizedBox(
                                        width: 18,
                                        height: 18,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: Colors.white,
                                        ),
                                      )
                                    : const Icon(
                                        Icons.camera_alt_rounded,
                                        color: Colors.white,
                                        size: 18,
                                      ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 24),
                      Card(
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                          side: BorderSide(
                            color: TerraTheme.borderColor(context),
                          ),
                        ),
                        child: Column(
                          children: [
                            _profileDetail(
                              icon: Icons.person_outline_rounded,
                              label: isAr ? 'الاسم' : 'Name',
                              value: name,
                            ),
                            const Divider(height: 1, indent: 16, endIndent: 16),
                            _profileDetail(
                              icon: Icons.email_outlined,
                              label: isAr ? 'البريد الإلكتروني' : 'Email',
                              value: email.isEmpty
                                  ? (isAr ? 'غير متوفر' : 'Not provided')
                                  : email,
                            ),
                            const Divider(height: 1, indent: 16, endIndent: 16),
                            _profileDetail(
                              icon: Icons.phone_outlined,
                              label: isAr ? 'رقم الهاتف' : 'Phone number',
                              value: phone.isEmpty
                                  ? (isAr ? 'غير متوفر' : 'Not provided')
                                  : phone,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      FilledButton.icon(
                        onPressed: _isSaving
                            ? null
                            : () => _showEditDialog(
                                isAr: isAr,
                                name: name,
                                phone: phone,
                                email: email,
                              ),
                        icon: const Icon(Icons.edit_outlined),
                        label: Text(isAr ? 'تعديل البيانات' : 'Edit details'),
                      ),
                      if (email.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        TextButton.icon(
                          onPressed: _isSaving
                              ? null
                              : () => _resetPassword(isAr),
                          icon: const Icon(Icons.lock_reset_rounded),
                          label: Text(
                            isAr ? 'إعادة تعيين كلمة المرور' : 'Reset password',
                          ),
                        ),
                      ],
                      const SizedBox(height: 18),
                      _buildJoinedFarms(isAr, user),
                    ],
                  );
                },
              ),
      ),
    );
  }

  Widget _profileDetail({
    required IconData icon,
    required String label,
    required String value,
  }) {
    return ListTile(
      leading: Icon(icon, color: Theme.of(context).colorScheme.primary),
      title: Text(
        label,
        style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant),
      ),
      subtitle: Text(
        value,
        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
      ),
    );
  }

  Future<void> _showEditDialog({
    required bool isAr,
    required String name,
    required String phone,
    required String email,
  }) async {
    _nameController.text = name;
    _phoneController.text = phone;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(isAr ? 'تعديل بيانات الحساب' : 'Edit account details'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: _nameController,
                textInputAction: TextInputAction.next,
                decoration: InputDecoration(labelText: isAr ? 'الاسم' : 'Name'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _phoneController,
                keyboardType: TextInputType.phone,
                decoration: InputDecoration(
                  labelText: isAr ? 'رقم الهاتف (اختياري)' : 'Phone (optional)',
                ),
              ),
              const SizedBox(height: 10),
              InputDecorator(
                decoration: InputDecoration(
                  labelText: isAr ? 'البريد الإلكتروني' : 'Email',
                  border: const OutlineInputBorder(),
                ),
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(
                    email.isEmpty
                        ? (isAr ? 'غير متوفر' : 'Not provided')
                        : email,
                  ),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: _isSaving ? null : () => Navigator.pop(dialogContext),
            child: Text(isAr ? 'إلغاء' : 'Cancel'),
          ),
          FilledButton(
            onPressed: _isSaving
                ? null
                : () => _saveProfile(dialogContext, isAr),
            child: _isSaving
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : Text(isAr ? 'حفظ' : 'Save'),
          ),
        ],
      ),
    );
  }

  Future<void> _saveProfile(BuildContext dialogContext, bool isAr) async {
    final user = FirebaseAuth.instance.currentUser;
    final name = _nameController.text.trim();
    if (user == null) return;
    if (name.isEmpty) {
      _showMessage(isAr ? 'يرجى إدخال الاسم.' : 'Please enter a name.');
      return;
    }

    setState(() => _isSaving = true);
    try {
      final phone = _phoneController.text.trim();
      await FirebaseFirestore.instance.collection('users').doc(user.uid).set({
        'name': name,
        'phone': phone,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
      final updated =
          Map<String, dynamic>.from(
              FarmSessionService.currentUserProfile.value ??
                  <String, dynamic>{},
            )
            ..['name'] = name
            ..['phone'] = phone;
      FarmSessionService.currentUserProfile.value = updated;
      if (!mounted || !dialogContext.mounted) return;
      Navigator.pop(dialogContext);
      _showMessage(isAr ? 'تم تحديث بيانات الحساب.' : 'Account updated.');
    } on FirebaseException catch (error) {
      _showMessage(
        isAr
            ? 'تعذر حفظ البيانات: ${error.message ?? error.code}'
            : 'Could not save details: ${error.message ?? error.code}',
      );
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _changePhoto(bool isAr) async {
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
              leading: const Icon(Icons.photo_library_outlined),
              title: Text(isAr ? 'اختيار من المعرض' : 'Choose from gallery'),
              onTap: () => Navigator.pop(sheetContext, ImageSource.gallery),
            ),
          ],
        ),
      ),
    );
    if (!mounted || source == null) return;

    try {
      final picked = await _imagePicker.pickImage(
        source: source,
        imageQuality: 85,
      );
      final user = FirebaseAuth.instance.currentUser;
      if (picked == null || user == null) return;
      setState(() => _isUploadingPhoto = true);
      final url = await const CloudinaryService().uploadImage(
        File(picked.path),
      );
      if (url == null) {
        throw const FormatException('Image upload returned no URL.');
      }
      await FirebaseFirestore.instance.collection('users').doc(user.uid).set({
        'photo_url': url,
      }, SetOptions(merge: true));
      final updated = Map<String, dynamic>.from(
        FarmSessionService.currentUserProfile.value ?? <String, dynamic>{},
      )..['photo_url'] = url;
      FarmSessionService.currentUserProfile.value = updated;
      _showMessage(
        isAr ? 'تم تحديث الصورة الشخصية.' : 'Profile photo updated.',
      );
    } on PlatformException catch (error) {
      _showMessage(
        isAr
            ? 'تعذر اختيار الصورة: ${error.message ?? error.code}'
            : 'Could not select the image: ${error.message ?? error.code}',
      );
    } catch (error) {
      _showMessage(
        isAr
            ? 'تعذر تحديث الصورة: $error'
            : 'Could not update the photo: $error',
      );
    } finally {
      if (mounted) setState(() => _isUploadingPhoto = false);
    }
  }

  Future<void> _resetPassword(bool isAr) async {
    final email = FirebaseAuth.instance.currentUser?.email;
    if (email == null || email.isEmpty || email.endsWith('@terralogic.app')) {
      return;
    }
    try {
      await FirebaseAuth.instance.sendPasswordResetEmail(email: email);
      _showMessage(
        isAr
            ? 'أُرسل رابط إعادة تعيين كلمة المرور.'
            : 'Password reset link sent.',
      );
    } on FirebaseAuthException catch (error) {
      _showMessage(
        isAr
            ? 'تعذر إرسال الرابط: ${error.message ?? error.code}'
            : 'Could not send the link: ${error.message ?? error.code}',
      );
    }
  }

  Widget _buildJoinedFarms(bool isAr, User user) {
    final stream = FirebaseFirestore.instance
        .collection('farm_members')
        .where('user_uid', isEqualTo: user.uid)
        .snapshots();
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: stream,
      builder: (context, snapshot) {
        final farmsByCode =
            <String, QueryDocumentSnapshot<Map<String, dynamic>>>{};
        for (final membership in snapshot.data?.docs ?? []) {
          final code = membership.data()['farm_code']?.toString().trim() ?? '';
          if (code.isNotEmpty) farmsByCode.putIfAbsent(code, () => membership);
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              isAr ? 'المزارع المنضم إليها' : 'Joined farms',
              style: const TextStyle(
                color: Color(0xFF1B5E20),
                fontSize: 16,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 8),
            if (snapshot.hasError)
              Text(
                isAr ? 'تعذر تحميل المزارع.' : 'Could not load farms.',
                style: TextStyle(color: Colors.red.shade700),
              )
            else if (snapshot.connectionState == ConnectionState.waiting)
              const Center(
                child: Padding(
                  padding: EdgeInsets.all(14),
                  child: CircularProgressIndicator(),
                ),
              )
            else if (farmsByCode.isEmpty)
              Text(
                isAr ? 'لا توجد مزارع مرتبطة.' : 'No joined farms.',
                style: TextStyle(color: Colors.blueGrey.shade600),
              )
            else
              ...farmsByCode.values.map(
                (membership) => _buildFarmTile(isAr, user, membership),
              ),
          ],
        );
      },
    );
  }

  Widget _buildFarmTile(
    bool isAr,
    User user,
    QueryDocumentSnapshot<Map<String, dynamic>> membership,
  ) {
    final membershipData = membership.data();
    final farmCode = membershipData['farm_code']?.toString() ?? '';
    final isCurrent = FarmSessionService.currentFarmCode.trim() == farmCode;
    return FutureBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      future: FirebaseFirestore.instance
          .collection('farms')
          .doc(farmCode)
          .get(),
      builder: (context, snapshot) {
        final farmData = snapshot.data?.data();
        final farmName =
            farmData?['farm_name']?.toString() ??
            membershipData['farm_name']?.toString() ??
            farmCode;
        final role = membershipData['role']?.toString() ?? 'worker';
        final workerFuture = _joinedWorkerFutures.putIfAbsent(
          '${farmCode}_${user.uid}',
          () => _loadJoinedFarmWorker(farmCode, user.uid),
        );
        return Card(
          margin: const EdgeInsets.symmetric(vertical: 4),
          child: ListTile(
            dense: true,
            leading: const Icon(
              Icons.agriculture_outlined,
              color: Color(0xFF1B5E20),
            ),
            title: Text(farmName, maxLines: 1, overflow: TextOverflow.ellipsis),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$farmCode · ${_localizedRole(role, isAr)}'
                  '${isCurrent ? (isAr ? ' · الحالية' : ' · Current') : ''}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                FutureBuilder<Map<String, dynamic>?>(
                  future: workerFuture,
                  builder: (context, workerSnapshot) {
                    if (workerSnapshot.hasError) {
                      return Text(
                        isAr
                            ? 'تعذر تحميل تفاصيل الراتب'
                            : 'Could not load salary details',
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                          fontSize: 12,
                        ),
                      );
                    }
                    if (!workerSnapshot.hasData &&
                        workerSnapshot.connectionState ==
                            ConnectionState.waiting) {
                      return Text(
                        isAr ? 'جارٍ تحميل الراتب...' : 'Loading salary...',
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                          fontSize: 12,
                        ),
                      );
                    }

                    final compensation = _farmCompensationData(
                      membershipData,
                      workerSnapshot.data,
                    );
                    return Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 4,
                      children: [
                        Text(
                          _farmSalarySummary(compensation, isAr),
                          style: TextStyle(
                            color: Theme.of(
                              context,
                            ).colorScheme.onSurfaceVariant,
                            fontSize: 12,
                          ),
                        ),
                        TextButton(
                          onPressed: () => _showFarmDetails(
                            isAr: isAr,
                            farmName: farmName,
                            farmCode: farmCode,
                            role: role,
                            compensation: compensation,
                          ),
                          style: TextButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            minimumSize: const Size(0, 30),
                          ),
                          child: Text(isAr ? 'تفاصيل' : 'Details'),
                        ),
                      ],
                    );
                  },
                ),
              ],
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (!isCurrent)
                  IconButton(
                    tooltip: isAr ? 'اختيار' : 'Select',
                    onPressed: () =>
                        _selectFarm(user, farmCode, farmName, role, isAr),
                    icon: const Icon(Icons.check_circle_outline_rounded),
                  ),
                PopupMenuButton<String>(
                  tooltip: isAr ? 'المزيد' : 'More',
                  onSelected: (value) {
                    if (value == 'withdraw') {
                      _confirmWithdrawFarm(farmCode, farmName, isAr);
                    }
                  },
                  itemBuilder: (context) => [
                    PopupMenuItem<String>(
                      value: 'withdraw',
                      child: Text(
                        isAr ? 'الانسحاب من المزرعة' : 'Withdraw from farm',
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<Map<String, dynamic>?> _loadJoinedFarmWorker(
    String farmCode,
    String uid,
  ) async {
    final workers = FirebaseFirestore.instance.collection('workers');
    final snapshots = await Future.wait([
      workers
          .where('farm_code', isEqualTo: farmCode)
          .where('uid', isEqualTo: uid)
          .get(),
      workers
          .where('farm_code', isEqualTo: farmCode)
          .where('user_id', isEqualTo: uid)
          .get(),
    ]);
    final documents = <String, QueryDocumentSnapshot<Map<String, dynamic>>>{};
    for (final snapshot in snapshots) {
      for (final document in snapshot.docs) {
        documents[document.id] = document;
      }
    }

    final matchingWorkers = documents.values.toList()
      ..sort((left, right) {
        final leftHasSalary = left.data()['salary'] != null;
        final rightHasSalary = right.data()['salary'] != null;
        return (rightHasSalary ? 1 : 0) - (leftHasSalary ? 1 : 0);
      });
    return matchingWorkers.isEmpty ? null : matchingWorkers.first.data();
  }

  Map<String, dynamic> _farmCompensationData(
    Map<String, dynamic> membership,
    Map<String, dynamic>? worker,
  ) {
    final compensation = {...membership, ...?worker};
    final workerSalary = _parseSalary(worker?['salary']);
    final membershipSalary = _parseSalary(membership['salary']);
    if ((workerSalary == null || workerSalary <= 0) &&
        membershipSalary != null &&
        membershipSalary > 0) {
      compensation['salary'] = membership['salary'];
    }

    for (final field in [
      'salaryType',
      'work_details',
      'workDetails',
      'salary_notes',
      'salaryNotes',
      'notes',
    ]) {
      final workerValue = worker?[field]?.toString().trim() ?? '';
      final memberValue = membership[field]?.toString().trim() ?? '';
      if (workerValue.isEmpty && memberValue.isNotEmpty) {
        compensation[field] = membership[field];
      }
    }
    return compensation;
  }

  double? _parseSalary(dynamic value) {
    if (value is num) return value.toDouble();
    return double.tryParse(value?.toString().trim() ?? '');
  }

  String _farmSalarySummary(Map<String, dynamic> compensation, bool isAr) {
    final rawSalary = compensation['salary'];
    final salary = _parseSalary(rawSalary);
    if (salary == null || salary <= 0) {
      return isAr ? 'لم يُحدد الراتب بعد' : 'Salary not set yet';
    }

    final salaryValue = salary == salary.roundToDouble()
        ? salary.toStringAsFixed(0)
        : salary.toStringAsFixed(2);
    final rawType = compensation['salaryType']?.toString().trim() ?? '';
    final normalizedType = rawType.toLowerCase();
    final salaryType = switch (normalizedType) {
      'daily' || 'يومي' => isAr ? 'يومي' : 'Daily',
      'monthly' || 'شهري' => isAr ? 'شهري' : 'Monthly',
      _ => rawType.isEmpty ? (isAr ? 'غير محدد' : 'Unspecified') : rawType,
    };
    return isAr
        ? 'الراتب: $salaryValue د.أ · $salaryType'
        : 'Salary: $salaryValue JD · $salaryType';
  }

  String _farmWorkNotes(Map<String, dynamic> compensation) {
    for (final key in [
      'work_details',
      'workDetails',
      'salary_notes',
      'salaryNotes',
      'notes',
    ]) {
      final value = compensation[key]?.toString().trim() ?? '';
      if (value.isNotEmpty) return value;
    }
    return '';
  }

  void _showFarmDetails({
    required bool isAr,
    required String farmName,
    required String farmCode,
    required String role,
    required Map<String, dynamic> compensation,
  }) {
    final notes = _farmWorkNotes(compensation);
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: TerraTheme.surfaceColor(context),
      builder: (sheetContext) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                isAr ? 'تفاصيل المزرعة' : 'Farm details',
                style: Theme.of(sheetContext).textTheme.titleLarge,
              ),
              const SizedBox(height: 4),
              Text(
                '$farmName · $farmCode · ${_localizedRole(role, isAr)}',
                style: TextStyle(
                  color: Theme.of(sheetContext).colorScheme.onSurfaceVariant,
                ),
              ),
              const Divider(height: 24),
              Text(
                _farmSalarySummary(compensation, isAr),
                style: TextStyle(
                  color: Theme.of(sheetContext).colorScheme.onSurface,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                isAr
                    ? 'تفاصيل العمل وملاحظات المالك/المدير'
                    : 'Work details and owner/manager notes',
                style: TextStyle(
                  color: Theme.of(sheetContext).colorScheme.onSurfaceVariant,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                notes.isEmpty
                    ? (isAr
                          ? 'لا توجد تفاصيل إضافية مسجلة.'
                          : 'No additional details have been recorded.')
                    : notes,
                style: TextStyle(
                  color: Theme.of(sheetContext).colorScheme.onSurface,
                  height: 1.45,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _localizedRole(String role, bool isAr) {
    switch (role.toLowerCase()) {
      case 'owner':
        return isAr ? 'مالك' : 'Owner';
      case 'manager':
      case 'admin':
        return isAr ? 'مدير' : 'Manager';
      default:
        return isAr ? 'عامل' : 'Worker';
    }
  }

  Future<void> _selectFarm(
    User user,
    String farmCode,
    String farmName,
    String role,
    bool isAr,
  ) async {
    try {
      await FirebaseFirestore.instance.collection('users').doc(user.uid).set({
        'farm_code': farmCode,
        'farm_name': farmName,
        'role': role,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
      final updated =
          Map<String, dynamic>.from(
              FarmSessionService.currentUserProfile.value ??
                  <String, dynamic>{},
            )
            ..['farm_code'] = farmCode
            ..['farm_name'] = farmName
            ..['role'] = role;
      FarmSessionService.currentUserProfile.value = updated;
      if (mounted) Navigator.pop(context);
    } on FirebaseException catch (error) {
      _showMessage(
        error.message ??
            (isAr ? 'تعذر اختيار المزرعة.' : 'Could not select the farm.'),
      );
    }
  }

  Future<void> _confirmWithdrawFarm(
    String farmCode,
    String farmName,
    bool isAr,
  ) async {
    final shouldLeave = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(isAr ? 'الانسحاب من المزرعة' : 'Withdraw from farm'),
        content: Text(
          isAr
              ? 'هل تريد الانسحاب من «$farmName»؟ سيُحذف سجل عضويتك وإدخالك من فريق هذه المزرعة، مع بقاء حسابك الشخصي كما هو.'
              : 'Withdraw from "$farmName"? Your membership and staff entry for this farm will be removed; your personal account will remain.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(isAr ? 'إلغاء' : 'Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(isAr ? 'انسحاب' : 'Withdraw'),
          ),
        ],
      ),
    );
    if (shouldLeave != true || !mounted) return;
    try {
      await FarmSessionService.withdrawFromFarm(farmCode);
      if (mounted) {
        _showMessage(isAr ? 'تم الانسحاب من المزرعة.' : 'You left the farm.');
      }
    } on FirebaseException catch (error) {
      _showMessage(
        error.message ??
            (isAr ? 'تعذر الانسحاب من المزرعة.' : 'Could not leave the farm.'),
      );
    } catch (_) {
      _showMessage(
        isAr ? 'تعذر الانسحاب من المزرعة.' : 'Could not leave the farm.',
      );
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }
}
