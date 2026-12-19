import 'dart:developer' as developer;
import 'dart:io' show HttpDate;

import 'package:flutter/material.dart';
import 'package:terralogic/core/terra_theme.dart';
import 'package:terralogic/features/weather_climate/data/market_service.dart';
import 'package:url_launcher/url_launcher.dart';

class MarketNewsScreen extends StatefulWidget {
  const MarketNewsScreen({
    super.key,
    required this.isArabic,
    this.selectedArticle,
    this.marketService,
  });

  final bool isArabic;
  final Map<String, String>? selectedArticle;
  final MarketService? marketService;

  @override
  State<MarketNewsScreen> createState() => _MarketNewsScreenState();
}

class _MarketNewsScreenState extends State<MarketNewsScreen> {
  late final MarketService _marketService;
  late Future<MarketNewsResult> _newsFuture;

  @override
  void initState() {
    super.initState();
    _marketService = widget.marketService ?? MarketService();
    _newsFuture = _marketService.fetchMarketNewsWithCache();
  }

  void _refresh() {
    setState(() {
      _newsFuture = _marketService.fetchMarketNewsWithCache();
    });
  }

  @override
  Widget build(BuildContext context) {
    final isArabic = widget.isArabic;
    return Directionality(
      textDirection: isArabic ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        backgroundColor: TerraTheme.pageBackground(context),
        appBar: AppBar(
          title: Text(
            isArabic ? 'أخبار وأسعار السوق' : 'Market News',
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
          actions: [
            IconButton(
              tooltip: isArabic ? 'تحديث الأخبار' : 'Refresh news',
              onPressed: _refresh,
              icon: const Icon(Icons.refresh_rounded),
            ),
          ],
        ),
        body: FutureBuilder<MarketNewsResult>(
          future: _newsFuture,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(
                child: CircularProgressIndicator(color: TerraTheme.forest),
              );
            }
            if (snapshot.hasError) {
              return _buildLoadError(isArabic);
            }

            final result =
                snapshot.data ??
                const MarketNewsResult(articles: [], isOffline: true);
            final selectedArticle = _findSelectedArticle(result.articles);
            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
              children: [
                if (result.isOffline)
                  _buildOfflineNotice(
                    isArabic,
                    hasCachedArticles: result.articles.isNotEmpty,
                    hasSelectedArticle: widget.selectedArticle != null,
                  ),
                if (selectedArticle case final article?)
                  _buildArticleDetails(article, isArabic)
                else if (result.articles.isEmpty)
                  _buildEmptyState(isArabic)
                else
                  ...result.articles.map(
                    (article) => _buildArticleCard(article, isArabic),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }

  Map<String, String>? _findSelectedArticle(
    List<Map<String, String>> articles,
  ) {
    final selected = widget.selectedArticle;
    if (selected == null) return null;
    final selectedLink = selected['link'];
    for (final article in articles) {
      if (selectedLink != null &&
          selectedLink.isNotEmpty &&
          article['link'] == selectedLink) {
        return article;
      }
    }
    return selected;
  }

  Widget _buildOfflineNotice(
    bool isArabic, {
    required bool hasCachedArticles,
    required bool hasSelectedArticle,
  }) {
    final message = hasCachedArticles
        ? (isArabic
              ? 'أنت غير متصل. تعرض آخر الأخبار المحفوظة على هذا الجهاز.'
              : 'You are offline. Showing the latest news saved on this device.')
        : hasSelectedArticle
        ? (isArabic
              ? 'أنت غير متصل. تعرض الخبر الذي فتحته؛ لا توجد قائمة أخبار محفوظة.'
              : 'You are offline. Showing the article you opened; no saved news list is available.')
        : (isArabic
              ? 'أنت غير متصل ولا توجد أخبار محفوظة للعرض.'
              : 'You are offline and no saved news is available.');
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: TerraTheme.isDark(context)
            ? TerraTheme.darkRaisedSurface
            : const Color(0xFFFFF3DB),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: TerraTheme.isDark(context)
              ? TerraTheme.darkBorder
              : const Color(0xFFEBD8B3),
        ),
      ),
      child: Row(
        children: [
          Icon(
            Icons.cloud_off_rounded,
            color: TerraTheme.isDark(context)
                ? const Color(0xFFE7C784)
                : const Color(0xFF8A6425),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                color: TerraTheme.isDark(context)
                    ? TerraTheme.darkText
                    : const Color(0xFF6B5A3D),
                fontSize: 12,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState(bool isArabic) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: TerraTheme.surfaceColor(context),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: TerraTheme.borderColor(context)),
      ),
      child: Text(
        isArabic
            ? 'لا توجد أخبار محفوظة للعرض حالياً.'
            : 'No saved news is available to display.',
        textAlign: TextAlign.center,
        style: TextStyle(
          color: Theme.of(context).colorScheme.onSurfaceVariant,
          height: 1.5,
        ),
      ),
    );
  }

  Widget _buildLoadError(bool isArabic) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              isArabic
                  ? 'تعذر تحميل الأخبار حالياً.'
                  : 'News could not be loaded right now.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 10),
            FilledButton.icon(
              onPressed: _refresh,
              icon: const Icon(Icons.refresh_rounded),
              label: Text(isArabic ? 'إعادة المحاولة' : 'Retry'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildArticleCard(Map<String, String> article, bool isArabic) {
    final title = article['title']?.trim() ?? '';
    final source = article['source']?.trim() ?? '';
    final description = _articleDescription(article);
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 1,
      shadowColor: TerraTheme.forest.withValues(alpha: 0.06),
      color: TerraTheme.surfaceColor(context),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(17),
        side: BorderSide(color: TerraTheme.borderColor(context)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute<void>(
            builder: (_) => MarketNewsScreen(
              isArabic: isArabic,
              selectedArticle: article,
              marketService: _marketService,
            ),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(width: 92, child: _articleImage(article, height: 92)),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _formatPublishedAt(article['published_at'], isArabic),
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                        fontSize: 11,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      title,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurface,
                        fontSize: 15,
                        height: 1.35,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (description.isNotEmpty) ...[
                      const SizedBox(height: 5),
                      Text(
                        description,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                          fontSize: 12,
                          height: 1.35,
                        ),
                      ),
                    ],
                    if (source.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        source,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.primary,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildArticleDetails(Map<String, String> article, bool isArabic) {
    final title = article['title']?.trim() ?? '';
    final source = article['source']?.trim() ?? '';
    final category = (article['category'] ?? article['market_tag'] ?? '')
        .trim();
    final articleUrl = _validExternalUrl(article['link']);
    final sourceUrl = _validExternalUrl(article['source_url']);
    final externalUrl = articleUrl ?? sourceUrl;

    return Card(
      elevation: 1,
      shadowColor: TerraTheme.forest.withValues(alpha: 0.06),
      color: TerraTheme.surfaceColor(context),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: TerraTheme.borderColor(context)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _articleImage(article, height: 210),
            const SizedBox(height: 16),
            if (source.isNotEmpty)
              Text(
                source,
                style: TextStyle(
                  color: Theme.of(context).colorScheme.primary,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
            if (category.isNotEmpty) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: TerraTheme.raisedSurfaceColor(context),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.sell_outlined,
                      size: 15,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                    const SizedBox(width: 5),
                    Flexible(
                      child: Text(
                        '${isArabic ? 'التصنيف' : 'Category'}: $category',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.primary,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 7),
            Text(
              title,
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurface,
                fontSize: 21,
                height: 1.4,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Icon(
                  Icons.schedule_rounded,
                  size: 16,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
                const SizedBox(width: 5),
                Expanded(
                  child: Text(
                    _formatPublishedAt(article['published_at'], isArabic),
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
            ),
            if (externalUrl != null) ...[
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: () => _openExternalLink(externalUrl, isArabic),
                  icon: const Icon(Icons.open_in_new_rounded),
                  label: Text(
                    isArabic ? 'فتح الخبر من المصدر' : 'Open source article',
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  String _articleDescription(Map<String, String> article) {
    for (final field in ['description', 'summary', 'content']) {
      final value = article[field]?.trim() ?? '';
      if (value.isNotEmpty) return value;
    }
    return '';
  }

  Widget _articleImage(Map<String, String> article, {required double height}) {
    final imageUrl =
        _validExternalUrl(article['image_url']) ??
        _validExternalUrl(article['imageUrl']);
    return ClipRRect(
      borderRadius: BorderRadius.circular(13),
      child: SizedBox(
        width: double.infinity,
        height: height,
        child: imageUrl == null
            ? _imageFallback()
            : Image.network(
                imageUrl,
                headers: MarketService.imageRequestHeaders,
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) {
                  developer.log(
                    'Failed to load market article image for '
                    '"${article['title']}" ($imageUrl)',
                    name: 'MarketNewsScreen',
                    error: error,
                    stackTrace: stackTrace,
                  );
                  return _imageFallback();
                },
              ),
      ),
    );
  }

  Widget _imageFallback() => Image.asset(
    'assets/images/news_fallback.jpeg',
    fit: BoxFit.cover,
    errorBuilder: (_, _, _) => Container(
      color: const Color(0xFFEAF3EC),
      alignment: Alignment.center,
      child: const Icon(Icons.eco_rounded, color: TerraTheme.forest, size: 23),
    ),
  );

  String? _validExternalUrl(String? value) {
    final uri = Uri.tryParse(value?.trim() ?? '');
    if (uri == null ||
        (uri.scheme != 'http' && uri.scheme != 'https') ||
        uri.host.isEmpty) {
      return null;
    }
    return uri.toString();
  }

  String _formatPublishedAt(String? rawValue, bool isArabic) {
    final value = rawValue?.trim() ?? '';
    if (value.isEmpty) {
      return isArabic
          ? 'تاريخ النشر غير متوفر'
          : 'Publication time unavailable';
    }

    DateTime? publishedAt = DateTime.tryParse(value);
    if (publishedAt == null) {
      try {
        publishedAt = HttpDate.parse(value);
      } on FormatException {
        return value;
      }
    }

    final local = publishedAt.toLocal();
    final date =
        '${local.day.toString().padLeft(2, '0')}/${local.month.toString().padLeft(2, '0')}/${local.year}';
    final time =
        '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
    return '$date  $time';
  }

  Future<void> _openExternalLink(String url, bool isArabic) async {
    final opened = await launchUrl(
      Uri.parse(url),
      mode: LaunchMode.externalApplication,
    );
    if (!opened && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isArabic
                ? 'تعذر فتح رابط المصدر.'
                : 'Could not open the source link.',
          ),
        ),
      );
    }
  }
}
