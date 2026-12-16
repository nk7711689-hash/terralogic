import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:terralogic/features/home/presentation/screens/home_dashboard_screen.dart';

void main() {
  testWidgets('task details show the complete note and author timestamp', (
    tester,
  ) async {
    const note =
        'Irrigate the west field early, inspect every drip line, '
        'record any leaks, and report completed repairs to the farm manager.';

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: TaskDetailsDialog(
            title: 'Morning irrigation',
            description: note,
            authorName: 'Samer',
            timestamp: '14/12/2026 08:15',
            imageUrl: '',
            isArabic: false,
          ),
        ),
      ),
    );

    expect(find.text('Morning irrigation'), findsOneWidget);
    expect(find.text(note), findsOneWidget);
    expect(find.text('Samer'), findsOneWidget);
    expect(find.text('14/12/2026 08:15'), findsOneWidget);
  });
}
