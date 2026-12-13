import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:terralogic/core/agricultural_weather_alerts.dart';
import 'package:terralogic/features/weather_climate/data/irrigation_weather_service.dart';

void main() {
  test('provides at least 50 distinct practical alert messages', () {
    final arabicMessages = AgriculturalWeatherAlertEngine.templates
        .map((template) => template.messageArabic)
        .toSet();

    expect(
      AgriculturalWeatherAlertEngine.templates.length,
      greaterThanOrEqualTo(50),
    );
    expect(arabicMessages.length, greaterThanOrEqualTo(50));
  });

  test(
    'evaluates severe conditions through day three but excludes later days',
    () {
      final today = DateTime(2026, 12, 12);
      final forecasts = [
        _forecast(today, max: 42, min: -1, rain: 35, probability: 80, wind: 55),
        _forecast(today.add(const Duration(days: 3)), max: 39),
        _forecast(today.add(const Duration(days: 4)), max: 45),
      ];

      final alerts = AgriculturalWeatherAlertEngine.evaluate(
        forecasts,
        now: today,
      );

      expect(
        alerts.any((alert) => alert.category == AgriculturalAlertCategory.heat),
        isTrue,
      );
      expect(
        alerts.any((alert) => alert.category == AgriculturalAlertCategory.cold),
        isTrue,
      );
      expect(
        alerts.any((alert) => alert.category == AgriculturalAlertCategory.rain),
        isTrue,
      );
      expect(
        alerts.any((alert) => alert.category == AgriculturalAlertCategory.wind),
        isTrue,
      );
      expect(
        alerts.any(
          (alert) =>
              alert.category == AgriculturalAlertCategory.manager &&
              alert.managerOnly,
        ),
        isTrue,
      );
      expect(
        alerts.any((alert) => alert.category == AgriculturalAlertCategory.task),
        isTrue,
      );
      expect(alerts.every((alert) => alert.forecast.date.day != 16), isTrue);
    },
  );

  test(
    'loads current and four daily values from the Open-Meteo forecast',
    () async {
      final client = MockClient((request) async {
        expect(request.url.host, 'api.open-meteo.com');
        expect(
          request.url.queryParameters['current'],
          'temperature_2m,wind_speed_10m,pressure_msl',
        );
        expect(request.url.queryParameters['forecast_days'], '4');
        return http.Response(
          jsonEncode({
            'current': {
              'time': '2026-07-01T14:00',
              'temperature_2m': 34,
              'wind_speed_10m': 12,
              'pressure_msl': 1000,
            },
            'daily': {
              'time': ['2026-07-01', '2026-07-02'],
              'temperature_2m_max': [32, 35],
              'temperature_2m_min': [18, 19],
              'precipitation_sum': [0, 9],
              'precipitation_probability_max': [0, 70],
              'wind_speed_10m_max': [8, 42],
            },
            'hourly': {
              'time': ['2026-07-01T00:00', '2026-07-01T12:00'],
              'pressure_msl': [1004, 1008],
            },
          }),
          200,
        );
      });
      addTearDown(client.close);

      final forecasts = await IrrigationWeatherService(
        client: client,
      ).fetchAgriculturalForecast(latitude: 31.95, longitude: 35.91);

      expect(forecasts, hasLength(2));
      expect(forecasts.first.maximumTemperatureCelsius, 34);
      expect(forecasts.first.minimumTemperatureCelsius, 18);
      expect(forecasts.first.pressureHpa, closeTo(1004, 0.1));
      expect(forecasts[1].precipitationProbabilityPercent, 70);
      expect(forecasts[1].maximumWindSpeedKmh, 42);
    },
  );
}

AgriculturalWeatherForecastDay _forecast(
  DateTime date, {
  double max = 24,
  double min = 12,
  double rain = 0,
  double probability = 0,
  double wind = 10,
}) {
  return AgriculturalWeatherForecastDay(
    date: date,
    maximumTemperatureCelsius: max,
    minimumTemperatureCelsius: min,
    precipitationMm: rain,
    precipitationProbabilityPercent: probability,
    maximumWindSpeedKmh: wind,
  );
}
