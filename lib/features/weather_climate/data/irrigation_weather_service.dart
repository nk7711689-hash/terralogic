import 'dart:convert';

import 'package:http/http.dart' as http;

class CurrentWeatherConditions {
  const CurrentWeatherConditions({
    required this.temperatureCelsius,
    required this.humidityPercent,
    required this.windSpeedKmh,
  });

  final double temperatureCelsius;
  final int humidityPercent;
  final double windSpeedKmh;
}

enum IrrigationAdviceType { highWind, hotDry, hot, dry, moderate }

class IrrigationAdvice {
  const IrrigationAdvice({
    required this.type,
    required this.titleArabic,
    required this.titleEnglish,
    required this.messageArabic,
    required this.messageEnglish,
  });

  final IrrigationAdviceType type;
  final String titleArabic;
  final String titleEnglish;
  final String messageArabic;
  final String messageEnglish;

  String title(bool isArabic) => isArabic ? titleArabic : titleEnglish;

  String message(bool isArabic) => isArabic ? messageArabic : messageEnglish;
}

class IrrigationWeatherService {
  const IrrigationWeatherService({http.Client? client}) : _client = client;

  final http.Client? _client;

  Future<CurrentWeatherConditions> fetchCurrentWeather({
    required double latitude,
    required double longitude,
  }) async {
    final uri = Uri.https('api.open-meteo.com', '/v1/forecast', {
      'latitude': latitude.toString(),
      'longitude': longitude.toString(),
      'current': 'temperature_2m,relative_humidity_2m,wind_speed_10m',
      'wind_speed_unit': 'kmh',
      'timezone': 'auto',
    });
    final response = await (_client?.get(uri) ?? http.get(uri)).timeout(
      const Duration(seconds: 10),
    );
    if (response.statusCode != 200) {
      throw FormatException('Open-Meteo returned HTTP ${response.statusCode}');
    }

    final payload = jsonDecode(response.body);
    if (payload is! Map<String, dynamic> ||
        payload['current'] is! Map<String, dynamic>) {
      throw const FormatException('Open-Meteo response has no current data');
    }
    final current = payload['current'] as Map<String, dynamic>;
    final temperature = _readNumber(current, 'temperature_2m');
    final humidity = _readNumber(current, 'relative_humidity_2m');
    final windSpeed = _readNumber(current, 'wind_speed_10m');
    if (humidity < 0 || humidity > 100 || windSpeed < 0) {
      throw const FormatException('Open-Meteo returned invalid weather values');
    }

    return CurrentWeatherConditions(
      temperatureCelsius: temperature,
      humidityPercent: humidity.round(),
      windSpeedKmh: windSpeed,
    );
  }

  static double _readNumber(Map<String, dynamic> data, String key) {
    final value = data[key];
    if (value is! num || !value.toDouble().isFinite) {
      throw FormatException('Open-Meteo response is missing $key');
    }
    return value.toDouble();
  }

  static IrrigationAdvice adviceFor(CurrentWeatherConditions weather) {
    if (weather.windSpeedKmh >= 25) {
      return const IrrigationAdvice(
        type: IrrigationAdviceType.highWind,
        titleArabic: 'تجنّب الري بالرش مع الرياح القوية',
        titleEnglish: 'Avoid sprinkler irrigation in strong winds',
        messageArabic:
            'الرياح قد تسبب انجراف المياه. انتظر هدوءها، أو استخدم الري بالتنقيط عند الحاجة.',
        messageEnglish:
            'Wind can cause water drift. Wait for calmer conditions or use drip irrigation if needed.',
      );
    }
    if (weather.temperatureCelsius >= 32 && weather.humidityPercent <= 35) {
      return const IrrigationAdvice(
        type: IrrigationAdviceType.hotDry,
        titleArabic: 'الطقس حار وجاف',
        titleEnglish: 'Hot and dry weather',
        messageArabic:
            'افحص رطوبة التربة، وإذا احتاج النبات للري فاختر الصباح الباكر لتقليل الفقد بالتبخر.',
        messageEnglish:
            'Check soil moisture. If plants need water, choose early morning to reduce evaporation.',
      );
    }
    if (weather.temperatureCelsius >= 32) {
      return const IrrigationAdvice(
        type: IrrigationAdviceType.hot,
        titleArabic: 'الطقس حار',
        titleEnglish: 'Hot weather',
        messageArabic:
            'تجنّب الري وقت ذروة الحرارة. افحص رطوبة التربة واختر الصباح الباكر عند الحاجة.',
        messageEnglish:
            'Avoid watering during peak heat. Check soil moisture and choose early morning if needed.',
      );
    }
    if (weather.humidityPercent <= 30) {
      return const IrrigationAdvice(
        type: IrrigationAdviceType.dry,
        titleArabic: 'الرطوبة منخفضة',
        titleEnglish: 'Low humidity',
        messageArabic:
            'راقب رطوبة التربة، واسقِ صباحاً فقط إذا احتاج النبات إلى الماء.',
        messageEnglish:
            'Monitor soil moisture and water in the morning only if plants need it.',
      );
    }
    return const IrrigationAdvice(
      type: IrrigationAdviceType.moderate,
      titleArabic: 'الظروف مناسبة',
      titleEnglish: 'Conditions are moderate',
      messageArabic:
          'لا تظهر حاجة ملحّة من الطقس وحده. افحص رطوبة التربة واسقِ صباحاً عند الحاجة.',
      messageEnglish:
          'Weather alone shows no urgent need. Check soil moisture and water in the morning if needed.',
    );
  }
}
