import 'package:coverage_viewer/src/utils/date_formatter.dart';
import 'package:test/test.dart';

void main() {
  group('formatReportDate', () {
    test('pads day, hour and minute with zeros', () {
      expect(formatReportDate(DateTime(2026, 3, 5, 9, 7)),
          '05 March 2026 - 09:07');
    });

    test('formats double-digit values', () {
      expect(formatReportDate(DateTime(2025, 12, 31, 23, 59)),
          '31 December 2025 - 23:59');
    });

    test('uses the right month name for every month', () {
      final names = List.generate(
        12,
        (i) => formatReportDate(DateTime(2026, i + 1, 1)).split(' ')[1],
      );
      expect(names.first, 'January');
      expect(names[5], 'June');
      expect(names.last, 'December');
      expect(names.toSet().length, 12);
    });
  });
}
