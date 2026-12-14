import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class DiseaseGuidanceResult {
  const DiseaseGuidanceResult({
    this.summary,
    this.articleUrl,
    this.commonName,
    this.fertilizer,
    this.treatments,
    this.isOnline = false,
    this.isCached = false,
  });

  final String? summary;
  final String? articleUrl;
  final String? commonName;
  final String? fertilizer;
  final List<String>? treatments;
  final bool isOnline;
  final bool isCached;
}

class DiseaseGuidanceService {
  const DiseaseGuidanceService({
    http.Client? client,
    this.timeout = const Duration(seconds: 4),
  }) : _client = client;

  static const Map<String, String> _articleTitles = {
    'citrus_Sooty Mould': 'Sooty mold',
    'citrus_citrus_canker': 'Citrus canker',
    'olive_peacock_spot': 'Peacock spot',
    'potato_Early_Blight': 'Alternaria solani',
    'potato_Late_blight': 'Phytophthora infestans',
    'tomato_early_blight': 'Alternaria solani',
    'tomato_late_blight': 'Phytophthora infestans',
    'wheat_Brown_Rust': 'Wheat leaf rust',
    'wheat_yellow_rust': 'Stripe rust',
  };

  static const Map<String, String> _arabicArticleTitles = {
    'citrus_Sooty Mould': 'العفن الأسود',
    'citrus_citrus_canker': 'تقرح الحمضيات',
    'olive_peacock_spot': 'عين الطاووس (مرض نباتي)',
    'potato_Early_Blight': 'لفحة مبكرة',
    'potato_Late_blight': 'لفحة متأخرة',
    'tomato_early_blight': 'لفحة مبكرة',
    'tomato_late_blight': 'لفحة متأخرة',
    'wheat_Brown_Rust': 'صدأ الأوراق',
    'wheat_yellow_rust': 'صدأ مخطط',
  };

  static const Map<String, String> _commonNamesEn = {
    'citrus_Sooty Mould': 'Sooty mold',
    'citrus_citrus_canker': 'Citrus canker',
    'citrus_healthy': 'Healthy citrus',
    'olive_healthy': 'Healthy olive',
    'olive_peacock_spot': 'Peacock spot',
    'potato_Early_Blight': 'Early blight',
    'potato_Late_blight': 'Late blight',
    'potato_healthy': 'Healthy potato',
    'tomato_early_blight': 'Early blight',
    'tomato_healthy': 'Healthy tomato',
    'tomato_late_blight': 'Late blight',
    'wheat_Brown_Rust': 'Brown rust',
    'wheat_healthy': 'Healthy wheat',
    'wheat_yellow_rust': 'Yellow rust',
  };

  static const Map<String, String> _commonNamesAr = {
    'citrus_Sooty Mould': 'الهباب الأسود',
    'citrus_citrus_canker': 'تقرح الحمضيات',
    'citrus_healthy': 'حمضيات سليمة',
    'olive_healthy': 'زيتون سليم',
    'olive_peacock_spot': 'تبقع عين الطاووس',
    'potato_Early_Blight': 'اللفحة المبكرة',
    'potato_Late_blight': 'اللفحة المتأخرة',
    'potato_healthy': 'بطاطا سليمة',
    'tomato_early_blight': 'اللفحة المبكرة',
    'tomato_healthy': 'بندورة سليمة',
    'tomato_late_blight': 'اللفحة المتأخرة',
    'wheat_Brown_Rust': 'الصدأ البني',
    'wheat_healthy': 'قمح سليم',
    'wheat_yellow_rust': 'الصدأ الأصفر',
  };

  // Used only when a live article has no explicit nutrient recommendation.
  static const Map<String, String> _onlineNutritionFallbackEn = {
    'citrus_Sooty Mould':
        'Chelated iron and zinc to support healthy new leaf growth.',
    'citrus_citrus_canker':
        'Balanced NPK with moderate nitrogen to support recovery without excess soft growth.',
    'olive_peacock_spot':
        'Potassium-focused balanced feeding to support leaf strength; avoid excess late nitrogen.',
    'potato_Early_Blight':
        'Balanced NPK with adequate potassium to support leaf and tuber resilience.',
    'potato_Late_blight':
        'Balanced potassium nutrition; avoid excess quick-release nitrogen during infection.',
    'tomato_early_blight':
        'Balanced NPK with potassium and calcium to support healthy leaf tissue.',
    'tomato_late_blight':
        'Balanced NPK; avoid excess quick-release nitrogen during infection.',
    'wheat_Brown_Rust':
        'Balanced phosphate and potash; avoid excessive late nitrogen.',
    'wheat_yellow_rust':
        'Balanced potassium nutrition; avoid excess nitrogen to support stronger leaf tissue.',
  };

  static const Map<String, String> _onlineNutritionFallbackAr = {
    'citrus_Sooty Mould': 'حديد وزنك مخلبان لدعم نمو الأوراق الجديدة السليمة.',
    'citrus_citrus_canker':
        'سماد NPK متوازن مع نيتروجين معتدل لدعم التعافي دون نمو غض زائد.',
    'olive_peacock_spot':
        'تسميد متوازن يركز على البوتاسيوم لدعم قوة الأوراق، مع تجنب الإفراط في النيتروجين المتأخر.',
    'potato_Early_Blight':
        'سماد NPK متوازن مع بوتاسيوم كافٍ لدعم متانة الأوراق والدرنات.',
    'potato_Late_blight':
        'تغذية متوازنة بالبوتاسيوم مع تجنب الإفراط في النيتروجين سريع الامتصاص أثناء الإصابة.',
    'tomato_early_blight':
        'سماد NPK متوازن مع البوتاسيوم والكالسيوم لدعم سلامة أنسجة الأوراق.',
    'tomato_late_blight':
        'سماد NPK متوازن مع تجنب الإفراط في النيتروجين سريع الامتصاص أثناء الإصابة.',
    'wheat_Brown_Rust':
        'تسميد متوازن بالفوسفات والبوتاسيوم مع تجنب الإفراط في النيتروجين المتأخر.',
    'wheat_yellow_rust':
        'تغذية متوازنة بالبوتاسيوم مع تجنب الإفراط في النيتروجين لدعم متانة الأوراق.',
  };

  final http.Client? _client;
  final Duration timeout;

  static String? commonNameFor(String diseaseClass, {bool isArabic = false}) {
    final names = isArabic ? _commonNamesAr : _commonNamesEn;
    final normalized = _normalize(diseaseClass);
    for (final entry in names.entries) {
      if (_normalize(entry.key) == normalized) return entry.value;
    }
    return null;
  }

  Future<DiseaseGuidanceResult> lookup(
    String diseaseClass, {
    bool isArabic = false,
  }) async {
    final commonName = commonNameFor(diseaseClass, isArabic: isArabic);
    final articleTitle = _articleTitleFor(diseaseClass, isArabic: isArabic);
    if (articleTitle == null) {
      return DiseaseGuidanceResult(commonName: commonName);
    }

    final cacheKey = _cacheKey(diseaseClass, isArabic: isArabic);
    final cached = await _readCache(cacheKey, commonName: commonName);
    final locale = isArabic ? 'ar' : 'en';
    final uri = Uri.https('$locale.wikipedia.org', '/w/api.php', {
      'action': 'query',
      'prop': 'extracts',
      'explaintext': '1',
      'exsectionformat': 'plain',
      'redirects': '1',
      'titles': articleTitle,
      'format': 'json',
      'formatversion': '2',
    });
    final client = _client ?? http.Client();

    try {
      final response = await client
          .get(
            uri,
            headers: const {
              'Accept': 'application/json',
              'User-Agent': 'TerraLogic/1.0 (plant disease information)',
            },
          )
          .timeout(timeout);
      if (response.statusCode != 200) {
        return cached ?? DiseaseGuidanceResult(commonName: commonName);
      }

      final payload = jsonDecode(response.body);
      if (payload is! Map<String, dynamic>) {
        return cached ?? DiseaseGuidanceResult(commonName: commonName);
      }

      final extract = _pageExtract(payload);
      if (extract is! String || extract.trim().isEmpty) {
        return cached ?? DiseaseGuidanceResult(commonName: commonName);
      }
      if (isArabic && !_containsArabicText(extract)) {
        return cached ?? DiseaseGuidanceResult(commonName: commonName);
      }

      final summary = _limitSummary(_leadParagraph(extract));
      final fertilizer =
          _extractFertilizer(extract, isArabic: isArabic) ??
          _onlineNutritionFallbackFor(diseaseClass, isArabic: isArabic);
      final treatments = _extractTreatments(extract, isArabic: isArabic);
      if (summary.isEmpty || fertilizer == null || treatments == null) {
        return cached ?? DiseaseGuidanceResult(commonName: commonName);
      }

      final result = DiseaseGuidanceResult(
        summary: summary,
        articleUrl: _fallbackArticleUrl(articleTitle, locale: locale),
        commonName: commonName,
        fertilizer: fertilizer,
        treatments: treatments,
        isOnline: true,
      );
      await _writeCache(cacheKey, result);
      return result;
    } on Object {
      return cached ?? DiseaseGuidanceResult(commonName: commonName);
    } finally {
      if (_client == null) client.close();
    }
  }

  static String? _articleTitleFor(
    String diseaseClass, {
    required bool isArabic,
  }) {
    final normalized = _normalize(diseaseClass);
    final titles = isArabic ? _arabicArticleTitles : _articleTitles;
    for (final entry in titles.entries) {
      if (_normalize(entry.key) == normalized) return entry.value;
    }
    return null;
  }

  static String? _onlineNutritionFallbackFor(
    String diseaseClass, {
    required bool isArabic,
  }) {
    final fallbacks = isArabic
        ? _onlineNutritionFallbackAr
        : _onlineNutritionFallbackEn;
    final normalized = _normalize(diseaseClass);
    for (final entry in fallbacks.entries) {
      if (_normalize(entry.key) == normalized) return entry.value;
    }
    return null;
  }

  static String _normalize(String value) =>
      value.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');

  static String _cacheKey(String diseaseClass, {required bool isArabic}) =>
      'plant_disease_guidance_${isArabic ? 'ar' : 'en'}_${_normalize(diseaseClass)}';

  static bool _containsArabicText(String value) =>
      RegExp(r'[\u0600-\u06FF]').hasMatch(value);

  static String? _pageExtract(Map<String, dynamic> payload) {
    final directExtract = payload['extract'];
    if (directExtract is String) return directExtract;

    final query = payload['query'];
    if (query is! Map<String, dynamic>) return null;
    final pages = query['pages'];
    if (pages is List) {
      for (final page in pages) {
        if (page is Map<String, dynamic> && page['extract'] is String) {
          return page['extract'] as String;
        }
      }
    } else if (pages is Map<String, dynamic>) {
      for (final page in pages.values) {
        if (page is Map<String, dynamic> && page['extract'] is String) {
          return page['extract'] as String;
        }
      }
    }
    return null;
  }

  static String _leadParagraph(String extract) {
    final paragraph = <String>[];
    for (final rawLine in extract.split(RegExp(r'\r?\n'))) {
      final line = rawLine.trim();
      if (line.isEmpty) {
        if (paragraph.isNotEmpty) break;
        continue;
      }
      if (paragraph.isNotEmpty && _isSectionHeading(line)) break;
      paragraph.add(line);
    }
    return paragraph.join(' ');
  }

  static String? _extractFertilizer(String extract, {required bool isArabic}) {
    final points = <String>[];
    for (final sentence in _sentences(extract)) {
      if (_hasNutritionRecommendation(sentence, isArabic: isArabic)) {
        _addUnique(points, _cleanPoint(sentence));
      }
      if (points.length == 2) break;
    }
    if (points.isEmpty) return null;
    return _limitSummary(points.join(' '));
  }

  static List<String>? _extractTreatments(
    String extract, {
    required bool isArabic,
  }) {
    final points = <String>[];
    var inManagementSection = false;
    for (final rawLine in extract.split(RegExp(r'\r?\n'))) {
      final line = rawLine.trim();
      if (line.isEmpty) continue;

      final unbulleted = line.replaceFirst(RegExp(r'^[*#•\-]\s*'), '');
      final bullet = unbulleted != line;
      if (!bullet && _isSectionHeading(line)) {
        inManagementSection = _isManagementHeading(line);
        continue;
      }

      for (final sentence in _sentences(unbulleted)) {
        if ((inManagementSection && bullet) ||
            _hasTreatmentTerms(sentence, isArabic: isArabic)) {
          _addUnique(points, _cleanPoint(sentence));
          if (points.length == 4) return points;
        }
      }
    }
    return points.isEmpty ? null : points;
  }

  static Iterable<String> _sentences(String text) => text
      .split(RegExp(r'(?<=[.!?؟。])\s+'))
      .map((sentence) => sentence.trim())
      .where((sentence) => sentence.isNotEmpty);

  static bool _isSectionHeading(String line) =>
      line.length <= 90 &&
      !RegExp(r'[.!?؟。]$').hasMatch(line) &&
      !line.startsWith('*') &&
      !line.startsWith('#');

  static bool _isManagementHeading(String heading) => RegExp(
    r'\b(management|control|treatment|prevention|protective measures)\b|'
    r'(مكافحة|إدارة|علاج|وقاية)',
    caseSensitive: false,
  ).hasMatch(heading);

  static bool _hasNutritionTerms(
    String text, {
    required bool isArabic,
  }) => RegExp(
    isArabic
        ? r'(سماد|تسميد|تغذية|عناصر غذائية|نيتروجين|فوسفور|بوتاسيوم|كالسيوم|مغنيسيوم|حديد|زنك|بورون|كمبوست)'
        : r'\b(fertili[sz]er|nutrition|nutrient|nitrogen|phosphorus|phosphate|potassium|potash|calcium|magnesium|zinc|iron|boron|manure|compost|NPK)\b',
    caseSensitive: false,
  ).hasMatch(text);

  static bool _hasNutritionRecommendation(
    String text, {
    required bool isArabic,
  }) =>
      _hasNutritionTerms(text, isArabic: isArabic) &&
      RegExp(
        isArabic
            ? r'(يوصى|ينصح|استخدم|استخدام|إضافة|أضف|تسميد|يدعم|تقوية|تقليل|تجنب|يقلل|يزيد|قد يساهم|مقاومة)'
            : r'\b(recommend\w*|apply|use|maintain|balanced|adequate|support\w*|strengthen\w*|reduce\w*|avoid|increase|can lower|can reduce|help\w*)\b',
        caseSensitive: false,
      ).hasMatch(text);

  static bool _hasTreatmentTerms(
    String text, {
    required bool isArabic,
  }) => RegExp(
    isArabic
        ? r'(مكافحة|علاج|وقاية|رش|مبيد|تقليم|إزالة|تدوير المحاصيل|الري|التخلص من|زراعة أصناف مقاومة)'
        : r'\b(control|management|treatment|prevent|fungicide|spray|remove|destroy|rotate|irrigat|prun|sanitation|resistant|mulch|avoid|apply|clear)\w*\b',
    caseSensitive: false,
  ).hasMatch(text);

  static String _cleanPoint(String value) {
    final cleaned = value
        .replaceFirst(RegExp(r'^[*#•\-]\s*'), '')
        .replaceAll(RegExp(r'\[\d+\]'), '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    if (cleaned.length <= 220) return cleaned;
    return '${cleaned.substring(0, 220).trimRight()}…';
  }

  static void _addUnique(List<String> values, String value) {
    if (value.isNotEmpty && !values.contains(value)) values.add(value);
  }

  static String _limitSummary(String summary) {
    var trimmed = summary.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (trimmed.length > 300) {
      trimmed = '${trimmed.substring(0, 300).trimRight()}…';
    }
    return trimmed;
  }

  static String _fallbackArticleUrl(
    String articleTitle, {
    required String locale,
  }) =>
      'https://$locale.wikipedia.org/wiki/'
      '${Uri.encodeComponent(articleTitle.replaceAll(' ', '_'))}';

  static Future<DiseaseGuidanceResult?> _readCache(
    String key, {
    String? commonName,
  }) async {
    try {
      final preferences = await SharedPreferences.getInstance();
      final stored = preferences.getString(key);
      if (stored == null) return null;

      final decoded = jsonDecode(stored);
      if (decoded is! Map<String, dynamic>) return null;
      final summary = decoded['summary'];
      final articleUrl = decoded['articleUrl'];
      final fertilizer = decoded['fertilizer'];
      final treatments = decoded['treatments'];
      if (summary is! String || summary.trim().isEmpty) return null;
      return DiseaseGuidanceResult(
        summary: summary,
        articleUrl: articleUrl is String ? articleUrl : null,
        commonName: commonName,
        fertilizer: fertilizer is String ? fertilizer : null,
        treatments: treatments is List
            ? treatments.whereType<String>().toList()
            : null,
        isCached: true,
      );
    } on Object {
      return null;
    }
  }

  static Future<void> _writeCache(
    String key,
    DiseaseGuidanceResult result,
  ) async {
    try {
      final preferences = await SharedPreferences.getInstance();
      await preferences.setString(
        key,
        jsonEncode({
          'summary': result.summary,
          'articleUrl': result.articleUrl,
          'fertilizer': result.fertilizer,
          'treatments': result.treatments,
        }),
      );
    } on Object catch (error, stackTrace) {
      debugPrint('Could not cache plant disease guidance: $error\n$stackTrace');
    }
  }
}
