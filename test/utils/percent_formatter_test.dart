import 'package:coverage_viewer/src/utils/percent_formatter.dart';
import 'package:test/test.dart';

void main() {
  group('formatPercent', () {
    test('is exact where doubles are not (29 of 100)', () {
      expect(formatPercent(29, 100), '29.00');
    });

    test('truncates instead of rounding up to a threshold', () {
      // 79.996% must not print as 80.00.
      expect(formatPercent(79996, 100000), '79.99');
    });

    test('pads the fraction', () {
      expect(formatPercent(1, 3), '33.33');
      expect(formatPercent(1, 20), '5.00');
      expect(formatPercent(1, 1000), '0.10');
    });

    test('handles full and empty coverage', () {
      expect(formatPercent(7, 7), '100.00');
      expect(formatPercent(0, 7), '0.00');
      expect(formatPercent(0, 0), '0.00');
    });
  });

  group('formatMinimum', () {
    test('drops .0 from whole numbers', () {
      expect(formatMinimum(80), '80');
      expect(formatMinimum(0), '0');
    });

    test('keeps decimals', () {
      expect(formatMinimum(75.5), '75.5');
    });
  });
}
