import 'package:flutter_test/flutter_test.dart';
import 'package:terralogic/features/home/presentation/screens/market_card_text.dart';

void main() {
  group('distinctMarketCardSummary', () {
    test('omits a repeated headline despite punctuation and case changes', () {
      expect(
        distinctMarketCardSummary('Wheat prices rise', 'WHEAT PRICES RISE!'),
        isNull,
      );
    });

    test('omits excerpts that begin by repeating the headline', () {
      expect(
        distinctMarketCardSummary(
          'ارتفاع أسعار القمح',
          'ارتفاع أسعار القمح: بسبب زيادة الطلب في الأسواق.',
        ),
        isNull,
      );
    });

    test('ignores Arabic diacritics when detecting duplicate text', () {
      expect(distinctMarketCardSummary('سعر القمح', 'سِعْرُ القَمْحِ'), isNull);
    });

    test('keeps a distinct summary and works without a title', () {
      expect(
        distinctMarketCardSummary('Wheat prices rise', 'Local market update'),
        'Local market update',
      );
      expect(
        distinctMarketCardSummary('', 'Local market update'),
        'Local market update',
      );
    });
  });
}
