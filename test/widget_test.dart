// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:terralogic/main.dart';
import 'package:terralogic/shared/widgets/terra_splash_screen.dart';

void main() {
  testWidgets('splash screen renders without entering the auth flow', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const TerraLogicApp());

    expect(find.byType(TerraSplashScreen), findsOneWidget);
    expect(find.byType(Image), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('startup waits for initialization and the splash duration', (
    WidgetTester tester,
  ) async {
    final startup = Completer<void>();
    await tester.pumpWidget(
      TerraLogicApp(initializeStartup: () => startup.future),
    );

    expect(find.byType(TerraSplashScreen), findsOneWidget);
    startup.complete();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 3499));
    expect(find.byType(TerraSplashScreen), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 1));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('splash fits a compact viewport without layout errors', (
    WidgetTester tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(320, 480));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(const MaterialApp(home: TerraSplashScreen()));

    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('startup timeout leaves a visible error instead of hanging', (
    WidgetTester tester,
  ) async {
    final startup = Completer<void>();
    await tester.pumpWidget(
      TerraLogicApp(initializeStartup: () => startup.future),
    );

    await tester.pump(const Duration(seconds: 20));
    expect(find.text('تعذر تهيئة التطبيق. يرجى إعادة فتحه.'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
  });
}
