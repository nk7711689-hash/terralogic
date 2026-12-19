import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:terralogic/core/terra_theme.dart';

class DiagnosisDetailScreen extends StatelessWidget {
  const DiagnosisDetailScreen({
    super.key,
    required this.record,
    required this.isArabic,
  });

  final Map<String, dynamic> record;
  final bool isArabic;

  String get _plantName {
    final localized = _localizedValue('crop_name_ar', 'crop_name_en');
    return localized.isNotEmpty
        ? localized
        : _firstNonEmpty([
                isArabic ? record['plant_name_ar'] : record['plant_name_en'],
                record['crop_name'],
                record['plant_name'],
                isArabic ? record['plant_name_en'] : record['plant_name_ar'],
              ]) ??
              '';
  }

  String get _diagnosis {
    final name = _firstNonEmpty([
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
    if (name != null) return name;
    final displayName = _firstNonEmpty([record['display_name']]);
    if (displayName != null) {
      final plantPrefix = _plantName;
      if (plantPrefix.isNotEmpty) {
        for (final separator in [' · ', ' - ', ' – ', ': ']) {
          final prefix = '$plantPrefix$separator';
          if (displayName.startsWith(prefix)) {
            return displayName.substring(prefix.length).trim();
          }
        }
      }
      return displayName;
    }
    return _firstNonEmpty([record['disease_raw_key']])?.replaceAll('_', ' ') ??
        '';
  }

  String get _notes => _joinedText([
    record['notes'],
    record['observations'],
    record['user_notes'],
    record['farmer_notes'],
  ]);

  List<MapEntry<String, String>> get _generatedDetails {
    final details = <MapEntry<String, String>>[];
    final seenValues = <String>{};

    void add(String label, Iterable<dynamic> values) {
      final value = _joinedText(values);
      if (value.isNotEmpty && seenValues.add(value)) {
        details.add(MapEntry(label, value));
      }
    }

    add(isArabic ? 'تفاصيل المرض' : 'Disease details', [
      record['disease_description'],
      record['description'],
    ]);
    add(isArabic ? 'تحليل الملاحظة' : 'Note analysis', [
      record['note_analysis'],
    ]);
    add(isArabic ? 'الإرشادات الزراعية' : 'Agricultural guidance', [
      record['note_guidance'],
      record['guidance'],
    ]);
    add(isArabic ? 'التوصية' : 'Recommendation', [
      record['smart_note_recommendation'],
      record['recommendation'],
      record['advice'],
    ]);
    add(isArabic ? 'السماد الموصى به' : 'Recommended fertilizer', [
      record['fertilizer'],
      record['fertilizer_advice'],
    ]);
    add(isArabic ? 'العلاجات والإجراءات' : 'Treatments and actions', [
      record['treatments'],
      record['treatment'],
    ]);
    return details;
  }

  String get _noteCategory =>
      _firstNonEmpty([
        record['note_category'],
        record['observation_category'],
      ]) ??
      '';

  String get _performedBy =>
      _firstNonEmpty([
        record['created_by_name'],
        record['createdByName'],
        record['performed_by_name'],
        record['user_name'],
        record['userName'],
        record['performed_by'],
        if (record['user'] is Map) (record['user'] as Map)['name'],
      ]) ??
      (isArabic ? 'غير معروف' : 'Unknown');

  DateTime? get _diagnosisDate {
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

  @override
  Widget build(BuildContext context) {
    final date = _diagnosisDate;
    return Directionality(
      textDirection: isArabic ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        backgroundColor: TerraTheme.pageBackground(context),
        appBar: AppBar(
          title: Text(isArabic ? 'تفاصيل التشخيص' : 'Diagnosis details'),
          backgroundColor: Colors.transparent,
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: SizedBox(height: 240, child: _buildPlantImage(context)),
            ),
            const SizedBox(height: 22),
            Text(
              isArabic ? 'النبات' : 'Plant',
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              _plantName.isEmpty
                  ? (isArabic ? 'نبات غير محدد' : 'Plant not specified')
                  : _plantName,
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurface,
                fontSize: 17,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              isArabic ? 'التشخيص' : 'Diagnosis',
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              _diagnosis.isEmpty
                  ? (isArabic ? 'التشخيص غير متوفر' : 'Diagnosis unavailable')
                  : _diagnosis,
              style: TextStyle(
                color: Theme.of(context).colorScheme.primary,
                fontSize: 21,
                fontWeight: FontWeight.bold,
              ),
            ),
            if (_notes.isNotEmpty) ...[
              const SizedBox(height: 20),
              _DetailSection(
                label: isArabic ? 'ملاحظاتك' : 'Your notes',
                value: _notes,
                icon: Icons.notes_rounded,
              ),
            ],
            for (final section in _generatedDetails) ...[
              const SizedBox(height: 16),
              _DetailSection(
                label: section.key,
                value: section.value,
                icon: Icons.lightbulb_outline_rounded,
              ),
            ],
            if (_noteCategory.isNotEmpty) ...[
              const SizedBox(height: 16),
              _DetailSection(
                label: isArabic ? 'فئة الملاحظة' : 'Observation category',
                value: _noteCategory,
                icon: Icons.label_outline_rounded,
              ),
            ],
            const SizedBox(height: 20),
            _MetadataRow(
              icon: Icons.person_outline_rounded,
              label: isArabic ? 'شُخّص بواسطة' : 'Diagnosed by',
              value: _performedBy,
            ),
            const SizedBox(height: 12),
            _MetadataRow(
              icon: Icons.calendar_today_rounded,
              label: isArabic ? 'تاريخ التشخيص' : 'Diagnosis date',
              value: date == null
                  ? (isArabic ? 'التاريخ غير متوفر' : 'Date unavailable')
                  : _formatDate(date),
            ),
          ],
        ),
      ),
    );
  }

  String _localizedValue(String arabicKey, String englishKey) {
    return _firstNonEmpty([
          isArabic ? record[arabicKey] : record[englishKey],
          isArabic ? record[englishKey] : record[arabicKey],
        ]) ??
        '';
  }

  Widget _buildPlantImage(BuildContext context) {
    final imageUrl = _firstNonEmpty([
      record['image_url'],
      record['imageUrl'],
      record['plant_image_url'],
      record['captured_image_url'],
    ]);
    if (imageUrl != null) {
      return Image.network(
        imageUrl,
        width: double.infinity,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) =>
            _imagePlaceholder(context),
      );
    }

    final imagePath = _firstNonEmpty([
      record['image_path'],
      record['local_image_path'],
    ]);
    if (imagePath != null) {
      return Image.file(
        File(imagePath),
        width: double.infinity,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) =>
            _imagePlaceholder(context),
      );
    }
    return _imagePlaceholder(context);
  }

  Widget _imagePlaceholder(BuildContext context) {
    return Container(
      width: double.infinity,
      color: TerraTheme.raisedSurfaceColor(context),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.image_not_supported_outlined,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
            size: 38,
          ),
          const SizedBox(height: 8),
          Text(
            isArabic
                ? 'لم تُحفظ صورة لهذا التشخيص'
                : 'No image was saved for this diagnosis',
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }

  String _formatDate(DateTime date) {
    final local = date.toLocal();
    final day = local.day.toString().padLeft(2, '0');
    final month = local.month.toString().padLeft(2, '0');
    final hour = local.hour.toString().padLeft(2, '0');
    final minute = local.minute.toString().padLeft(2, '0');
    return '$day/$month/${local.year} • $hour:$minute';
  }

  String? _firstNonEmpty(Iterable<dynamic> values) {
    for (final value in values) {
      if (value is String && value.trim().isNotEmpty) return value.trim();
    }
    return null;
  }

  String _joinedText(Iterable<dynamic> values) {
    final parts = <String>[];
    for (final value in values) {
      final text = _text(value);
      if (text.isNotEmpty && !parts.contains(text)) parts.add(text);
    }
    return parts.join('\n\n');
  }

  String _text(dynamic value) {
    if (value is String) return value.trim();
    if (value is Iterable) {
      return value
          .map((item) => item.toString().trim())
          .where((item) => item.isNotEmpty)
          .map((item) => '• $item')
          .join('\n');
    }
    return '';
  }
}

class _DetailSection extends StatelessWidget {
  const _DetailSection({
    required this.label,
    required this.value,
    required this.icon,
  });

  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: TerraTheme.surfaceColor(context),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: TerraTheme.borderColor(context)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 19, color: Theme.of(context).colorScheme.primary),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.primary,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  value,
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurface,
                    fontSize: 14,
                    height: 1.45,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MetadataRow extends StatelessWidget {
  const _MetadataRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(
          icon,
          size: 18,
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurface,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
