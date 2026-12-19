import 'dart:async';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:terralogic/core/phone_number.dart';

Set<String> farmTeamIdentityKeys(Map<String, dynamic> data) {
  final keys = <String>{};
  for (final field in ['uid', 'user_id', 'user_uid']) {
    final uid = data[field]?.toString().trim() ?? '';
    if (uid.isNotEmpty) keys.add('uid:$uid');
  }

  final email = data['email']?.toString().trim().toLowerCase() ?? '';
  if (email.isNotEmpty) keys.add('email:$email');

  final phone = normalizeJordanPhoneNumber(data['phone']?.toString() ?? '');
  if (phone.isNotEmpty) keys.add('phone:$phone');
  return keys;
}

bool canManageFarmSettingsFor(String? role, String farmCode) {
  final normalizedRole = role?.trim().toLowerCase();
  return farmCode.trim().isNotEmpty &&
      (normalizedRole == 'owner' || normalizedRole == 'manager');
}

bool canDeleteFarmFor(String? role, String farmCode) =>
    farmCode.trim().isNotEmpty && role?.trim().toLowerCase() == 'owner';

String normalizeFarmAccessCode(String value) => value.trim().toUpperCase();

bool isValidWorkerAccessCode(String value) =>
    RegExp(r'^FARM-[A-Z0-9]{4}$').hasMatch(normalizeFarmAccessCode(value));

bool isValidManagerAccessCode(String value) =>
    RegExp(r'^ADM-[A-Z0-9]{4}$').hasMatch(normalizeFarmAccessCode(value));

bool canAccessFarmPermission({
  required String? role,
  required String? uid,
  required bool enabled,
  required Iterable<String> allowedUserIds,
}) {
  final normalizedRole = role?.trim().toLowerCase();
  if (normalizedRole == 'owner' ||
      normalizedRole == 'manager' ||
      normalizedRole == 'admin') {
    return true;
  }
  if (normalizedRole != 'worker' || !enabled) return false;
  final allowed = allowedUserIds
      .where((value) => value.trim().isNotEmpty)
      .toSet();
  return allowed.isEmpty || (uid != null && allowed.contains(uid));
}

List<T> deduplicateFarmTeamRecords<T>(
  Iterable<T> records,
  Map<String, dynamic> Function(T record) dataFor,
) {
  final result = <T>[];
  final seenKeys = <String>{};
  for (final record in records) {
    final keys = farmTeamIdentityKeys(dataFor(record));
    if (keys.any(seenKeys.contains)) continue;
    seenKeys.addAll(keys);
    result.add(record);
  }
  return result;
}

Map<String, dynamic> buildFarmMemberWorkerData({
  required String farmCode,
  required String uid,
  required String role,
  required Map<String, dynamic> profile,
  required Map<String, dynamic> existing,
}) {
  final profileName = profile['name']?.toString().trim() ?? '';
  final existingName = existing['name']?.toString().trim() ?? '';
  final profilePhone = profile['phone']?.toString() ?? '';
  final existingPhone = existing['phone']?.toString() ?? '';
  final normalizedPhone = normalizeJordanPhoneNumber(
    profilePhone.isNotEmpty ? profilePhone : existingPhone,
  );
  final profileEmail = profile['email']?.toString().trim().toLowerCase() ?? '';
  final existingEmail =
      existing['email']?.toString().trim().toLowerCase() ?? '';
  final existingRole = existing['role']?.toString().trim() ?? '';
  final preserveEditedRole =
      existing['member_role'] != null &&
      ![
        'owner',
        'manager',
        'admin',
        'worker',
      ].contains(existingRole.toLowerCase());
  final createdAt = existing['createdAt'] ?? profile['createdAt'];

  return {
    'uid': uid,
    'user_id': uid,
    'farm_code': farmCode,
    'name': profileName.isNotEmpty
        ? profileName
        : existingName.isNotEmpty
        ? existingName
        : uid,
    'role': preserveEditedRole
        ? existingRole
        : role.isNotEmpty
        ? role
        : existingRole.isNotEmpty
        ? existingRole
        : 'worker',
    'member_role': role,
    'phone': normalizedPhone,
    'email': profileEmail.isNotEmpty ? profileEmail : existingEmail,
    'photo_url': profile['photo_url']?.toString().trim() ?? '',
    'status': existing['status'] ?? profile['status'] ?? 'active',
    'salary': existing['salary'] ?? profile['salary'] ?? 0.0,
    if (createdAt != null) 'createdAt': createdAt,
  };
}

/// إدارة جلسة وصلاحيات المزرعة والمستخدم الحالي بشكل تفاعلي مركزي
class FarmSessionService {
  static final FarmSessionService _instance = FarmSessionService._internal();
  factory FarmSessionService() => _instance;
  FarmSessionService._internal();

  // بيانات المستخدم الحالي
  static final ValueNotifier<Map<String, dynamic>?> currentUserProfile =
      ValueNotifier(null);

  // بيانات المزرعة الحالية
  static final ValueNotifier<Map<String, dynamic>?> currentFarmData =
      ValueNotifier(null);

  // حالة الصلاحيات التفاعلية
  static final ValueNotifier<bool> allowWorkerFinancials = ValueNotifier(false);
  static final ValueNotifier<bool> allowWorkerCropEdit = ValueNotifier(true);
  static final ValueNotifier<bool> allowWorkerDelete = ValueNotifier(false);
  static final ValueNotifier<bool> allowWorkerDiagnosis = ValueNotifier(true);
  static final ValueNotifier<bool> autoApproveWorkers = ValueNotifier(true);

  static StreamSubscription? _userSub;
  static StreamSubscription? _farmSub;

  static void _clearFarmState() {
    currentFarmData.value = null;
    allowWorkerFinancials.value = false;
    allowWorkerCropEdit.value = false;
    allowWorkerDelete.value = false;
    allowWorkerDiagnosis.value = false;
    autoApproveWorkers.value = false;
  }

  /// تهيئة ومراقبة بيانات المستخدم والمزرعة الحالية
  static void initialize() {
    FirebaseAuth.instance.authStateChanges().listen((User? user) {
      _userSub?.cancel();
      _farmSub?.cancel();
      currentUserProfile.value = null;
      _clearFarmState();

      if (user != null) {
        _userSub = FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .snapshots()
            .listen(
              (userDoc) {
                if (!userDoc.exists) {
                  currentUserProfile.value = null;
                  _clearFarmState();
                  return;
                }
                final uData = userDoc.data() as Map<String, dynamic>;
                currentUserProfile.value = uData;
                final farmCode = uData['farm_code']?.toString() ?? '';
                if (farmCode.isNotEmpty) {
                  _listenToFarm(farmCode);
                } else {
                  _farmSub?.cancel();
                  _clearFarmState();
                }
              },
              onError: (_) {
                currentUserProfile.value = null;
                _clearFarmState();
              },
            );
      }
    });
  }

  static void _listenToFarm(String farmCode) {
    _farmSub?.cancel();
    _farmSub = FirebaseFirestore.instance
        .collection('farms')
        .doc(farmCode)
        .snapshots()
        .listen((farmDoc) {
          if (!farmDoc.exists) {
            _clearFarmState();
            return;
          }
          final fData = farmDoc.data() as Map<String, dynamic>;
          currentFarmData.value = fData;

          // تحديث الصلاحيات
          allowWorkerFinancials.value =
              fData['allow_worker_financials'] ?? false;
          allowWorkerCropEdit.value = fData['allow_worker_crop_edit'] ?? true;
          allowWorkerDelete.value = fData['allow_worker_delete'] ?? false;
          allowWorkerDiagnosis.value = fData['allow_worker_diagnosis'] == true;
          autoApproveWorkers.value = fData['auto_approve_workers'] ?? true;
        }, onError: (_) => _clearFarmState());
  }

  static bool get isOwner =>
      currentUserProfile.value?['role']?.toString().toLowerCase() == 'owner';

  static bool get canManageFarmSettings =>
      FirebaseAuth.instance.currentUser != null &&
      canManageFarmSettingsFor(
        currentUserProfile.value?['role']?.toString(),
        currentFarmCode,
      );

  static bool get canDeleteCurrentFarm =>
      FirebaseAuth.instance.currentUser != null &&
      canDeleteFarmFor(
        currentUserProfile.value?['role']?.toString(),
        currentFarmCode,
      );

  /// هل المستخدم الحالي مدير / مالك؟
  static bool get isManager {
    final role = currentUserProfile.value?['role']?.toString().toLowerCase();
    return role == 'owner' || role == 'manager' || role == 'admin';
  }

  /// هل يستطيع المستخدم الحالي رؤية المالية؟
  static bool get canViewFinancials {
    return _canUseWorkerPermission(
      'allow_worker_financials',
      allowWorkerFinancials.value,
    );
  }

  static bool get canSaveDiagnosis {
    return _canUseWorkerPermission(
      'allow_worker_diagnosis',
      allowWorkerDiagnosis.value,
    );
  }

  static bool get canEditCropDetails => _canUseWorkerPermission(
    'allow_worker_crop_edit',
    allowWorkerCropEdit.value,
  );

  static bool get canDeleteFarmRecords =>
      _canUseWorkerPermission('allow_worker_delete', allowWorkerDelete.value);

  static bool _canUseWorkerPermission(String permissionKey, bool enabled) {
    final profile = currentUserProfile.value ?? const <String, dynamic>{};
    final rawIds = currentFarmData.value?['${permissionKey}_uids'];
    final allowedIds = rawIds is Iterable
        ? rawIds.map((value) => value.toString()).toList()
        : const <String>[];
    return canAccessFarmPermission(
      role: profile['role']?.toString(),
      uid: FirebaseAuth.instance.currentUser?.uid,
      enabled: enabled,
      allowedUserIds: allowedIds,
    );
  }

  static String get currentUserPhone => normalizeJordanPhoneNumber(
    currentUserProfile.value?['phone']?.toString() ?? '',
  );

  static bool currentUserMatchesPhone(String phoneNumber) {
    final user = FirebaseAuth.instance.currentUser;
    final profile = currentUserProfile.value;
    final profileUid = profile?['uid']?.toString();
    return matchesJordanPhoneAccount(
      phoneNumber: phoneNumber,
      profilePhone:
          user != null && (profileUid == null || profileUid == user.uid)
          ? currentUserPhone
          : null,
      authPhone: user?.phoneNumber,
      authEmail: user?.email,
    );
  }

  static Future<String?> findAuthEmailForPhone(String phoneNumber) async {
    for (final phone in jordanPhoneLookupVariants(phoneNumber)) {
      final query = await FirebaseFirestore.instance
          .collection('users')
          .where('phone', isEqualTo: phone)
          .limit(1)
          .get();
      if (query.docs.isEmpty) continue;

      final email = query.docs.first.data()['email']?.toString().trim() ?? '';
      if (email.isNotEmpty) return email.toLowerCase();
    }
    return null;
  }

  static List<QueryDocumentSnapshot<Map<String, dynamic>>>
  deduplicateWorkerDocuments(
    Iterable<QueryDocumentSnapshot<Map<String, dynamic>>> documents,
  ) => deduplicateFarmTeamRecords(documents, (document) => document.data());

  static Future<void> upsertFarmMemberWorker({
    required String farmCode,
    required String uid,
    required String role,
    required Map<String, dynamic> profile,
  }) async {
    if (farmCode.trim().isEmpty || uid.trim().isEmpty) return;

    final workers = await FirebaseFirestore.instance
        .collection('workers')
        .where('farm_code', isEqualTo: farmCode)
        .get();
    final member = <String, dynamic>{
      ...profile,
      'uid': uid,
      'user_id': uid,
      'farm_code': farmCode,
      'role': role,
    };
    final matchingDocs = workers.docs.where((document) {
      return farmTeamIdentityKeys(
        document.data(),
      ).any(farmTeamIdentityKeys(member).contains);
    }).toList();
    matchingDocs.sort((left, right) {
      final leftHasSalary = left.data()['salary'] != null;
      final rightHasSalary = right.data()['salary'] != null;
      return (rightHasSalary ? 1 : 0) - (leftHasSalary ? 1 : 0);
    });

    final existing = matchingDocs.isEmpty ? null : matchingDocs.first;
    await _writeFarmMemberWorker(
      reference:
          existing?.reference ??
          FirebaseFirestore.instance
              .collection('workers')
              .doc('${farmCode}_$uid'),
      member: member,
      existing: existing?.data() ?? const <String, dynamic>{},
    );
  }

  static Future<void> syncFarmMembersToWorkers(String farmCode) async {
    if (farmCode.trim().isEmpty) return;

    final firestore = FirebaseFirestore.instance;
    final members = await firestore
        .collection('farm_members')
        .where('farm_code', isEqualTo: farmCode)
        .get();
    final profiles = await firestore
        .collection('users')
        .where('farm_code', isEqualTo: farmCode)
        .get();
    final workers = await firestore
        .collection('workers')
        .where('farm_code', isEqualTo: farmCode)
        .get();

    final profilesByUid = {
      for (final profile in profiles.docs) profile.id: profile.data(),
    };
    final membersByUid = <String, Map<String, dynamic>>{};
    for (final memberDoc in members.docs) {
      final member = memberDoc.data();
      final uid = _memberUid(memberDoc.id, farmCode, member);
      if (uid.isEmpty) continue;
      membersByUid[uid] = {
        ...?profilesByUid[uid],
        ...member,
        'uid': uid,
        'user_id': uid,
        'photo_url': profilesByUid.containsKey(uid)
            ? (profilesByUid[uid]?['photo_url']?.toString().trim() ?? '')
            : (member['photo_url']?.toString().trim() ?? ''),
        'role': member['role'] ?? profilesByUid[uid]?['role'] ?? 'worker',
      };
    }
    for (final entry in profilesByUid.entries) {
      membersByUid.putIfAbsent(entry.key, () {
        final profile = entry.value;
        return {
          ...profile,
          'uid': entry.key,
          'user_id': entry.key,
          'photo_url': profile['photo_url']?.toString().trim() ?? '',
          'role': profile['role'] ?? 'worker',
        };
      });
    }

    final claimedWorkerIds = <String>{};
    for (final member in membersByUid.entries) {
      final identityKeys = farmTeamIdentityKeys(member.value);
      final matchingDocs = workers.docs.where((document) {
        if (claimedWorkerIds.contains(document.id)) return false;
        return farmTeamIdentityKeys(document.data()).any(identityKeys.contains);
      }).toList();
      matchingDocs.sort((left, right) {
        final leftHasSalary = left.data()['salary'] != null;
        final rightHasSalary = right.data()['salary'] != null;
        return (rightHasSalary ? 1 : 0) - (leftHasSalary ? 1 : 0);
      });
      final existing = matchingDocs.isEmpty ? null : matchingDocs.first;
      if (existing != null) claimedWorkerIds.add(existing.id);

      await _writeFarmMemberWorker(
        reference:
            existing?.reference ??
            firestore.collection('workers').doc('${farmCode}_${member.key}'),
        member: member.value,
        existing: existing?.data() ?? const <String, dynamic>{},
      );
    }
  }

  static Future<void> _writeFarmMemberWorker({
    required DocumentReference<Map<String, dynamic>> reference,
    required Map<String, dynamic> member,
    required Map<String, dynamic> existing,
  }) async {
    final values = buildFarmMemberWorkerData(
      farmCode: member['farm_code']?.toString() ?? '',
      uid: member['uid']?.toString() ?? '',
      role: member['role']?.toString() ?? 'worker',
      profile: member,
      existing: existing,
    );

    final hasChanges = values.entries.any(
      (entry) => existing[entry.key] != entry.value,
    );
    if (!hasChanges && existing.isNotEmpty) return;

    await reference.set({
      ...values,
      'createdAt': values['createdAt'] ?? FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  static String _memberUid(
    String documentId,
    String farmCode,
    Map<String, dynamic> member,
  ) {
    for (final field in ['user_uid', 'uid', 'user_id']) {
      final uid = member[field]?.toString().trim() ?? '';
      if (uid.isNotEmpty) return uid;
    }
    final prefix = '${farmCode}_';
    return documentId.startsWith(prefix)
        ? documentId.substring(prefix.length)
        : '';
  }

  /// كود المزرعة الحالية
  static String get currentFarmCode {
    return currentUserProfile.value?['farm_code']?.toString() ?? '';
  }

  /// اسم المستخدم الحالي
  static String get currentUserName {
    return currentUserProfile.value?['name']?.toString() ?? 'المزارع';
  }

  static Future<void> exitActiveFarmSession() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) throw StateError('Sign in before exiting a farm.');
    if (currentFarmCode.trim().isEmpty) {
      throw StateError('There is no active farm session.');
    }

    await FirebaseFirestore.instance.collection('users').doc(user.uid).set({
      'farm_code': FieldValue.delete(),
      'farm_name': FieldValue.delete(),
      'role': 'worker',
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));

    final updated =
        Map<String, dynamic>.from(
            currentUserProfile.value ?? <String, dynamic>{},
          )
          ..remove('farm_code')
          ..remove('farm_name');
    updated['role'] = 'worker';
    currentUserProfile.value = updated;
    _farmSub?.cancel();
    _clearFarmState();
  }

  static Future<void> withdrawFromFarm(String farmCode) async {
    final user = FirebaseAuth.instance.currentUser;
    final code = farmCode.trim();
    if (user == null) {
      throw StateError('Sign in before withdrawing from a farm.');
    }
    if (code.isEmpty) throw StateError('A farm code is required.');

    final firestore = FirebaseFirestore.instance;
    final members = await firestore
        .collection('farm_members')
        .where('farm_code', isEqualTo: code)
        .where('user_uid', isEqualTo: user.uid)
        .get();
    final workerQueries = await Future.wait([
      firestore
          .collection('workers')
          .where('farm_code', isEqualTo: code)
          .where('uid', isEqualTo: user.uid)
          .get(),
      firestore
          .collection('workers')
          .where('farm_code', isEqualTo: code)
          .where('user_id', isEqualTo: user.uid)
          .get(),
    ]);
    final workersById = <String, QueryDocumentSnapshot<Map<String, dynamic>>>{};
    for (final query in workerQueries) {
      for (final worker in query.docs) {
        workersById[worker.id] = worker;
      }
    }
    final actions = <void Function(WriteBatch)>[
      for (final worker in workersById.values)
        (batch) => batch.delete(worker.reference),
      for (final member in members.docs)
        (batch) => batch.delete(member.reference),
    ];
    final leavingCurrentFarm = currentFarmCode.trim() == code;
    if (leavingCurrentFarm) {
      actions.add(
        (batch) => batch.update(firestore.collection('users').doc(user.uid), {
          'farm_code': FieldValue.delete(),
          'farm_name': FieldValue.delete(),
          'role': 'worker',
          'updatedAt': FieldValue.serverTimestamp(),
        }),
      );
    }

    await _commitBatchActions(firestore, actions);

    if (leavingCurrentFarm) {
      final updated =
          Map<String, dynamic>.from(
              currentUserProfile.value ?? <String, dynamic>{},
            )
            ..remove('farm_code')
            ..remove('farm_name');
      updated['role'] = 'worker';
      currentUserProfile.value = updated;
      _farmSub?.cancel();
      _clearFarmState();
    }
  }

  static Future<void> deleteCurrentFarm() async {
    if (!canDeleteCurrentFarm) {
      throw StateError('Only the farm owner can delete this farm.');
    }
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) throw StateError('Sign in before deleting a farm.');

    final code = currentFarmCode.trim();
    final firestore = FirebaseFirestore.instance;
    final farmReference = firestore.collection('farms').doc(code);
    final farm = await farmReference.get();
    if (!farm.exists || farm.data()?['owner_uid'] != user.uid) {
      throw StateError('The current user does not own this farm.');
    }
    final farmData = farm.data() ?? const <String, dynamic>{};
    final registryCodes = <String>{
      code,
      normalizeFarmAccessCode(farmData['worker_code']?.toString() ?? code),
      normalizeFarmAccessCode(
        farmData['manager_code']?.toString() ??
            farmData['admin_key']?.toString() ??
            '',
      ),
    }..remove('');
    final registrySnapshots = await Future.wait(
      registryCodes.map(
        (accessCode) =>
            firestore.collection('farm_code_registry').doc(accessCode).get(),
      ),
    );

    final members = await firestore
        .collection('farm_members')
        .where('farm_code', isEqualTo: code)
        .get();
    final workers = await firestore
        .collection('workers')
        .where('farm_code', isEqualTo: code)
        .get();
    final profiles = await firestore
        .collection('users')
        .where('farm_code', isEqualTo: code)
        .get();
    final actions = <void Function(WriteBatch)>[
      for (final member in members.docs)
        (batch) => batch.delete(member.reference),
      for (final worker in workers.docs)
        (batch) => batch.delete(worker.reference),
      for (final reservation in registrySnapshots)
        if (reservation.exists &&
            reservation.data()?['farm_code']?.toString() == code)
          (batch) => batch.delete(reservation.reference),
      for (final profile in profiles.docs)
        (batch) => batch.update(profile.reference, {
          'farm_code': FieldValue.delete(),
          'farm_name': FieldValue.delete(),
          'role': 'worker',
          'updatedAt': FieldValue.serverTimestamp(),
        }),
    ];
    await _commitBatchActions(firestore, actions);
    await farmReference.delete();

    final updated =
        Map<String, dynamic>.from(
            currentUserProfile.value ?? <String, dynamic>{},
          )
          ..remove('farm_code')
          ..remove('farm_name');
    updated['role'] = 'worker';
    currentUserProfile.value = updated;
    _farmSub?.cancel();
    _clearFarmState();
  }

  static Future<void> updateFarmCodes({
    required String workerCode,
    required String managerCode,
  }) async {
    if (!canManageFarmSettings) {
      throw StateError('Only farm owners and managers can update farm codes.');
    }

    final normalizedWorkerCode = normalizeFarmAccessCode(workerCode);
    final normalizedManagerCode = normalizeFarmAccessCode(managerCode);
    if (!isValidWorkerAccessCode(normalizedWorkerCode) ||
        !isValidManagerAccessCode(normalizedManagerCode)) {
      throw const FormatException('Invalid farm access code format.');
    }
    if (normalizedWorkerCode == normalizedManagerCode) {
      throw const FormatException('Farm access codes must be different.');
    }

    final farmCode = currentFarmCode.trim();
    final firestore = FirebaseFirestore.instance;
    final farmReference = firestore.collection('farms').doc(farmCode);
    final registry = firestore.collection('farm_code_registry');
    final workerReference = registry.doc(normalizedWorkerCode);
    final managerReference = registry.doc(normalizedManagerCode);
    final farmIdReference = registry.doc(farmCode);
    final previousData = currentFarmData.value ?? const <String, dynamic>{};
    final previousWorkerCode = normalizeFarmAccessCode(
      previousData['worker_code']?.toString() ?? farmCode,
    );
    final previousManagerCode = normalizeFarmAccessCode(
      previousData['manager_code']?.toString() ??
          previousData['admin_key']?.toString() ??
          '',
    );
    final previousRegistryReferences = {
      if (previousWorkerCode.isNotEmpty) registry.doc(previousWorkerCode),
      if (previousManagerCode.isNotEmpty) registry.doc(previousManagerCode),
    };

    try {
      await firestore.runTransaction((transaction) async {
        final farmSnapshot = await transaction.get(farmReference);
        final workerSnapshot = await transaction.get(workerReference);
        final managerSnapshot = await transaction.get(managerReference);
        final farmIdSnapshot = await transaction.get(farmIdReference);
        final oldSnapshots = <String, DocumentSnapshot<Map<String, dynamic>>>{};
        for (final reference in previousRegistryReferences) {
          if (reference.path == workerReference.path ||
              reference.path == managerReference.path ||
              reference.path == farmIdReference.path) {
            continue;
          }
          oldSnapshots[reference.id] = await transaction.get(reference);
        }

        if (!farmSnapshot.exists) {
          throw StateError('The current farm does not exist.');
        }
        final farmData = farmSnapshot.data() ?? const <String, dynamic>{};
        final ownerUid = farmData['owner_uid']?.toString();
        final role = currentUserProfile.value?['role']
            ?.toString()
            .toLowerCase();
        if (ownerUid != FirebaseAuth.instance.currentUser?.uid &&
            !(role == 'manager' &&
                farmData['farm_code']?.toString() == farmCode)) {
          throw StateError('Farm settings permission is required.');
        }

        for (final reservation in [workerSnapshot, managerSnapshot]) {
          if (reservation.exists &&
              reservation.data()?['farm_code']?.toString() != farmCode) {
            throw StateError('Farm access code is already in use.');
          }
        }
        for (final reservation in oldSnapshots.values) {
          if (reservation.exists &&
              reservation.data()?['farm_code']?.toString() != farmCode) {
            throw StateError('Farm access code is already in use.');
          }
        }
        if (farmIdSnapshot.exists &&
            farmIdSnapshot.data()?['farm_code']?.toString() != farmCode) {
          throw StateError('Farm access code is already in use.');
        }

        transaction.set(workerReference, {
          'farm_code': farmCode,
          'code_types': normalizedWorkerCode == farmCode
              ? ['worker', 'farm_id']
              : ['worker'],
          'updatedAt': FieldValue.serverTimestamp(),
        });
        transaction.set(managerReference, {
          'farm_code': farmCode,
          'code_types': ['manager'],
          'updatedAt': FieldValue.serverTimestamp(),
        });
        if (normalizedWorkerCode != farmCode) {
          transaction.set(farmIdReference, {
            'farm_code': farmCode,
            'code_types': ['farm_id'],
            'updatedAt': FieldValue.serverTimestamp(),
          });
        }

        for (final entry in oldSnapshots.entries) {
          final oldCode = normalizeFarmAccessCode(entry.key);
          if (oldCode != normalizedWorkerCode &&
              oldCode != normalizedManagerCode &&
              oldCode != farmCode &&
              entry.value.exists &&
              entry.value.data()?['farm_code']?.toString() == farmCode) {
            transaction.delete(registry.doc(oldCode));
          }
        }

        transaction.update(farmReference, {
          'worker_code': normalizedWorkerCode,
          'manager_code': normalizedManagerCode,
          'admin_key': normalizedManagerCode,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      });
    } on FirebaseException catch (error) {
      if (error.code == 'permission-denied') {
        throw StateError('Farm access code is already in use.');
      }
      rethrow;
    }

    final updated =
        Map<String, dynamic>.from(currentFarmData.value ?? <String, dynamic>{})
          ..['worker_code'] = normalizedWorkerCode
          ..['manager_code'] = normalizedManagerCode
          ..['admin_key'] = normalizedManagerCode;
    currentFarmData.value = updated;
  }

  static Future<void> _commitBatchActions(
    FirebaseFirestore firestore,
    List<void Function(WriteBatch)> actions,
  ) async {
    for (var start = 0; start < actions.length; start += 450) {
      final batch = firestore.batch();
      final end = start + 450 < actions.length ? start + 450 : actions.length;
      for (final action in actions.sublist(start, end)) {
        action(batch);
      }
      await batch.commit();
    }
  }

  static Future<List<Map<String, dynamic>>> loadFarmPermissionMembers() async {
    if (!canManageFarmSettings) {
      throw StateError('Only farm owners and managers can manage permissions.');
    }

    final farmCode = currentFarmCode.trim();
    final firestore = FirebaseFirestore.instance;
    final results = await Future.wait([
      firestore
          .collection('farm_members')
          .where('farm_code', isEqualTo: farmCode)
          .get(),
      firestore
          .collection('users')
          .where('farm_code', isEqualTo: farmCode)
          .get(),
      firestore
          .collection('workers')
          .where('farm_code', isEqualTo: farmCode)
          .get(),
    ]);
    final merged = <String, Map<String, dynamic>>{};

    for (final profile in results[1].docs) {
      merged[profile.id] = {...profile.data(), 'uid': profile.id};
    }
    for (final worker in results[2].docs) {
      final data = worker.data();
      final uid = _memberUid(worker.id, farmCode, data);
      if (uid.isNotEmpty) {
        merged[uid] = {...?merged[uid], ...data, 'uid': uid};
      }
    }
    for (final membership in results[0].docs) {
      final data = membership.data();
      final uid = _memberUid(membership.id, farmCode, data);
      if (uid.isNotEmpty) {
        merged[uid] = {...?merged[uid], ...data, 'uid': uid};
      }
    }

    final members = merged.values.toList()
      ..sort((left, right) {
        final leftName = left['name']?.toString().toLowerCase() ?? '';
        final rightName = right['name']?.toString().toLowerCase() ?? '';
        return leftName.compareTo(rightName);
      });
    return members;
  }

  /// Update farm permissions and per-permission member allowlists.
  static Future<void> updateFarmPermissions({
    required bool allowFinancials,
    required bool allowCropEdit,
    required bool allowDelete,
    required bool allowDiagnosis,
    required bool autoApprove,
    required Map<String, Set<String>> allowedUserIdsByPermission,
  }) async {
    if (!canManageFarmSettings) {
      throw StateError('Only farm owners and managers can update permissions.');
    }
    final farmCode = currentFarmCode.trim();

    final permissionData = <String, dynamic>{
      'allow_worker_financials': allowFinancials,
      'allow_worker_crop_edit': allowCropEdit,
      'allow_worker_delete': allowDelete,
      'allow_worker_diagnosis': allowDiagnosis,
      'allow_worker_financials_uids':
          allowedUserIdsByPermission['allow_worker_financials']?.toList(),
      'allow_worker_crop_edit_uids':
          allowedUserIdsByPermission['allow_worker_crop_edit']?.toList(),
      'allow_worker_delete_uids':
          allowedUserIdsByPermission['allow_worker_delete']?.toList(),
      'allow_worker_diagnosis_uids':
          allowedUserIdsByPermission['allow_worker_diagnosis']?.toList(),
      'auto_approve_workers': autoApprove,
      'updatedAt': FieldValue.serverTimestamp(),
    };
    await FirebaseFirestore.instance
        .collection('farms')
        .doc(farmCode)
        .set(permissionData, SetOptions(merge: true));

    allowWorkerFinancials.value = allowFinancials;
    allowWorkerCropEdit.value = allowCropEdit;
    allowWorkerDelete.value = allowDelete;
    allowWorkerDiagnosis.value = allowDiagnosis;
    autoApproveWorkers.value = autoApprove;
    final localPermissionData = Map<String, dynamic>.from(permissionData)
      ..remove('updatedAt');
    currentFarmData.value = {...?currentFarmData.value, ...localPermissionData};
  }

  static Future<void> updatePermissionAllowedUsers({
    required String permissionKey,
    required Set<String> userIds,
  }) async {
    if (!canManageFarmSettings) {
      throw StateError('Only farm owners and managers can update permissions.');
    }
    const supportedPermissions = {
      'allow_worker_financials',
      'allow_worker_crop_edit',
      'allow_worker_delete',
      'allow_worker_diagnosis',
    };
    if (!supportedPermissions.contains(permissionKey)) {
      throw ArgumentError.value(permissionKey, 'permissionKey');
    }
    final cleanIds = userIds.where((uid) => uid.trim().isNotEmpty).toSet();
    await FirebaseFirestore.instance
        .collection('farms')
        .doc(currentFarmCode.trim())
        .set({
          '${permissionKey}_uids': cleanIds.toList(),
          'updatedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));

    final updated = Map<String, dynamic>.from(
      currentFarmData.value ?? <String, dynamic>{},
    )..['${permissionKey}_uids'] = cleanIds.toList();
    currentFarmData.value = updated;
  }
}
