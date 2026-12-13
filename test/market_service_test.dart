import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:terralogic/features/weather_climate/data/market_service.dart';

const _rssFeed = '''
<rss xmlns:media="http://search.yahoo.com/mrss/">
  <channel>
    <item>
      <title>تطورات الزراعة في الأردن - مصدر إخباري</title>
      <source url="https://publisher.example">مصدر إخباري</source>
      <category>أخبار السوق</category>
      <link>https://publisher.example/article</link>
      <pubDate>Sun, 13 Dec 2026 10:30:00 GMT</pubDate>
      <description><![CDATA[<p>ملخص الخبر من المصدر.</p>]]></description>
      <media:content url="https://publisher.example/article.jpg" medium="image" />
    </item>
  </channel>
</rss>
''';

const _relativeImageFeed = '''
<rss>
  <channel>
    <item>
      <title>خبر زراعي - مصدر إخباري</title>
      <source url="https://publisher.example">مصدر إخباري</source>
      <link>https://news.google.com/rss/articles/article-id</link>
      <description><![CDATA[
        <img data-srcset="/images/story-small.jpg 1x, //cdn.publisher.example/story-large.jpg 2x">
      ]]></description>
    </item>
  </channel>
</rss>
''';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('parses source details and actual RSS image media', () async {
    final client = MockClient(
      (_) async => http.Response.bytes(
        utf8.encode(_rssFeed),
        200,
        headers: {'content-type': 'application/rss+xml; charset=utf-8'},
      ),
    );
    addTearDown(client.close);

    final result = await MarketService(
      client: client,
    ).fetchMarketNewsWithCache();

    expect(result.isOffline, isFalse);
    expect(result.articles, hasLength(1));
    expect(result.articles.single['title'], 'تطورات الزراعة في الأردن');
    expect(result.articles.single['source'], 'مصدر إخباري');
    expect(result.articles.single['category'], 'أخبار السوق');
    expect(result.articles.single['source_url'], 'https://publisher.example');
    expect(result.articles.single['published_at'], contains('13 Dec 2026'));
    expect(result.articles.single['description'], 'ملخص الخبر من المصدر.');
    expect(
      result.articles.single['image_url'],
      'https://publisher.example/article.jpg',
    );
    expect(result.articles.single['link'], 'https://publisher.example/article');
  });

  test('returns the last cached feed when the network request fails', () async {
    final onlineClient = MockClient(
      (_) async => http.Response.bytes(
        utf8.encode(_rssFeed),
        200,
        headers: {'content-type': 'application/rss+xml; charset=utf-8'},
      ),
    );
    addTearDown(onlineClient.close);
    final onlineResult = await MarketService(
      client: onlineClient,
    ).fetchMarketNewsWithCache();
    expect(onlineResult.isOffline, isFalse);

    final offlineClient = MockClient(
      (_) async => http.Response('unavailable', 503),
    );
    addTearDown(offlineClient.close);
    final offlineResult = await MarketService(
      client: offlineClient,
    ).fetchMarketNewsWithCache();

    expect(offlineResult.isOffline, isTrue);
    expect(offlineResult.articles, onlineResult.articles);
    expect(
      offlineResult.articles.single['image_url'],
      'https://publisher.example/article.jpg',
    );
  });

  test(
    'normalizes lazy-loaded relative image URLs from article markup',
    () async {
      final client = MockClient(
        (_) async => http.Response.bytes(
          utf8.encode(_relativeImageFeed),
          200,
          headers: {'content-type': 'application/rss+xml; charset=utf-8'},
        ),
      );
      addTearDown(client.close);

      final result = await MarketService(
        client: client,
      ).fetchMarketNewsWithCache();

      expect(result.isOffline, isFalse);
      expect(
        result.articles.single['image_url'],
        'https://cdn.publisher.example/story-large.jpg',
      );
    },
  );
}
