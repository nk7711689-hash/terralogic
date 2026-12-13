import 'dart:convert';
import 'dart:developer' as developer;

import 'package:html/parser.dart' as parser;
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:xml/xml.dart';

class MarketNewsResult {
  const MarketNewsResult({required this.articles, required this.isOffline});

  final List<Map<String, String>> articles;
  final bool isOffline;
}

class MarketService {
  MarketService({http.Client? client}) : _client = client;

  static const _cacheKey = 'market_news_cache_v1';
  static const imageRequestHeaders = <String, String>{
    'User-Agent': 'Mozilla/5.0 (compatible; TerraLogic/1.0)',
  };
  static final _feedUri = Uri.https('news.google.com', '/rss/search', {
    'q': 'الزراعة في الأردن',
    'hl': 'ar',
    'gl': 'JO',
    'ceid': 'JO:ar',
  });

  final http.Client? _client;

  Future<List<Map<String, String>>> fetchMarketNews() async {
    final result = await fetchMarketNewsWithCache();
    return result.articles;
  }

  Future<MarketNewsResult> fetchMarketNewsWithCache() async {
    try {
      final response = await (_client?.get(_feedUri) ?? http.get(_feedUri))
          .timeout(const Duration(seconds: 12));
      if (response.statusCode != 200) {
        throw FormatException(
          'Market news feed returned HTTP ${response.statusCode}',
        );
      }

      final articles = _parseFeed(response.body);
      if (articles.isEmpty) {
        throw const FormatException('Market news feed contained no articles');
      }
      await _saveCache(articles);
      return MarketNewsResult(articles: articles, isOffline: false);
    } catch (error, stackTrace) {
      developer.log(
        'Failed to fetch market news; using cached articles when available',
        name: 'MarketService',
        error: error,
        stackTrace: stackTrace,
      );
      return MarketNewsResult(articles: await _readCache(), isOffline: true);
    }
  }

  List<Map<String, String>> _parseFeed(String body) {
    final document = XmlDocument.parse(body);
    final items = document.findAllElements('item');
    final articles = <Map<String, String>>[];

    for (final item in items.take(7)) {
      final rawTitle = _text(item, 'title');
      final separator = rawTitle.lastIndexOf(' - ');
      final title = separator > 0
          ? rawTitle.substring(0, separator).trim()
          : rawTitle;
      final sourceElement = item.getElement('source');
      final sourceText = sourceElement?.innerText.trim() ?? '';
      final source = sourceText.isNotEmpty
          ? sourceText
          : separator > 0
          ? rawTitle.substring(separator + 3).trim()
          : 'Google News';
      final description = _description(item);
      final imageUrl = _imageUrl(item);
      developer.log(
        'Market article image resolved: title="$title", source="$source", '
        'url="${imageUrl.isEmpty ? '(none)' : imageUrl}"',
        name: 'MarketService',
      );
      articles.add({
        'title': title,
        'source': source,
        'source_url': _httpUrl(sourceElement?.getAttribute('url')),
        'published_at': _text(item, 'pubDate'),
        'description': description,
        'category': _category(item),
        'image_url': imageUrl,
        'link': _httpUrl(_text(item, 'link')),
      });
    }
    return articles;
  }

  String _description(XmlElement item) {
    final encoded = _descriptionMarkup(item);
    if (encoded.isEmpty) return '';
    final fragment = parser.parseFragment(encoded);
    return (fragment.text ?? encoded).replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  String _imageUrl(XmlElement item) {
    final baseUrl = _imageBaseUrl(item);
    for (final element in item.descendantElements) {
      final isMediaImage =
          element.name.namespaceUri == 'http://search.yahoo.com/mrss/' &&
          (element.name.local == 'content' ||
              element.name.local == 'thumbnail');
      final isImageEnclosure =
          element.name.local == 'enclosure' &&
          (element.getAttribute('type')?.toLowerCase().startsWith('image/') ??
              false);
      if (isMediaImage || isImageEnclosure) {
        final url = _normalizeImageUrl(element.getAttribute('url'), baseUrl);
        if (url.isNotEmpty) return url;
      }
    }

    final descriptionMarkup = _descriptionMarkup(item);
    if (descriptionMarkup.isNotEmpty) {
      final fragment = parser.parseFragment(descriptionMarkup);
      for (final image in fragment.querySelectorAll('img')) {
        final candidates = [
          image.attributes['data-original'],
          image.attributes['data-lazy-src'],
          image.attributes['data-src'],
          image.attributes['src'],
          image.attributes['data-srcset'],
          image.attributes['srcset'],
        ];
        for (final candidate in candidates) {
          final url = _normalizeImageUrl(
            _bestSrcsetCandidate(candidate),
            baseUrl,
          );
          if (url.isNotEmpty) return url;
        }
      }

      for (final element in fragment.querySelectorAll('meta, link')) {
        final name =
            (element.attributes['property'] ??
                    element.attributes['name'] ??
                    element.attributes['rel'] ??
                    '')
                .toLowerCase();
        if (name == 'og:image' ||
            name == 'og:image:url' ||
            name == 'twitter:image' ||
            name == 'twitter:image:src' ||
            name == 'image_src') {
          final url = _normalizeImageUrl(
            element.attributes['content'] ?? element.attributes['href'],
            baseUrl,
          );
          if (url.isNotEmpty) return url;
        }
      }
    }

    return '';
  }

  String _imageBaseUrl(XmlElement item) {
    final link = _httpUrl(_text(item, 'link'));
    final linkUri = Uri.tryParse(link);
    if (linkUri != null &&
        linkUri.host.isNotEmpty &&
        linkUri.host != 'news.google.com') {
      return link;
    }
    final sourceUrl = _httpUrl(item.getElement('source')?.getAttribute('url'));
    return sourceUrl.isNotEmpty ? sourceUrl : link;
  }

  String? _bestSrcsetCandidate(String? value) {
    final candidate = value?.trim() ?? '';
    if (candidate.isEmpty) return null;
    if (!candidate.contains(',')) return candidate;
    final entries = candidate
        .split(',')
        .map((entry) => entry.trim().split(RegExp(r'\s+')).first)
        .where((entry) => entry.isNotEmpty);
    return entries.isEmpty ? null : entries.last;
  }

  String _normalizeImageUrl(String? value, String baseUrl) {
    var candidate = value?.trim() ?? '';
    if (candidate.isEmpty) return '';
    candidate = parser.parseFragment(candidate).text?.trim() ?? candidate;
    if (candidate.startsWith('//')) {
      candidate = 'https:$candidate';
    }
    final uri = Uri.tryParse(candidate);
    if (uri == null) return '';
    final baseUri = Uri.tryParse(baseUrl);
    if (!uri.hasScheme &&
        (baseUri == null ||
            (baseUri.scheme != 'http' && baseUri.scheme != 'https') ||
            baseUri.host.isEmpty)) {
      return '';
    }
    final resolved = uri.hasScheme ? uri : baseUri!.resolveUri(uri);
    if ((resolved.scheme != 'http' && resolved.scheme != 'https') ||
        resolved.host.isEmpty) {
      return '';
    }
    return resolved.toString();
  }

  String _descriptionMarkup(XmlElement item) {
    for (final element in item.descendantElements) {
      if (element.name.local == 'encoded' &&
          element.name.namespaceUri ==
              'http://purl.org/rss/1.0/modules/content/') {
        final content = element.innerText.trim();
        if (content.isNotEmpty) return content;
      }
    }
    for (final tag in ['description', 'summary', 'content']) {
      final content = _text(item, tag);
      if (content.isNotEmpty) return content;
    }
    return '';
  }

  String _category(XmlElement item) => item
      .findElements('category')
      .map((category) => category.innerText.trim())
      .where((category) => category.isNotEmpty)
      .toSet()
      .join(' · ');

  String _text(XmlElement element, String tag) =>
      element.getElement(tag)?.innerText.trim() ?? '';

  String _httpUrl(String? value) {
    final candidate = value?.trim() ?? '';
    final uri = Uri.tryParse(candidate);
    if (uri == null ||
        (uri.scheme != 'http' && uri.scheme != 'https') ||
        uri.host.isEmpty) {
      return '';
    }
    return uri.toString();
  }

  Future<void> _saveCache(List<Map<String, String>> articles) async {
    try {
      final preferences = await SharedPreferences.getInstance();
      await preferences.setString(_cacheKey, jsonEncode(articles));
    } catch (error, stackTrace) {
      developer.log(
        'Failed to save market news cache',
        name: 'MarketService',
        error: error,
        stackTrace: stackTrace,
      );
    }
  }

  Future<List<Map<String, String>>> _readCache() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      final cached = preferences.getString(_cacheKey);
      if (cached == null || cached.isEmpty) return [];

      final decoded = jsonDecode(cached);
      if (decoded is! List) {
        throw const FormatException('Cached market news is not a list');
      }
      return decoded
          .whereType<Map>()
          .map(
            (article) => article.map(
              (key, value) => MapEntry(key.toString(), value.toString()),
            ),
          )
          .toList();
    } catch (error, stackTrace) {
      developer.log(
        'Failed to read market news cache',
        name: 'MarketService',
        error: error,
        stackTrace: stackTrace,
      );
      return [];
    }
  }
}
