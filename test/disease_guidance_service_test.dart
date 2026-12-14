import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:terralogic/features/ai_plant_doctor/data/disease_guidance_service.dart';

Map<String, dynamic> _wikipediaResponse(String extract) => {
  'query': {
    'pages': [
      {'pageid': 42, 'title': 'Disease guidance', 'extract': extract},
    ],
  },
};

const _earlyBlightExtract =
    'Alternaria solani causes early blight with dark leaf spots. '
    '\n\nNutritional information\n'
    'High levels of nitrogen, moderate potassium and low phosphorus '
    'can reduce susceptibility.\n\n'
    'Management\nCultural control\n'
    '* Rotate to a non-solanaceous crop for at least three years.\n'
    '* Water plants in the morning to limit leaf wetness.\n';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test(
    'requests only the mapped disease name and caches online guidance',
    () async {
      late http.Request capturedRequest;
      final client = MockClient((request) async {
        capturedRequest = request;
        return http.Response(
          jsonEncode(_wikipediaResponse(_earlyBlightExtract)),
          200,
        );
      });

      final result = await DiseaseGuidanceService(
        client: client,
      ).lookup('tomato_early_blight');

      expect(capturedRequest.method, 'GET');
      expect(capturedRequest.url.host, 'en.wikipedia.org');
      expect(capturedRequest.url.path, '/w/api.php');
      expect(
        capturedRequest.url.queryParameters['titles'],
        'Alternaria solani',
      );
      expect(capturedRequest.url.queryParameters['prop'], 'extracts');
      expect(capturedRequest.body, isEmpty);
      expect(result.isOnline, isTrue);
      expect(result.summary, contains('Alternaria solani'));
      expect(result.commonName, 'Early blight');
      expect(result.fertilizer, contains('nitrogen'));
      expect(
        result.treatments!.any((point) => point.contains('Rotate')),
        isTrue,
      );
      final preferences = await SharedPreferences.getInstance();
      expect(
        preferences.getString('plant_disease_guidance_en_tomatoearlyblight'),
        isNotNull,
      );
      client.close();
    },
  );

  test('uses cached online guidance when the API is unavailable', () async {
    final onlineClient = MockClient(
      (_) async => http.Response(
        jsonEncode(
          _wikipediaResponse(
            'Citrus canker affects citrus plants.\n\n'
            'Fertilizer\nBalanced nitrogen nutrition supports plant vigor.\n\n'
            'Management\n* Remove infected plant material.\n',
          ),
        ),
        200,
      ),
    );
    await DiseaseGuidanceService(
      client: onlineClient,
    ).lookup('citrus_citrus_canker');
    onlineClient.close();

    final offlineClient = MockClient((_) async => http.Response('', 503));
    final result = await DiseaseGuidanceService(
      client: offlineClient,
    ).lookup('citrus_citrus_canker');
    offlineClient.close();

    expect(result.isOnline, isFalse);
    expect(result.isCached, isTrue);
    expect(result.summary, contains('Citrus canker'));
    expect(result.commonName, 'Citrus canker');
    expect(result.fertilizer, contains('nitrogen'));
    expect(result.treatments!.any((point) => point.contains('Remove')), isTrue);
  });

  test(
    'falls back locally for unsupported classes and timed-out requests',
    () async {
      var requestCount = 0;
      final client = MockClient((_) {
        requestCount++;
        return Completer<http.Response>().future;
      });

      final unsupported = await DiseaseGuidanceService(
        client: client,
        timeout: const Duration(milliseconds: 5),
      ).lookup('tomato_healthy');
      final timedOut = await DiseaseGuidanceService(
        client: client,
        timeout: const Duration(milliseconds: 5),
      ).lookup('wheat_yellow_rust');
      client.close();

      expect(requestCount, 1);
      expect(unsupported.summary, isNull);
      expect(unsupported.isOnline, isFalse);
      expect(unsupported.commonName, 'Healthy tomato');
      expect(timedOut.summary, isNull);
      expect(timedOut.isOnline, isFalse);
      expect(timedOut.commonName, 'Yellow rust');
    },
  );

  test(
    'adds localized online nutrition guidance when the source omits it',
    () async {
      final client = MockClient(
        (_) async => http.Response(
          jsonEncode(
            _wikipediaResponse(
              'Citrus canker affects citrus plants.\n\n'
              'Management\n* Remove infected plant material.\n',
            ),
          ),
          200,
        ),
      );
      final result = await DiseaseGuidanceService(
        client: client,
      ).lookup('citrus_citrus_canker');
      client.close();

      expect(result.isOnline, isTrue);
      expect(result.fertilizer, contains('Balanced NPK'));
      expect(result.fertilizer, contains('moderate nitrogen'));
      expect(
        result.treatments!.any((point) => point.contains('Remove')),
        isTrue,
      );
      expect(result.commonName, 'Citrus canker');
    },
  );

  test(
    'keeps local guidance when online data has no treatment actions',
    () async {
      final client = MockClient(
        (_) async => http.Response(
          jsonEncode(
            _wikipediaResponse(
              'Citrus canker is a bacterial disease of citrus plants.\n\n'
              'Balanced nitrogen nutrition supports plant vigor.',
            ),
          ),
          200,
        ),
      );
      final result = await DiseaseGuidanceService(
        client: client,
      ).lookup('citrus_citrus_canker');
      client.close();

      expect(result.isOnline, isFalse);
      expect(result.summary, isNull);
      expect(result.fertilizer, isNull);
      expect(result.treatments, isNull);
    },
  );

  test(
    'uses Arabic Wikipedia and rejects an English-only Arabic response',
    () async {
      final arabicClient = MockClient((request) async {
        expect(request.url.host, 'ar.wikipedia.org');
        return http.Response.bytes(
          utf8.encode(
            jsonEncode(
              _wikipediaResponse(
                'تقرح الحمضيات مرض بكتيري يسبب بقعاً على الأوراق والثمار.\n\n'
                'التغذية\n'
                'التسميد المتوازن بالبوتاسيوم قد يساهم في تقوية النبات.\n\n'
                'المكافحة\n'
                '* إزالة الأجزاء المصابة والتخلص منها.\n',
              ),
            ),
          ),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      });
      final arabic = await DiseaseGuidanceService(
        client: arabicClient,
      ).lookup('citrus_citrus_canker', isArabic: true);
      expect(arabic.isOnline, isTrue);
      expect(arabic.summary, contains('تقرح الحمضيات'));
      expect(arabic.commonName, 'تقرح الحمضيات');
      expect(arabic.fertilizer, contains('البوتاسيوم'));
      expect(
        arabic.treatments!.any((point) => point.contains('إزالة')),
        isTrue,
      );
      arabicClient.close();

      SharedPreferences.setMockInitialValues({});
      final englishClient = MockClient(
        (_) async => http.Response(
          jsonEncode(
            _wikipediaResponse(
              'Citrus canker is a disease caused by bacteria.',
            ),
          ),
          200,
        ),
      );
      final fallback = await DiseaseGuidanceService(
        client: englishClient,
      ).lookup('citrus_citrus_canker', isArabic: true);
      expect(fallback.summary, isNull);
      expect(fallback.isOnline, isFalse);
      englishClient.close();
    },
  );

  test(
    'uses Arabic online nutrition fallback when the source omits nutrients',
    () async {
      final client = MockClient(
        (_) async => http.Response.bytes(
          utf8.encode(
            jsonEncode(
              _wikipediaResponse(
                'تقرح الحمضيات مرض بكتيري يصيب أوراق الحمضيات.\n\n'
                'المكافحة\n* إزالة الأجزاء المصابة والتخلص منها.\n',
              ),
            ),
          ),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        ),
      );
      final result = await DiseaseGuidanceService(
        client: client,
      ).lookup('citrus_citrus_canker', isArabic: true);
      client.close();

      expect(result.treatments, isNotNull);
      expect(result.isOnline, isTrue);
      expect(result.fertilizer, contains('سماد NPK متوازن'));
      expect(result.fertilizer, contains('نيتروجين معتدل'));
      expect(
        result.treatments!.any((point) => point.contains('إزالة')),
        isTrue,
      );
    },
  );

  test('caps the extra Wikipedia summary for a compact card', () async {
    final client = MockClient(
      (_) async => http.Response(
        jsonEncode(
          _wikipediaResponse(
            '${List.filled(600, 'word').join(' ')}\n\n'
            'Nutrition\nNitrogen and potassium are nutrients.\n\n'
            'Management\n* Remove infected plants.\n',
          ),
        ),
        200,
      ),
    );
    final result = await DiseaseGuidanceService(
      client: client,
    ).lookup('tomato_late_blight');
    client.close();

    expect(result.summary, isNotNull);
    expect(result.summary!.length, lessThanOrEqualTo(301));
  });
}
