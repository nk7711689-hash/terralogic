import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:terralogic/features/weather_climate/data/irrigation_weather_service.dart';

void main() {
  test('fetches current weather from Open-Meteo without an API key', () async {
    final client = MockClient((request) async {
      expect(request.url.host, 'api.open-meteo.com');
      expect(request.url.queryParameters.containsKey('appid'), isFalse);
      expect(
        request.url.queryParameters['current'],
        'temperature_2m,relative_humidity_2m,wind_speed_10m',
      );
      return http.Response(
        jsonEncode({
          'current': {
            'temperature_2m': 34.5,
            'relative_humidity_2m': 29,
            'wind_speed_10m': 8.2,
          },
        }),
        200,
      );
    });
    addTearDown(client.close);

    final weather = await IrrigationWeatherService(
      client: client,
    ).fetchCurrentWeather(latitude: 31.95, longitude: 35.91);

    expect(weather.temperatureCelsius, 34.5);
    expect(weather.humidityPercent, 29);
    expect(weather.windSpeedKmh, 8.2);
  });

  test('wind advice takes priority over hot and dry conditions', () {
    final advice = IrrigationWeatherService.adviceFor(
      const CurrentWeatherConditions(
        temperatureCelsius: 37,
        humidityPercent: 20,
        windSpeedKmh: 28,
      ),
    );

    expect(advice.type, IrrigationAdviceType.highWind);
  });

  test('hot and dry weather recommends early morning after checking soil', () {
    final advice = IrrigationWeatherService.adviceFor(
      const CurrentWeatherConditions(
        temperatureCelsius: 35,
        humidityPercent: 25,
        windSpeedKmh: 8,
      ),
    );

    expect(advice.type, IrrigationAdviceType.hotDry);
    expect(advice.message(true), contains('الصباح الباكر'));
  });
}
