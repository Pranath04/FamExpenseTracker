import 'package:intl/intl.dart';

final _whole = NumberFormat.currency(
  locale: 'en_IN',
  symbol: '₹',
  decimalDigits: 0,
);
final _exact = NumberFormat.currency(
  locale: 'en_IN',
  symbol: '₹',
  decimalDigits: 2,
);

/// ₹1,25,000 or, when there are paise, ₹1,25,000.50.
String rupees(int paise) =>
    (paise % 100 == 0 ? _whole : _exact).format(paise / 100);

/// Reads "1,25,000.50" as paise. Null when it is not a valid positive amount.
int? parseRupees(String text) {
  final clean = text.replaceAll(RegExp(r'[,\s₹]'), '');
  final match = RegExp(r'^(\d{1,9})(?:\.(\d{1,2}))?$').firstMatch(clean);
  if (match == null) return null;
  final paise =
      int.parse(match[1]!) * 100 + int.parse((match[2] ?? '').padRight(2, '0'));
  return paise > 0 ? paise : null;
}

String monthLabel(DateTime d) => DateFormat('MMMM yyyy').format(d);
String dayLabel(DateTime d) => DateFormat('EEE, d MMM').format(d);

/// Dates are stored as plain text so a time zone can never shift the day.
String dayKey(DateTime d) => DateFormat('yyyy-MM-dd').format(d);
String monthKey(DateTime d) => DateFormat('yyyy-MM').format(d);
