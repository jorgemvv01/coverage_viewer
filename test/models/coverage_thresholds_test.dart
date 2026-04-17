import 'package:coverage_viewer/src/models/coverage_thresholds.dart';
import 'package:test/test.dart';

void main() {
  group('CoverageThresholds', () {
    group('default values', () {
      test('should use 80 and 60 as default thresholds', () {
        final thresholds = CoverageThresholds();

        expect(thresholds.high, 80);
        expect(thresholds.medium, 60);
      });
    });

    group('colorFor', () {
      late CoverageThresholds thresholds;

      setUp(() {
        thresholds = CoverageThresholds();
      });

      test('should return green when percent equals high threshold', () {
        expect(thresholds.colorFor(80), '#2ecc71');
      });

      test('should return green when percent is above high threshold', () {
        expect(thresholds.colorFor(100), '#2ecc71');
      });

      test('should return orange when percent equals medium threshold', () {
        expect(thresholds.colorFor(60), '#f39c12');
      });

      test('should return orange when percent is between medium and high', () {
        expect(thresholds.colorFor(79.9), '#f39c12');
      });

      test('should return red when percent is below medium threshold', () {
        expect(thresholds.colorFor(59.9), '#e74c3c');
      });

      test('should return red when percent is zero', () {
        expect(thresholds.colorFor(0), '#e74c3c');
      });
    });

    group('colorFor with custom thresholds', () {
      test('should use custom high and medium values', () {
        final thresholds = CoverageThresholds(high: 90, medium: 70);

        expect(thresholds.colorFor(90), '#2ecc71');
        expect(thresholds.colorFor(89.9), '#f39c12');
        expect(thresholds.colorFor(70), '#f39c12');
        expect(thresholds.colorFor(69.9), '#e74c3c');
      });
    });

    group('validation', () {
      test('should throw when high is less than or equal to medium', () {
        expect(
          () => CoverageThresholds(high: 60, medium: 60),
          throwsA(isA<ArgumentError>()),
        );
      });

      test('should throw when high is less than medium', () {
        expect(
          () => CoverageThresholds(high: 50, medium: 60),
          throwsA(isA<ArgumentError>()),
        );
      });

      test('should throw when medium is zero', () {
        expect(
          () => CoverageThresholds(high: 80, medium: 0),
          throwsA(isA<ArgumentError>()),
        );
      });

      test('should throw when high is greater than 100', () {
        expect(
          () => CoverageThresholds(high: 101, medium: 60),
          throwsA(isA<ArgumentError>()),
        );
      });

      test('should throw when values are negative', () {
        expect(
          () => CoverageThresholds(high: 80, medium: -10),
          throwsA(isA<ArgumentError>()),
        );
      });

      test('should accept valid custom thresholds', () {
        final thresholds = CoverageThresholds(high: 95, medium: 50);

        expect(thresholds.high, 95);
        expect(thresholds.medium, 50);
      });
    });
  });
}
