import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'agricultural_weather_alerts.dart';
import 'farm_session_service.dart';
import '../features/weather_climate/data/irrigation_weather_service.dart';

enum NotificationType {
  frostAlert,
  weatherAlert,
  securityLogin,
  memberJoined,
  plantDiagnosis,
  harvestReminder,
  task,
  generalAlert,
}

Set<String> farmTaskRecipientUids({
  required Iterable<Map<String, dynamic>> members,
  required Iterable<String> profileUids,
  required String senderUid,
}) {
  final recipients = <String>{};
  for (final member in members) {
    for (final field in ['user_uid', 'uid', 'user_id']) {
      final uid = member[field]?.toString().trim() ?? '';
      if (uid.isNotEmpty) recipients.add(uid);
    }
  }
  recipients.addAll(profileUids.where((uid) => uid.trim().isNotEmpty));
  recipients.remove(senderUid);
  return recipients;
}

DateTime? parseHarvestDate(dynamic value) {
  if (value is Timestamp) return value.toDate();
  if (value is DateTime) return value;
  final dateString = value?.toString().trim() ?? '';
  if (dateString.isEmpty || dateString == '-') return null;
  return DateTime.tryParse(dateString);
}

bool harvestDateWithin48Hours(DateTime harvestDate, DateTime now) =>
    harvestDate.isAfter(now) &&
    !harvestDate.isAfter(now.add(const Duration(hours: 48)));

Set<String> harvestReminderRecipientUids(Map<String, String> rolesByUid) =>
    rolesByUid.entries
        .where(
          (entry) =>
              entry.key.trim().isNotEmpty &&
              (entry.value.trim().toLowerCase() == 'owner' ||
                  entry.value.trim().toLowerCase() == 'manager'),
        )
        .map((entry) => entry.key)
        .toSet();

class FarmNotificationService {
  static final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  static bool _canCheckHarvestsForFarm(String farmCode) =>
      FirebaseAuth.instance.currentUser != null &&
      FarmSessionService.currentFarmCode.trim() == farmCode &&
      FarmSessionService.canManageFarmSettings;

  static Future<int> checkUpcomingHarvestReminders({
    required String farmCode,
    DateTime? now,
    bool Function()? shouldContinue,
  }) async {
    final targetFarm = farmCode.trim();
    final senderUid = FirebaseAuth.instance.currentUser?.uid;
    if (targetFarm.isEmpty || senderUid == null) return 0;

    bool canContinue() =>
        (shouldContinue?.call() ?? true) &&
        _canCheckHarvestsForFarm(targetFarm) &&
        FirebaseAuth.instance.currentUser?.uid == senderUid;

    if (!canContinue()) return 0;

    final currentTime = now ?? DateTime.now();
    final crops = await _firestore
        .collection('crops')
        .where('farm_code', isEqualTo: targetFarm)
        .get();
    final members = await _firestore
        .collection('farm_members')
        .where('farm_code', isEqualTo: targetFarm)
        .get();
    final profiles = await _firestore
        .collection('users')
        .where('farm_code', isEqualTo: targetFarm)
        .get();
    if (!canContinue()) return 0;

    final rolesByUid = <String, String>{};
    for (final member in members.docs) {
      final data = member.data();
      final uid = [data['user_uid'], data['uid'], data['user_id']]
          .map((value) => value?.toString().trim() ?? '')
          .firstWhere((value) => value.isNotEmpty, orElse: () => '');
      if (uid.isNotEmpty) {
        rolesByUid[uid] = data['role']?.toString() ?? 'worker';
      }
    }
    for (final profile in profiles.docs) {
      rolesByUid[profile.id] = profile.data()['role']?.toString() ?? 'worker';
    }
    final recipients = harvestReminderRecipientUids(rolesByUid);
    if (recipients.isEmpty || !canContinue()) return 0;

    var notificationsCreated = 0;
    for (final crop in crops.docs) {
      final cropData = crop.data();
      final harvestDate = parseHarvestDate(cropData['harvestDate']);
      if (harvestDate == null ||
          !harvestDateWithin48Hours(harvestDate, currentTime)) {
        continue;
      }

      final cropName = cropData['name']?.toString().trim().isNotEmpty == true
          ? cropData['name'].toString().trim()
          : 'Crop';
      final harvestDateLabel = harvestDate.toIso8601String().split('T').first;
      final harvestDateKey =
          '${harvestDate.year.toString().padLeft(4, '0')}-'
          '${harvestDate.month.toString().padLeft(2, '0')}-'
          '${harvestDate.day.toString().padLeft(2, '0')}';

      for (final recipientUid in recipients) {
        if (!canContinue()) {
          return notificationsCreated;
        }

        final dedupeKey = base64Url
            .encode(
              utf8.encode(
                '$targetFarm|${crop.id}|$harvestDateKey|$recipientUid',
              ),
            )
            .replaceAll('=', '');
        final reference = _firestore
            .collection('notifications')
            .doc('harvest_$dedupeKey');
        final created = await _firestore.runTransaction<bool>((
          transaction,
        ) async {
          final existing = await transaction.get(reference);
          if (existing.exists) return false;
          transaction.set(reference, {
            'farm_code': targetFarm,
            'recipient_uid': recipientUid,
            'title_ar': '🌾 تذكير بموعد الحصاد',
            'title_en': '🌾 Harvest reminder',
            'body_ar':
                'موعد حصاد محصول $cropName خلال 48 ساعة '
                '(بتاريخ $harvestDateLabel).',
            'body_en':
                '$cropName is due for harvest within 48 hours '
                '($harvestDateLabel).',
            'type': 'harvest',
            'sender_uid': senderUid,
            'is_read': false,
            'createdAt': FieldValue.serverTimestamp(),
            'metadata': {
              'crop_id': crop.id,
              'crop_name': cropName,
              'harvest_date': harvestDateKey,
              'alert_key': 'harvest_${crop.id}_$harvestDateKey',
            },
          });
          return true;
        });
        if (created) notificationsCreated++;
      }
    }

    return notificationsCreated;
  }

  /// إرسال إشعار جديد إلى مزرعة معينة
  static Future<void> sendNotification({
    required String titleAr,
    required String titleEn,
    required String bodyAr,
    required String bodyEn,
    required NotificationType type,
    String? farmCode,
    Map<String, dynamic>? metadata,
    List<String>? recipientUids,
  }) async {
    if (FirebaseAuth.instance.currentUser == null) return;
    final targetFarm = farmCode ?? FarmSessionService.currentFarmCode;
    if (targetFarm.isEmpty) return;

    String typeStr = 'general';
    switch (type) {
      case NotificationType.frostAlert:
        typeStr = 'frost';
        break;
      case NotificationType.weatherAlert:
        typeStr = 'weather';
        break;
      case NotificationType.securityLogin:
        typeStr = 'security';
        break;
      case NotificationType.memberJoined:
        typeStr = 'member';
        break;
      case NotificationType.plantDiagnosis:
        typeStr = 'diagnosis';
        break;
      case NotificationType.harvestReminder:
        typeStr = 'harvest';
        break;
      case NotificationType.task:
        typeStr = 'task';
        break;
      case NotificationType.generalAlert:
        typeStr = 'general';
        break;
    }

    final recipients = recipientUids ?? await _recipientsFor(targetFarm, type);
    if (recipients.isEmpty) return;
    final senderUid = FirebaseAuth.instance.currentUser!.uid;

    final batch = _firestore.batch();
    for (final uid in recipients.toSet()) {
      final reference = _firestore.collection('notifications').doc();
      batch.set(reference, {
        'farm_code': targetFarm,
        'recipient_uid': uid,
        'title_ar': titleAr,
        'title_en': titleEn,
        'body_ar': bodyAr,
        'body_en': bodyEn,
        'type': typeStr,
        'sender_uid': senderUid,
        'is_read': false,
        'createdAt': FieldValue.serverTimestamp(),
        'metadata': metadata ?? {},
      });
    }
    await batch.commit();
  }

  static Future<void> notifyTaskCreated({
    required String farmCode,
    required String taskId,
    required String taskText,
    required String authorName,
  }) async {
    final senderUid = FirebaseAuth.instance.currentUser?.uid;
    if (senderUid == null || farmCode.trim().isEmpty) return;

    final members = await _firestore
        .collection('farm_members')
        .where('farm_code', isEqualTo: farmCode)
        .get();
    final profiles = FarmSessionService.isManager
        ? await _firestore
              .collection('users')
              .where('farm_code', isEqualTo: farmCode)
              .get()
        : null;
    final recipientUids = farmTaskRecipientUids(
      members: members.docs.map((member) => member.data()),
      profileUids: profiles?.docs.map((profile) => profile.id) ?? const [],
      senderUid: senderUid,
    );
    if (recipientUids.isEmpty) return;

    final compactText = taskText.replaceAll(RegExp(r'\s+'), ' ').trim();
    final textRunes = compactText.runes.toList();
    final preview = textRunes.length > 120
        ? '${String.fromCharCodes(textRunes.take(120))}…'
        : compactText;
    final safeAuthorName = authorName.trim().isEmpty
        ? 'مستخدم'
        : authorName.trim();

    await sendNotification(
      farmCode: farmCode,
      titleAr: '📋 مهمة جديدة في المزرعة',
      titleEn: '📋 New farm task',
      bodyAr: 'أضاف $safeAuthorName مهمة جديدة: $preview',
      bodyEn: '$safeAuthorName added a new task: $preview',
      type: NotificationType.task,
      recipientUids: recipientUids.toList(),
      metadata: {'task_id': taskId, 'author_uid': senderUid},
    );
  }

  static Future<void> notifyMemberJoined(
    String userName,
    String role,
    String farmCode,
  ) async {
    final roleAr = (role == 'owner' || role == 'manager') ? 'مدير' : 'عامل';
    final roleEn = (role == 'owner' || role == 'manager')
        ? 'Manager'
        : 'Worker';
    await sendNotification(
      farmCode: farmCode,
      titleAr: '👋 انضم عضو جديد إلى المزرعة',
      titleEn: '👋 A new member joined the farm',
      bodyAr: 'انضم $userName بصفة $roleAr.',
      bodyEn: '$userName joined as a $roleEn.',
      type: NotificationType.memberJoined,
    );
  }

  static Future<List<String>> _recipientsFor(
    String farmCode,
    NotificationType type,
  ) async {
    if (FirebaseAuth.instance.currentUser == null) return [];
    final managerOnly =
        type == NotificationType.securityLogin ||
        type == NotificationType.memberJoined;

    final members = await _firestore
        .collection('farm_members')
        .where('farm_code', isEqualTo: farmCode)
        .get();
    final rolesByUid = <String, String>{};
    for (final member in members.docs) {
      final data = member.data();
      final uid = data['user_uid']?.toString().trim().isNotEmpty == true
          ? data['user_uid'].toString().trim()
          : data['uid']?.toString().trim() ?? '';
      if (uid.isNotEmpty) {
        rolesByUid[uid] = data['role']?.toString().toLowerCase() ?? 'worker';
      }
    }

    if (FarmSessionService.isManager) {
      final profiles = await _firestore
          .collection('users')
          .where('farm_code', isEqualTo: farmCode)
          .get();
      for (final profile in profiles.docs) {
        rolesByUid.putIfAbsent(
          profile.id,
          () => profile.data()['role']?.toString().toLowerCase() ?? 'worker',
        );
      }
    }

    return rolesByUid.entries
        .where((entry) {
          return !managerOnly ||
              entry.value == 'owner' ||
              entry.value == 'manager' ||
              entry.value == 'admin';
        })
        .map((entry) => entry.key)
        .toList();
  }

  static Future<void> sendWeatherForecastAlerts({
    required List<AgriculturalWeatherForecastDay> forecasts,
    required String cityNameArabic,
    required String cityNameEnglish,
    String? farmCode,
    DateTime? now,
  }) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    final targetFarm = farmCode ?? FarmSessionService.currentFarmCode;
    if (uid == null || targetFarm.isEmpty) return;

    final currentTime = now ?? DateTime.now();
    final alerts = AgriculturalWeatherAlertEngine.evaluate(
      forecasts,
      now: currentTime,
    );
    for (final alert in alerts) {
      if (alert.managerOnly && !FarmSessionService.isManager) continue;
      final template = AgriculturalWeatherAlertEngine.templateFor(
        alert.category,
        alert.forecast.date,
      );
      final dayKey =
          '${alert.forecast.date.year.toString().padLeft(4, '0')}${alert.forecast.date.month.toString().padLeft(2, '0')}${alert.forecast.date.day.toString().padLeft(2, '0')}';
      final recipients = await _recipientsFor(
        targetFarm,
        alert.managerOnly
            ? NotificationType.securityLogin
            : NotificationType.weatherAlert,
      );
      if (recipients.isEmpty) continue;

      final type =
          alert.category == AgriculturalAlertCategory.cold &&
              alert.forecast.minimumTemperatureCelsius <= 2
          ? NotificationType.frostAlert
          : NotificationType.weatherAlert;
      final typeStr = type == NotificationType.frostAlert ? 'frost' : 'weather';
      for (final recipientUid in recipients.toSet()) {
        final dedupeKey = base64Url
            .encode(
              utf8.encode(
                '$recipientUid|$targetFarm|${alert.category.name}|$dayKey',
              ),
            )
            .replaceAll('=', '');
        final reference = _firestore
            .collection('notifications')
            .doc('weather_$dedupeKey');
        await _firestore.runTransaction((transaction) async {
          final existing = await transaction.get(reference);
          if (existing.exists) return;
          final message = AgriculturalWeatherAlertEngine.render(
            template.messageArabic,
            alert.forecast,
            today: currentTime,
            isArabic: true,
          );
          final messageEn = AgriculturalWeatherAlertEngine.render(
            template.messageEnglish,
            alert.forecast,
            today: currentTime,
            isArabic: false,
          );
          transaction.set(reference, {
            'farm_code': targetFarm,
            'recipient_uid': recipientUid,
            'title_ar': template.titleArabic,
            'title_en': template.titleEnglish,
            'body_ar': cityNameArabic.isEmpty
                ? message
                : '$message في $cityNameArabic.',
            'body_en': cityNameEnglish.isEmpty
                ? messageEn
                : '$messageEn in $cityNameEnglish.',
            'type': typeStr,
            'sender_uid': uid,
            'is_read': false,
            'createdAt': FieldValue.serverTimestamp(),
            'metadata': {
              'alert_key': '${alert.category.name}_$dayKey',
              'forecast_date': dayKey,
              'days_ahead':
                  DateTime(
                        alert.forecast.date.year,
                        alert.forecast.date.month,
                        alert.forecast.date.day,
                      )
                      .difference(
                        DateTime(
                          currentTime.year,
                          currentTime.month,
                          currentTime.day,
                        ),
                      )
                      .inDays,
              'city_ar': cityNameArabic,
              'city_en': cityNameEnglish,
              'manager_only': alert.managerOnly,
              'maximum_temperature_c': alert.forecast.maximumTemperatureCelsius,
              'minimum_temperature_c': alert.forecast.minimumTemperatureCelsius,
              'precipitation_mm': alert.forecast.precipitationMm,
              'precipitation_probability':
                  alert.forecast.precipitationProbabilityPercent,
              'maximum_wind_kmh': alert.forecast.maximumWindSpeedKmh,
              'pressure_hpa': alert.forecast.pressureHpa,
            },
          });
        });
      }
    }
  }

  /// فحص تلقائي لدرجات الحرارة وإرسال إشعار الصقيع إن لزم
  static Future<void> checkWeatherFrostRisk(
    double currentTemp,
    String cityName,
    String farmCode,
  ) async {
    if (currentTemp <= 3.0) {
      await sendNotification(
        farmCode: farmCode,
        titleAr: '❄️ تحذير صقيع وشيك!',
        titleEn: '❄️ Frost Warning Alert!',
        bodyAr:
            'انخفضت الحرارة في $cityName إلى ${currentTemp.toStringAsFixed(1)}°م. يُنصح بتشغيل الري بالرذاذ وتدفئة البيوت المحمية فوراً.',
        bodyEn:
            'Temperature in $cityName dropped to ${currentTemp.toStringAsFixed(1)}°C. Recommend activating overhead misting or greenhouse heating.',
        type: NotificationType.frostAlert,
      );
    }
  }

  /// إرسال إشعار عند فحص وتشخيص نبات مصاب
  static Future<void> notifyDiseaseDetected(
    String cropName,
    String diseaseAr,
    String diseaseEn,
    String farmCode,
  ) async {
    await sendNotification(
      farmCode: farmCode,
      titleAr: '🌿 تشخيص مرض نباتي جديد',
      titleEn: '🌿 Plant Disease Detected',
      bodyAr:
          'تم تسجيل إصابة في محصول $cropName بمرض ($diseaseAr). يرجى مراجعة خطة التسميد والمكافحة.',
      bodyEn:
          'Disease ($diseaseEn) diagnosed on $cropName. Please review fertilizer and treatment guidelines.',
      type: NotificationType.plantDiagnosis,
    );
  }

  /// تيار عدد الإشعارات غير المقروءة لمزرعة معينة
  static Stream<int> getUnreadCountStream(String farmCode) {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (farmCode.isEmpty || uid == null) return Stream.value(0);

    return _firestore
        .collection('notifications')
        .where('farm_code', isEqualTo: farmCode)
        .where('recipient_uid', isEqualTo: uid)
        .where('is_read', isEqualTo: false)
        .snapshots()
        .map((snap) => snap.docs.length);
  }

  static Future<void> markAllAsRead(String farmCode) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null || farmCode.isEmpty) return;
    final snapshot = await _firestore
        .collection('notifications')
        .where('farm_code', isEqualTo: farmCode)
        .where('recipient_uid', isEqualTo: uid)
        .where('is_read', isEqualTo: false)
        .get();
    if (snapshot.docs.isEmpty) return;
    final batch = _firestore.batch();
    for (final doc in snapshot.docs) {
      batch.update(doc.reference, {
        'is_read': true,
        'read_at': FieldValue.serverTimestamp(),
      });
    }
    await batch.commit();
  }

  static Future<void> markAsRead(String id) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    await _firestore.collection('notifications').doc(id).update({
      'is_read': true,
      'read_at': FieldValue.serverTimestamp(),
    });
  }

  /// مسح إشعار محدد
  static Future<void> deleteNotification(String id) async {
    await _firestore.collection('notifications').doc(id).delete();
  }
}
