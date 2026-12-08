const _months = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

String _twoDigits(int n) => n.toString().padLeft(2, '0');

/// Formats [date] as `dd MMMM yyyy - HH:mm` (e.g. `05 March 2026 - 09:07`).
String formatReportDate(DateTime date) {
  return '${_twoDigits(date.day)} ${_months[date.month - 1]} ${date.year}'
      ' - ${_twoDigits(date.hour)}:${_twoDigits(date.minute)}';
}
