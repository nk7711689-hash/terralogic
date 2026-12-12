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
  generalAlert,
}

class FarmNotificationService {
  static final FirebaseFirestore _firestore = FirebaseFirestore.instance;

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
      case NotificationType.generalAlert:
        typeStr = 'general';
        break;
    }

    final recipients = recipientUids ?? await _recipientsFor(targetFarm, type);
    if (recipients.isEmpty) return;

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
        'is_read': false,
        'createdAt': FieldValue.serverTimestamp(),
        'metadata': metadata ?? {},
      });
    }
    await batch.commit();
  }

  static Future<List<String>> _recipientsFor(
    String farmCode,
    NotificationType type,
  ) async {
    final currentUid = FirebaseAuth.instance.currentUser?.uid;
    if (currentUid == null) return [];
    final managerOnly =
        type == NotificationType.securityLogin ||
        type == NotificationType.memberJoined;
    if (!FarmSessionService.isManager && !managerOnly) {
      return [currentUid];
    }

    final members = await _firestore
        .collection('farm_members')
        .where('farm_code', isEqualTo: farmCode)
        .get();
    return members.docs
        .where((doc) {
          final role = doc.data()['role']?.toString().toLowerCase();
          return !managerOnly ||
              role == 'owner' ||
              role == 'manager' ||
              role == 'admin';
        })
        .map((doc) => doc.data()['user_uid']?.toString() ?? '')
        .where((uid) => uid.isNotEmpty)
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
      if (alert.category == AgriculturalAlertCategory.cold &&
          FarmSessionService.currentFarmData.value != null &&
          !FarmSessionService.notifyFrost.value) {
        continue;
      }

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

  /// إرسال إشعار تسجيل دخول فوري للتدقيق الأمني
  static Future<void> notifyUserLogin(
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
      titleAr: '🛡️ تسجيل دخول أمني',
      titleEn: '🛡️ Security Login Recorded',
      bodyAr: 'تم تسجيل الدخول بواسطة $userName بصلاحية ($roleAr).',
      bodyEn: 'Login recorded for $userName with ($roleEn) role.',
      type: NotificationType.securityLogin,
    );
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
