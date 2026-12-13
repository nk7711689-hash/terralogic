import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:terralogic/features/home/presentation/widgets/irrigation_advice_card.dart';
import 'package:terralogic/features/weather_climate/data/irrigation_weather_service.dart';

void main() {
  testWidgets('shows irrigation advice without weather metric boxes', (
    tester,
  ) async {
    final client = MockClient((request) async {
      return http.Response(
        jsonEncode({
          'current': {
            'temperature_2m': 35,
            'relative_humidity_2m': 20,
            'wind_speed_10m': 28,
          },
        }),
        200,
      );
    });
    addTearDown(client.close);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: IrrigationAdviceCard(
              isArabic: true,
              weatherService: IrrigationWeatherService(client: client),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('إرشاد الري اليومي'), findsOneWidget);
    expect(find.text('تجنّب الري بالرش مع الرياح القوية'), findsOneWidget);
    expect(find.textContaining('انتظر هدوءها'), findsOneWidget);
    expect(find.text('الحرارة'), findsNothing);
    expect(find.text('الرطوبة'), findsNothing);
    expect(find.text('الرياح'), findsNothing);
  });
}
