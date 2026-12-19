import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:terralogic/core/farm_session_service.dart';
import 'package:terralogic/core/terra_theme.dart';

class FarmSettingsScreen extends StatefulWidget {
  const FarmSettingsScreen({super.key, this.isArabic = true});

  final bool isArabic;

  @override
  State<FarmSettingsScreen> createState() => _FarmSettingsScreenState();
}

class _FarmSettingsScreenState extends State<FarmSettingsScreen> {
  bool _allowFinancials = false;
  bool _allowCropEdit = true;
  bool _allowDelete = false;
  bool _allowDiagnosis = true;
  bool _autoApprove = true;
  bool _isSaving = false;
  final Map<String, Set<String>> _allowedUserIds = {
    'allow_worker_financials': <String>{},
    'allow_worker_crop_edit': <String>{},
    'allow_worker_delete': <String>{},
    'allow_worker_diagnosis': <String>{},
  };

  @override
  void initState() {
    super.initState();
    _allowFinancials = FarmSessionService.allowWorkerFinancials.value;
    _allowCropEdit = FarmSessionService.allowWorkerCropEdit.value;
    _allowDelete = FarmSessionService.allowWorkerDelete.value;
    _allowDiagnosis = FarmSessionService.allowWorkerDiagnosis.value;
    _autoApprove = FarmSessionService.autoApproveWorkers.value;
    final farmData = FarmSessionService.currentFarmData.value ?? {};
    for (final permission in _allowedUserIds.keys) {
      final values = farmData['${permission}_uids'];
      if (values is Iterable) {
        _allowedUserIds[permission] = values
            .map((value) => value.toString())
            .where((uid) => uid.isNotEmpty)
            .toSet();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isAr = widget.isArabic;
    final canManage =
        FirebaseAuth.instance.currentUser != null &&
        FarmSessionService.canManageFarmSettings;
    if (!canManage) return _buildAccessDenied(isAr);

    final canDelete = FarmSessionService.canDeleteCurrentFarm;
    final farmData = FarmSessionService.currentFarmData.value ?? {};
    final farmCode = FarmSessionService.currentFarmCode.trim();
    final farmName =
        farmData['farm_name']?.toString() ??
        FarmSessionService.currentUserProfile.value?['farm_name']?.toString() ??
        farmCode;
    final managerCode =
        farmData['manager_code']?.toString() ??
        farmData['admin_key']?.toString() ??
        '-';
    final workerCode = farmData['worker_code']?.toString() ?? '-';

    return Directionality(
      textDirection: isAr ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        backgroundColor: TerraTheme.pageBackground(context),
        appBar: AppBar(
          title: Text(
            isAr ? 'إعدادات المزرعة' : 'Farm settings',
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17),
          ),
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 30),
          children: [
            _sectionCard(
              isAr: isAr,
              icon: Icons.key_rounded,
              title: isAr ? 'أكواد المزرعة' : 'Farm codes',
              subtitle: isAr
                  ? 'شارك كل رمز مع الدور المناسب فقط.'
                  : 'Share each code only with the intended role.',
              children: [
                _codeRow(
                  label: isAr ? 'كود العمال' : 'Worker code',
                  value: workerCode == '-' ? farmCode : workerCode,
                  color: Colors.teal.shade800,
                  isAr: isAr,
                ),
                const SizedBox(height: 8),
                _codeRow(
                  label: isAr ? 'كود المدير' : 'Manager code',
                  value: managerCode,
                  color: Colors.orange.shade800,
                  isAr: isAr,
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: _isSaving
                        ? null
                        : () => _editFarmCodes(
                            isAr: isAr,
                            workerCode: workerCode == '-'
                                ? farmCode
                                : workerCode,
                            managerCode: managerCode,
                          ),
                    icon: const Icon(Icons.edit_outlined, size: 18),
                    label: Text(isAr ? 'تعديل الأكواد' : 'Edit codes'),
                  ),
                ),
                if (farmData['createdAt'] != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    isAr
                        ? 'تاريخ الإنشاء: ${_formatTimestamp(farmData['createdAt'])}'
                        : 'Created: ${_formatTimestamp(farmData['createdAt'])}',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                      fontSize: 12,
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 14),
            _sectionCard(
              isAr: isAr,
              icon: Icons.tune_rounded,
              title: isAr ? 'صلاحيات العمال' : 'Worker permissions',
              subtitle: isAr
                  ? 'فعّل الصلاحيات وحدد الأشخاص المسموح لهم عند الحاجة.'
                  : 'Enable access and choose specific people when needed.',
              children: [
                _permissionSwitch(
                  isAr: isAr,
                  title: isAr ? 'عرض البيانات المالية' : 'View financial data',
                  subtitle: isAr
                      ? 'السماح للعمال بالاطلاع على التكاليف والمبيعات.'
                      : 'Allow workers to view costs and sales.',
                  icon: Icons.account_balance_wallet_outlined,
                  value: _allowFinancials,
                  onManagePeople: () =>
                      _managePermissionPeople(isAr, 'allow_worker_financials'),
                  selectedPeopleCount:
                      _allowedUserIds['allow_worker_financials']!.length,
                  onChanged: (value) =>
                      setState(() => _allowFinancials = value),
                ),
                _permissionSwitch(
                  isAr: isAr,
                  title: isAr ? 'تعديل بيانات المحاصيل' : 'Edit crop details',
                  subtitle: isAr
                      ? 'السماح بتعديل البيانات غير المالية للمحاصيل.'
                      : 'Allow edits to non-financial crop details.',
                  icon: Icons.edit_note_rounded,
                  value: _allowCropEdit,
                  onManagePeople: () =>
                      _managePermissionPeople(isAr, 'allow_worker_crop_edit'),
                  selectedPeopleCount:
                      _allowedUserIds['allow_worker_crop_edit']!.length,
                  onChanged: (value) => setState(() => _allowCropEdit = value),
                ),
                _permissionSwitch(
                  isAr: isAr,
                  title: isAr ? 'حذف بيانات المحاصيل' : 'Delete crop data',
                  subtitle: isAr
                      ? 'السماح للعمال بحذف سجلات المحاصيل.'
                      : 'Allow workers to delete crop records.',
                  icon: Icons.delete_outline_rounded,
                  value: _allowDelete,
                  onManagePeople: () =>
                      _managePermissionPeople(isAr, 'allow_worker_delete'),
                  selectedPeopleCount:
                      _allowedUserIds['allow_worker_delete']!.length,
                  onChanged: (value) => setState(() => _allowDelete = value),
                  isDanger: true,
                ),
                _permissionSwitch(
                  isAr: isAr,
                  title: isAr ? 'طبيب النبات الذكي' : 'AI plant doctor',
                  subtitle: isAr
                      ? 'السماح للعمال باستخدام تشخيص الأمراض.'
                      : 'Allow workers to use plant disease diagnosis.',
                  icon: Icons.spa_outlined,
                  value: _allowDiagnosis,
                  onManagePeople: () =>
                      _managePermissionPeople(isAr, 'allow_worker_diagnosis'),
                  selectedPeopleCount:
                      _allowedUserIds['allow_worker_diagnosis']!.length,
                  onChanged: (value) => setState(() => _allowDiagnosis = value),
                ),
                _permissionSwitch(
                  isAr: isAr,
                  title: isAr ? 'قبول العمال تلقائياً' : 'Auto-approve workers',
                  subtitle: isAr
                      ? 'إضافة المنضمين الجدد دون موافقة يدوية.'
                      : 'Allow new members to join without manual approval.',
                  icon: Icons.how_to_reg_outlined,
                  value: _autoApprove,
                  onChanged: (value) => setState(() => _autoApprove = value),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  height: 46,
                  child: FilledButton.icon(
                    onPressed: _isSaving ? null : () => _savePermissions(isAr),
                    icon: _isSaving
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              color: Colors.white,
                              strokeWidth: 2,
                            ),
                          )
                        : const Icon(Icons.save_rounded, size: 18),
                    label: Text(isAr ? 'حفظ الصلاحيات' : 'Save permissions'),
                  ),
                ),
              ],
            ),
            if (canDelete) ...[
              const SizedBox(height: 18),
              _buildDeleteFarmSection(isAr, farmName, farmCode),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildAccessDenied(bool isAr) {
    return Directionality(
      textDirection: isAr ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        appBar: AppBar(title: Text(isAr ? 'إعدادات المزرعة' : 'Farm settings')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.lock_outline_rounded,
                  size: 42,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
                const SizedBox(height: 12),
                Text(
                  isAr
                      ? 'هذه الصفحة متاحة لمالك المزرعة والمدير فقط.'
                      : 'Only the farm owner and manager can access these settings.',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 14),
                TextButton(
                  onPressed: () => Navigator.maybePop(context),
                  child: Text(isAr ? 'رجوع' : 'Go back'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _editFarmCodes({
    required bool isAr,
    required String workerCode,
    required String managerCode,
  }) async {
    final workerController = TextEditingController(text: workerCode);
    final managerController = TextEditingController(text: managerCode);
    try {
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(isAr ? 'تعديل أكواد المزرعة' : 'Edit farm codes'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: workerController,
                  textCapitalization: TextCapitalization.characters,
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp('[A-Za-z0-9-]')),
                  ],
                  decoration: InputDecoration(
                    labelText: isAr ? 'كود العمال' : 'Worker code',
                    hintText: 'FARM-XXXX',
                    helperText: isAr
                        ? 'الصيغة: FARM- متبوعة بأربعة أحرف أو أرقام'
                        : 'Format: FARM- followed by four letters or digits',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: managerController,
                  textCapitalization: TextCapitalization.characters,
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp('[A-Za-z0-9-]')),
                  ],
                  decoration: InputDecoration(
                    labelText: isAr ? 'كود المدراء' : 'Manager code',
                    hintText: 'ADM-XXXX',
                    helperText: isAr
                        ? 'الصيغة: ADM- متبوعة بأربعة أحرف أو أرقام'
                        : 'Format: ADM- followed by four letters or digits',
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
                  : () => _saveFarmCodes(
                      dialogContext: dialogContext,
                      workerCode: workerController.text,
                      managerCode: managerController.text,
                      isAr: isAr,
                    ),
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
    } finally {
      workerController.dispose();
      managerController.dispose();
    }
  }

  Future<void> _saveFarmCodes({
    required BuildContext dialogContext,
    required String workerCode,
    required String managerCode,
    required bool isAr,
  }) async {
    if (!FarmSessionService.canManageFarmSettings) {
      _showMessage(
        isAr
            ? 'ليست لديك صلاحية تعديل الأكواد.'
            : 'You cannot edit farm codes.',
      );
      return;
    }

    setState(() => _isSaving = true);
    try {
      await FarmSessionService.updateFarmCodes(
        workerCode: workerCode,
        managerCode: managerCode,
      );
      if (!mounted) return;
      if (dialogContext.mounted) Navigator.pop(dialogContext);
      setState(() {});
      _showMessage(isAr ? 'تم تحديث الأكواد.' : 'Farm codes updated.');
    } on FormatException {
      _showMessage(
        isAr
            ? 'تحقق من صيغة الأكواد، ويجب أن يكون كل كود مختلفاً.'
            : 'Check the code formats and ensure they are different.',
      );
    } on StateError catch (error) {
      final isTaken = error.message.toString().contains('already in use');
      _showMessage(
        isTaken
            ? (isAr
                  ? 'هذا الكود مستخدم بالفعل.'
                  : 'That code is already in use.')
            : (isAr
                  ? 'ليست لديك صلاحية تعديل الأكواد.'
                  : 'You cannot edit farm codes.'),
      );
    } catch (error) {
      _showMessage(
        isAr
            ? 'تعذر تحديث الأكواد: $error'
            : 'Could not update farm codes: $error',
      );
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _savePermissions(bool isAr) async {
    if (!FarmSessionService.canManageFarmSettings) {
      _showMessage(
        isAr
            ? 'ليست لديك صلاحية تعديل الإعدادات.'
            : 'You cannot edit these settings.',
      );
      return;
    }

    setState(() => _isSaving = true);
    try {
      await FarmSessionService.updateFarmPermissions(
        allowFinancials: _allowFinancials,
        allowCropEdit: _allowCropEdit,
        allowDelete: _allowDelete,
        allowDiagnosis: _allowDiagnosis,
        autoApprove: _autoApprove,
        allowedUserIdsByPermission: _allowedUserIds,
      );
      _showMessage(isAr ? 'تم حفظ الصلاحيات.' : 'Permissions saved.');
    } catch (error) {
      _showMessage(
        isAr
            ? 'تعذر حفظ الصلاحيات: $error'
            : 'Could not save permissions: $error',
      );
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Widget _buildDeleteFarmSection(bool isAr, String farmName, String farmCode) {
    return Card(
      color: TerraTheme.isDark(context)
          ? TerraTheme.darkRaisedSurface
          : const Color(0xFFFFF8F6),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: Colors.red.shade200),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              isAr ? 'منطقة الخطر' : 'Danger zone',
              style: TextStyle(
                color: Colors.red.shade800,
                fontWeight: FontWeight.w800,
                fontSize: 15,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              isAr
                  ? 'حذف المزرعة يزيل ملفها وأكوادها وروابط العضوية وسجلات الفريق. بيانات المحاصيل والمهام والتشخيص تبقى محفوظة خارج ملف المزرعة.'
                  : 'Deleting removes the farm profile, access codes, memberships, and staff records. Crop, task, and diagnosis records remain stored separately.',
              style: TextStyle(
                color: Colors.red.shade900,
                fontSize: 12,
                height: 1.45,
              ),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: _isSaving
                  ? null
                  : () => _confirmDeleteFarm(isAr, farmName, farmCode),
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.red.shade800,
                side: BorderSide(color: Colors.red.shade400),
              ),
              icon: const Icon(Icons.delete_forever_outlined),
              label: Text(isAr ? 'حذف المزرعة' : 'Delete farm'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmDeleteFarm(
    bool isAr,
    String farmName,
    String farmCode,
  ) async {
    if (!FarmSessionService.canDeleteCurrentFarm) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(isAr ? 'تأكيد حذف المزرعة' : 'Confirm farm deletion'),
        content: Text(
          isAr
              ? 'هل أنت متأكد من حذف «$farmName» ($farmCode)؟ لا يمكن التراجع عن حذف ملف المزرعة وروابط الفريق.'
              : 'Permanently delete "$farmName" ($farmCode)? This removes the farm profile and team links and cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(isAr ? 'إلغاء' : 'Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red.shade700),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(isAr ? 'تأكيد الحذف' : 'Delete farm'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _isSaving = true);
    try {
      await FarmSessionService.deleteCurrentFarm();
      if (mounted) Navigator.of(context).popUntil((route) => route.isFirst);
    } catch (error) {
      _showMessage(
        isAr ? 'تعذر حذف المزرعة: $error' : 'Could not delete the farm: $error',
      );
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Widget _sectionCard({
    required bool isAr,
    required IconData icon,
    required String title,
    required String subtitle,
    required List<Widget> children,
  }) {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: TerraTheme.borderColor(context)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(
                  icon,
                  color: Theme.of(context).colorScheme.primary,
                  size: 22,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    title,
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              subtitle,
              style: TextStyle(
                fontSize: 11.5,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            const Divider(height: 20),
            ...children,
          ],
        ),
      ),
    );
  }

  Widget _permissionSwitch({
    required bool isAr,
    required String title,
    required String subtitle,
    required IconData icon,
    required bool value,
    required ValueChanged<bool> onChanged,
    VoidCallback? onManagePeople,
    int selectedPeopleCount = 0,
    bool isDanger = false,
  }) {
    final color = isDanger
        ? Colors.red.shade700
        : Theme.of(context).colorScheme.primary;
    return Row(
      children: [
        Expanded(
          child: SwitchListTile(
            contentPadding: EdgeInsets.zero,
            activeThumbColor: color,
            secondary: Icon(icon, color: color),
            title: Text(
              title,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ),
            subtitle: Text(
              subtitle,
              style: TextStyle(
                fontSize: 11,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            value: value,
            onChanged: _isSaving ? null : onChanged,
          ),
        ),
        if (onManagePeople != null)
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                tooltip: selectedPeopleCount == 0
                    ? (isAr ? 'تحديد أشخاص' : 'Select specific people')
                    : (isAr
                          ? 'تم تحديد $selectedPeopleCount'
                          : '$selectedPeopleCount selected'),
                onPressed: _isSaving ? null : onManagePeople,
                icon: Icon(
                  Icons.groups_2_outlined,
                  color: selectedPeopleCount == 0
                      ? Theme.of(context).colorScheme.onSurfaceVariant
                      : color,
                ),
              ),
              if (selectedPeopleCount > 0)
                Text(
                  '$selectedPeopleCount',
                  style: TextStyle(
                    color: color,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                  ),
                ),
            ],
          ),
      ],
    );
  }

  Future<void> _managePermissionPeople(bool isAr, String permissionKey) async {
    if (!FarmSessionService.canManageFarmSettings) {
      _showMessage(
        isAr
            ? 'ليست لديك صلاحية تعديل الصلاحيات.'
            : 'You cannot edit farm permissions.',
      );
      return;
    }

    try {
      final members = await FarmSessionService.loadFarmPermissionMembers();
      if (!mounted) return;
      var selected = Set<String>.from(
        _allowedUserIds[permissionKey] ?? const <String>{},
      );
      final result = await showDialog<Set<String>>(
        context: context,
        builder: (dialogContext) => StatefulBuilder(
          builder: (context, setDialogState) => AlertDialog(
            title: Text(isAr ? 'الأشخاص المسموح لهم' : 'People allowed'),
            content: SizedBox(
              width: 420,
              height: 360,
              child: Column(
                children: [
                  Text(
                    isAr
                        ? 'اترك القائمة فارغة للسماح لجميع العمال عند تفعيل الصلاحية.'
                        : 'Leave the list empty to allow all workers when this permission is enabled.',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: members.isEmpty
                        ? Center(
                            child: Text(
                              isAr
                                  ? 'لا يوجد أعضاء في هذه المزرعة.'
                                  : 'No members in this farm.',
                            ),
                          )
                        : ListView.builder(
                            itemCount: members.length,
                            itemBuilder: (context, index) {
                              final member = members[index];
                              final uid = member['uid']?.toString() ?? '';
                              if (uid.isEmpty) return const SizedBox.shrink();
                              final name =
                                  member['name']
                                          ?.toString()
                                          .trim()
                                          .isNotEmpty ==
                                      true
                                  ? member['name'].toString()
                                  : uid;
                              return CheckboxListTile(
                                dense: true,
                                value: selected.contains(uid),
                                title: Text(
                                  name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                subtitle: Text(
                                  _localizedRole(
                                    member['role']?.toString() ?? 'worker',
                                    isAr,
                                  ),
                                ),
                                onChanged: (checked) {
                                  setDialogState(() {
                                    if (checked == true) {
                                      selected.add(uid);
                                    } else {
                                      selected.remove(uid);
                                    }
                                  });
                                },
                              );
                            },
                          ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: Text(isAr ? 'إلغاء' : 'Cancel'),
              ),
              FilledButton(
                onPressed: () =>
                    Navigator.pop(dialogContext, Set<String>.from(selected)),
                child: Text(isAr ? 'حفظ' : 'Save'),
              ),
            ],
          ),
        ),
      );
      if (result == null || !mounted) return;

      setState(() => _isSaving = true);
      await FarmSessionService.updatePermissionAllowedUsers(
        permissionKey: permissionKey,
        userIds: result,
      );
      if (!mounted) return;
      setState(() => _allowedUserIds[permissionKey] = result);
      _showMessage(
        isAr ? 'تم حفظ الأشخاص المسموح لهم.' : 'Allowed people saved.',
      );
    } catch (error) {
      _showMessage(
        isAr
            ? 'تعذر تحديث الأشخاص المسموح لهم: $error'
            : 'Could not update allowed people: $error',
      );
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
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

  Widget _codeRow({
    required String label,
    required String value,
    required Color color,
    required bool isAr,
    bool showCopy = true,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: color.withAlpha(15),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withAlpha(50)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 11,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: color,
                    letterSpacing: 0.8,
                  ),
                ),
              ],
            ),
          ),
          if (showCopy)
            IconButton(
              icon: Icon(Icons.copy_rounded, size: 18, color: color),
              onPressed: () => _copyToClipboard(value, label, isAr),
            ),
        ],
      ),
    );
  }

  Future<void> _copyToClipboard(String text, String label, bool isAr) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    _showMessage(
      isAr ? 'تم نسخ $label إلى الحافظة.' : '$label copied to clipboard.',
    );
  }

  String _formatTimestamp(dynamic timestamp) {
    if (timestamp is Timestamp) {
      final date = timestamp.toDate();
      return '${date.year}/${date.month.toString().padLeft(2, '0')}/${date.day.toString().padLeft(2, '0')}';
    }
    return '-';
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }
}
