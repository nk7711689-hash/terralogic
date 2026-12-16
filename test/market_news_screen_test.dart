import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:terralogic/features/weather_climate/data/market_service.dart';
import 'package:terralogic/features/weather_climate/presentation/screens/market_news_screen.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('shows selected article details and cached/offline state', (
    tester,
  ) async {
    final client = MockClient((_) async => http.Response('offline', 503));
    addTearDown(client.close);
    final article = {
      'title': 'Full agricultural headline',
      'source': 'Publisher',
      'source_url': 'https://publisher.example',
      'category': 'Market news',
      'published_at': 'Sun, 13 Dec 2026 10:30:00 GMT',
      'description': 'The complete summary supplied by the feed.',
      'image_url': '',
      'link': 'https://publisher.example/article',
    };

    await tester.pumpWidget(
      MaterialApp(
        home: MarketNewsScreen(
          isArabic: false,
          selectedArticle: article,
          marketService: MarketService(client: client),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Full agricultural headline'), findsOneWidget);
    expect(find.text('Publisher'), findsOneWidget);
    expect(find.text('Category: Market news'), findsOneWidget);
    expect(
      find.text('The complete summary supplied by the feed.'),
      findsNothing,
    );
    expect(find.text('Article summary'), findsNothing);
    expect(find.text('Open source article'), findsOneWidget);
    expect(find.textContaining('You are offline'), findsOneWidget);
    expect(
      find.byWidgetPredicate((widget) {
        if (widget is! Image) return false;
        final image = widget.image;
        return image is AssetImage &&
            image.assetName == 'assets/images/news_fallback.jpeg';
      }),
      findsOneWidget,
    );
  });
}
