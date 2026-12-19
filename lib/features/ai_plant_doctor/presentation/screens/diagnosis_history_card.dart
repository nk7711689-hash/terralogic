import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:terralogic/core/terra_theme.dart';

class DiagnosisHistoryCard extends StatelessWidget {
  const DiagnosisHistoryCard({
    super.key,
    required this.record,
    required this.isArabic,
    required this.onTap,
    this.action,
  });

  final Map<String, dynamic> record;
  final bool isArabic;
  final VoidCallback onTap;
  final Widget? action;

  static DateTime? recordDate(Map<String, dynamic> record) {
    for (final key in ['createdAt', 'created_at', 'diagnosis_date', 'date']) {
      final value = record[key];
      if (value is Timestamp) return value.toDate();
      if (value is DateTime) return value;
      if (value is String) {
        final date = DateTime.tryParse(value);
        if (date != null) return date;
      }
    }
    return null;
  }

  static bool isValidDiagnosis(Map<String, dynamic> record) {
    const diagnosisKeys = [
      'disease_name_ar',
      'disease_name_en',
      'diagnosis_ar',
      'diagnosis_en',
      'disease_name',
      'disease',
      'diagnosis_name',
      'diagnosis',
      'diagnosis_result',
      'result',
      'disease_raw_key',
    ];
    if (diagnosisKeys.any((key) => _hasText(record[key]))) return true;

    final displayName = record['display_name'];
    if (!_hasText(displayName)) return false;
    dynamic plantName;
    for (final value in [
      record['crop_name_ar'],
      record['crop_name_en'],
      record['plant_name_ar'],
      record['plant_name_en'],
      record['crop_name'],
      record['plant_name'],
    ]) {
      if (_hasText(value)) {
        plantName = value;
        break;
      }
    }
    return plantName == null ||
        displayName.toString().trim().toLowerCase() !=
            plantName.toString().trim().toLowerCase();
  }

  static bool isSameDiagnosisRecord(
    Map<String, dynamic> first,
    Map<String, dynamic> second,
  ) {
    final firstId = _normalizedRecordText(first['record_id']);
    final secondId = _normalizedRecordText(second['record_id']);
    if (firstId.isNotEmpty && secondId.isNotEmpty) {
      return firstId == secondId;
    }

    final firstDiseaseKey = _normalizedFirstRecordText(first, [
      'disease_raw_key',
    ]);
    final secondDiseaseKey = _normalizedFirstRecordText(second, [
      'disease_raw_key',
    ]);
    if (firstDiseaseKey.isNotEmpty &&
        secondDiseaseKey.isNotEmpty &&
        firstDiseaseKey != secondDiseaseKey) {
      return false;
    }

    final firstCrop = _normalizedFirstRecordText(first, [
      'crop_name_en',
      'crop_name_ar',
      'crop_name',
      'plant_name_en',
      'plant_name_ar',
      'plant_name',
    ]);
    final secondCrop = _normalizedFirstRecordText(second, [
      'crop_name_en',
      'crop_name_ar',
      'crop_name',
      'plant_name_en',
      'plant_name_ar',
      'plant_name',
    ]);
    final firstDisease = firstDiseaseKey.isNotEmpty
        ? firstDiseaseKey
        : _normalizedFirstRecordText(first, [
            'disease_name_en',
            'disease_name_ar',
            'disease_name',
            'diagnosis_result',
            'display_name',
          ]);
    final secondDisease = secondDiseaseKey.isNotEmpty
        ? secondDiseaseKey
        : _normalizedFirstRecordText(second, [
            'disease_name_en',
            'disease_name_ar',
            'disease_name',
            'diagnosis_result',
            'display_name',
          ]);
    if (firstCrop.isEmpty ||
        secondCrop.isEmpty ||
        firstCrop != secondCrop ||
        firstDisease.isEmpty ||
        firstDisease != secondDisease) {
      return false;
    }

    final firstUserId = _normalizedFirstRecordText(first, [
      'user_uid',
      'created_by_uid',
    ]);
    final secondUserId = _normalizedFirstRecordText(second, [
      'user_uid',
      'created_by_uid',
    ]);
    if (firstUserId.isNotEmpty &&
        secondUserId.isNotEmpty &&
        firstUserId != secondUserId) {
      return false;
    }
    if (firstUserId.isEmpty || secondUserId.isEmpty) {
      final firstUserName = _normalizedFirstRecordText(first, [
        'created_by_name',
        'createdByName',
        'performed_by_name',
        'user_name',
        'userName',
      ]);
      final secondUserName = _normalizedFirstRecordText(second, [
        'created_by_name',
        'createdByName',
        'performed_by_name',
        'user_name',
        'userName',
      ]);
      if (firstUserName.isEmpty ||
          secondUserName.isEmpty ||
          firstUserName != secondUserName) {
        return false;
      }
    }

    final firstConfidence = first['confidence'];
    final secondConfidence = second['confidence'];
    if (firstConfidence != null &&
        secondConfidence != null &&
        firstConfidence.toString() != secondConfidence.toString()) {
      return false;
    }

    final firstNotes = _normalizedFirstRecordText(first, [
      'notes',
      'observations',
      'user_notes',
      'farmer_notes',
    ]);
    final secondNotes = _normalizedFirstRecordText(second, [
      'notes',
      'observations',
      'user_notes',
      'farmer_notes',
    ]);
    if (firstNotes != secondNotes) return false;

    final firstDate = recordDate(first);
    final secondDate = recordDate(second);
    if (firstDate == null || secondDate == null) return false;
    final timeDifference = firstDate.isAfter(secondDate)
        ? firstDate.difference(secondDate)
        : secondDate.difference(firstDate);
    return timeDifference <= const Duration(seconds: 30);
  }

  static List<Map<String, dynamic>> localRecordsNotInCloud(
    Iterable<Map<String, dynamic>> localRecords,
    Iterable<Map<String, dynamic>> cloudRecords,
  ) {
    final cloudRecordList = cloudRecords.toList();
    return localRecords
        .where(
          (localRecord) => !cloudRecordList.any(
            (cloudRecord) => isSameDiagnosisRecord(localRecord, cloudRecord),
          ),
        )
        .toList();
  }

  static String _normalizedFirstRecordText(
    Map<String, dynamic> record,
    Iterable<String> keys,
  ) {
    for (final key in keys) {
      final value = _normalizedRecordText(record[key]);
      if (value.isNotEmpty) return value;
    }
    return '';
  }

  static String _normalizedRecordText(dynamic value) {
    return value is String ? value.trim().toLowerCase() : '';
  }

  static bool _hasText(dynamic value) {
    return value is String && value.trim().isNotEmpty;
  }

  String get _plantName => _firstText([
    isArabic ? record['crop_name_ar'] : record['crop_name_en'],
    isArabic ? record['plant_name_ar'] : record['plant_name_en'],
    record['crop_name'],
    record['plant_name'],
    isArabic ? record['crop_name_en'] : record['crop_name_ar'],
  ]);

  String get _diagnosisName {
    final name = _firstText([
      isArabic ? record['disease_name_ar'] : record['disease_name_en'],
      isArabic ? record['diagnosis_ar'] : record['diagnosis_en'],
      record['disease_name'],
      record['disease'],
      record['diagnosis_name'],
      record['diagnosis'],
      record['diagnosis_result'],
      record['result'],
      isArabic ? record['disease_name_en'] : record['disease_name_ar'],
      isArabic ? record['diagnosis_en'] : record['diagnosis_ar'],
    ]);
    if (name.isNotEmpty) return name;

    final displayName = _firstText([record['display_name']]);
    if (displayName.isNotEmpty) return displayName;

    final rawKey = _firstText([record['disease_raw_key']]);
    return rawKey.replaceAll('_', ' ');
  }

  String get _result {
    if (_plantName.isEmpty) return _diagnosisName;
    if (_diagnosisName.isEmpty) return _plantName;
    final displayName = _firstText([record['display_name']]);
    if (_diagnosisName == displayName &&
        displayName.toLowerCase().contains(_plantName.toLowerCase())) {
      return _diagnosisName;
    }
    return '$_plantName · $_diagnosisName';
  }

  String get _performer {
    final user = record['user'];
    final name = _firstText([
      record['created_by_name'],
      record['createdByName'],
      record['performed_by_name'],
      record['user_name'],
      record['userName'],
      record['performed_by'],
      if (user is Map) user['name'],
    ]);
    return name.isEmpty ? (isArabic ? 'غير معروف' : 'Unknown') : name;
  }

  String get _formattedDate {
    final date = recordDate(record);
    if (date == null) {
      return isArabic ? 'التاريخ غير متوفر' : 'Date unavailable';
    }
    final local = date.toLocal();
    final day = local.day.toString().padLeft(2, '0');
    final month = local.month.toString().padLeft(2, '0');
    final hour = local.hour.toString().padLeft(2, '0');
    final minute = local.minute.toString().padLeft(2, '0');
    return '$day/$month/${local.year} • $hour:$minute';
  }

  @override
  Widget build(BuildContext context) {
    final textStyle = TextStyle(
      color: Theme.of(context).colorScheme.onSurfaceVariant,
      fontSize: 11,
      height: 1.35,
    );

    return Card(
      elevation: 0,
      color: TerraTheme.surfaceColor(context),
      margin: const EdgeInsets.only(bottom: 8),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: TerraTheme.borderColor(context)),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _result.isEmpty
                          ? (isArabic ? 'تشخيص نباتي' : 'Plant diagnosis')
                          : _result,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurface,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(_formattedDate, style: textStyle),
                    const SizedBox(height: 2),
                    Text(
                      '${isArabic ? 'بواسطة' : 'By'}: $_performer',
                      style: textStyle,
                    ),
                  ],
                ),
              ),
              if (action != null) ...[
                const SizedBox(width: 8),
                SizedBox(width: 48, height: 48, child: Center(child: action)),
              ],
            ],
          ),
        ),
      ),
    );
  }

  String _text(dynamic value) {
    if (value is String) return value.trim();
    if (value is Iterable) {
      return value
          .map((item) => item.toString().trim())
          .where((item) => item.isNotEmpty)
          .join(' • ');
    }
    return '';
  }

  String _firstText(Iterable<dynamic> values) {
    for (final value in values) {
      final text = _text(value);
      if (text.isNotEmpty) return text;
    }
    return '';
  }
}
