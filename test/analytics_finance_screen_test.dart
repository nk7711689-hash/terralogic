import 'package:flutter_test/flutter_test.dart';
import 'package:terralogic/features/analytics_finance/presentation/screens/analytics_finance_screen.dart';

void main() {
  test('production chart keeps small slice labels hidden at default zoom', () {
    expect(
      shouldShowProductionPieLabel(
        percentage: 8,
        zoomScale: 1,
        expanded: false,
      ),
      isTrue,
    );
    expect(
      shouldShowProductionPieLabel(
        percentage: 7.9,
        zoomScale: 1,
        expanded: false,
      ),
      isFalse,
    );
  });

  test(
    'production chart reveals small slice labels when zoomed or expanded',
    () {
      expect(
        shouldShowProductionPieLabel(
          percentage: 2,
          zoomScale: 1.3,
          expanded: false,
        ),
        isTrue,
      );
      expect(
        shouldShowProductionPieLabel(
          percentage: 2,
          zoomScale: 1,
          expanded: true,
        ),
        isTrue,
      );
    },
  );
}
