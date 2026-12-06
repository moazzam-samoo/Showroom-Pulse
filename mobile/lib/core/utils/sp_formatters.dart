/// Pure-Dart PKR lakh/crore, date, and masked-identifier formatters.
abstract final class SpFormatters {
  static const List<String> _months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  /// Formats integer [paisa] with South Asian lakh grouping: `Rs 1,28,000`.
  static String formatPkr(int paisa, {bool forceDecimals = false}) {
    if (paisa < 0) {
      return '-${formatPkr(-paisa, forceDecimals: forceDecimals)}';
    }
    final rupees = paisa ~/ 100;
    final remPaisa = paisa % 100;
    final grouped = _groupLakhs(rupees);
    if (forceDecimals || remPaisa != 0) {
      return 'Rs $grouped.${remPaisa.toString().padLeft(2, '0')}';
    }
    return 'Rs $grouped';
  }

  /// Formats compact summary values such as `Rs 23.2L` or `Rs 50k`.
  static String formatCompactLakhs(int paisa) {
    if (paisa < 0) return '-${formatCompactLakhs(-paisa)}';
    final rupees = paisa / 100.0;
    if (rupees >= 10000000) {
      final cr = rupees / 10000000;
      return 'Rs ${_trimDecimal(cr)}Cr';
    }
    if (rupees >= 100000) {
      final lac = rupees / 100000;
      return 'Rs ${_trimDecimal(lac)}L';
    }
    if (rupees >= 1000) {
      final k = rupees / 1000;
      return 'Rs ${_trimDecimal(k)}k';
    }
    return formatPkr(paisa);
  }

  static String formatDate(DateTime dt) {
    final day = dt.day.toString().padLeft(2, '0');
    return '$day ${_months[dt.month - 1]} ${dt.year}';
  }

  static String formatMonthYear(DateTime dt) =>
      '${_months[dt.month - 1]} ${dt.year}';

  static String formatShortDateTime(DateTime dt) {
    final day = dt.day.toString().padLeft(2, '0');
    final hour12 = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
    final minute = dt.minute.toString().padLeft(2, '0');
    final period = dt.hour >= 12 ? 'pm' : 'am';
    return '$day ${_months[dt.month - 1]}, $hour12:$minute $period';
  }

  static String formatDateRange(DateTime start, DateTime end) {
    if (start.year == end.year && start.month == end.month) {
      final sDay = start.day.toString().padLeft(2, '0');
      final eDay = end.day.toString().padLeft(2, '0');
      return '$sDay–$eDay ${_months[end.month - 1]} ${end.year}';
    }
    return '${formatDate(start)} – ${formatDate(end)}';
  }

  static bool isMaskedIdentifier(String value) {
    return value.contains('•') &&
        !RegExp(r'\d{11}').hasMatch(value) &&
        !RegExp(r'\d{13}').hasMatch(value);
  }

  static String _groupLakhs(int wholeRupees) {
    final str = wholeRupees.toString();
    if (str.length <= 3) return str;
    final last3 = str.substring(str.length - 3);
    var rem = str.substring(0, str.length - 3);
    final groups = <String>[];
    while (rem.length > 2) {
      groups.add(rem.substring(rem.length - 2));
      rem = rem.substring(0, rem.length - 2);
    }
    if (rem.isNotEmpty) {
      groups.add(rem);
    }
    return '${groups.reversed.join(',')},$last3';
  }

  static String _trimDecimal(double v) {
    final one = v.toStringAsFixed(1);
    return one.endsWith('.0') ? one.substring(0, one.length - 2) : one;
  }
}
// Authored by: Moazzam Samoo
