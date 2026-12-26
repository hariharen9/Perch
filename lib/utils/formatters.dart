// Small, dependency-free formatting helpers.

/// Rupee first: Perch is built India-first, with a few other currencies for
/// homes abroad. The order here is also the order shown in pickers.
const List<String> kSupportedCurrencies = <String>['₹', '\$', '€', '£'];

/// Human names shown in Settings and the currency sheet.
String currencyName(String symbol) {
  switch (symbol) {
    case '₹':
      return 'Indian Rupee (INR)';
    case '\$':
      return 'US Dollar (USD)';
    case '€':
      return 'Euro (EUR)';
    case '£':
      return 'Pound Sterling (GBP)';
    default:
      return symbol;
  }
}

/// Picks a sensible starting currency from the device's region. Anything not
/// explicitly listed falls back to rupees, since Perch is India-first.
String defaultCurrencyForLocale(String? countryCode) {
  switch ((countryCode ?? '').toUpperCase()) {
    case 'GB':
      return '£';
    case 'US':
    case 'CA':
    case 'AU':
    case 'NZ':
    case 'SG':
    case 'MX':
      return '\$';
    case 'DE':
    case 'FR':
    case 'ES':
    case 'IT':
    case 'NL':
    case 'IE':
    case 'PT':
    case 'AT':
    case 'BE':
    case 'FI':
    case 'GR':
      return '€';
    case 'IN':
    default:
      return '₹';
  }
}

/// Adds thousands separators. Rupees use the Indian 2-2-3 grouping
/// (1,25,00,000); other supported currencies use 3-3-3 (125,000,000).
String groupDigits(String digits, {bool indian = false}) {
  final cleaned = digits.replaceAll(RegExp(r'[^0-9]'), '');
  if (cleaned.isEmpty) return '';
  final trimmed = cleaned.replaceFirst(RegExp(r'^0+(?=\d)'), '');
  if (indian) {
    if (trimmed.length <= 3) return trimmed;
    final lastThree = trimmed.substring(trimmed.length - 3);
    var rest = trimmed.substring(0, trimmed.length - 3);
    final groups = <String>[];
    while (rest.length > 2) {
      groups.insert(0, rest.substring(rest.length - 2));
      rest = rest.substring(0, rest.length - 2);
    }
    if (rest.isNotEmpty) groups.insert(0, rest);
    return '${groups.join(',')},$lastThree';
  }
  final buffer = StringBuffer();
  for (var i = 0; i < trimmed.length; i++) {
    if (i > 0 && (trimmed.length - i) % 3 == 0) buffer.write(',');
    buffer.write(trimmed[i]);
  }
  return buffer.toString();
}

String formatPrice(int? price, String currency) {
  if (price == null) return '';
  return '$currency${groupDigits(price.toString(), indian: currency == '₹')}';
}

/// Strips trailing decimal zeros: "1.50" -> "1.5", "2.00" -> "2".
String _trimDecimal(num value, {int maxDecimals = 2}) {
  var text = value.toStringAsFixed(maxDecimals);
  text = text.replaceFirst(RegExp(r'\.?0+$'), '');
  return text;
}

/// Compact, scannable price shorthand.
/// Rupees use Cr / L / K (e.g. `₹1.25 Cr`, `₹85 L`, `₹45 K`).
/// Other currencies use M / K (e.g. `$685K`, `$1.2M`).
String formatPriceShort(int? price, String currency) {
  if (price == null || price <= 0) return '';
  if (currency == '₹') {
    if (price >= 10000000) {
      return '₹${_trimDecimal(price / 10000000, maxDecimals: 2)} Cr';
    }
    if (price >= 100000) {
      return '₹${_trimDecimal(price / 100000, maxDecimals: 2)} L';
    }
    if (price >= 1000) {
      return '₹${_trimDecimal(price / 1000, maxDecimals: 1)} K';
    }
    return '₹$price';
  }
  if (price >= 1000000) {
    return '$currency${_trimDecimal(price / 1000000, maxDecimals: 2)}M';
  }
  if (price >= 1000) {
    return '$currency${_trimDecimal(price / 1000, maxDecimals: 1)}K';
  }
  return '$currency$price';
}

/// Whole-unit price per square foot, or null when either value is missing.
int? pricePerSqft(int? price, int? areaSqft) {
  if (price == null || areaSqft == null || price <= 0 || areaSqft <= 0) {
    return null;
  }
  return (price / areaSqft).round();
}

/// Formatted rate per square foot (e.g. `₹7,267/sq ft`).
String formatPricePerSqft(int? price, int? areaSqft, String currency) {
  final rate = pricePerSqft(price, areaSqft);
  if (rate == null) return '';
  return '$currency${groupDigits(rate.toString(), indian: currency == '₹')}/sq ft';
}

/// Combined shorthand and per-sq-ft subtitle (e.g. `₹1.25 Cr · ₹7,267/sq ft`).
/// Omits shorthand when the full price is already very short (< 1,000).
String formatPriceMeta(int? price, int? areaSqft, String currency) {
  if (price == null || price <= 0) return '';
  final parts = <String>[];
  if (price >= 1000) {
    parts.add(formatPriceShort(price, currency));
  }
  final rate = formatPricePerSqft(price, areaSqft, currency);
  if (rate.isNotEmpty) {
    parts.add(rate);
  }
  return parts.join(' · ');
}

/// 2 -> "2", 1.5 -> "1.5", 1.50 -> "1.5"
String formatSpecNumber(num value) {
  if (value == value.roundToDouble()) return value.toInt().toString();
  var text = value.toStringAsFixed(2);
  text = text.replaceFirst(RegExp(r'0+$'), '');
  text = text.replaceFirst(RegExp(r'\.$'), '');
  return text;
}

String formatArea(int? areaSqft) {
  if (areaSqft == null) return '';
  return '${groupDigits(areaSqft.toString())} sq ft';
}

String bedsLabel(num? beds) {
  if (beds == null) return '';
  final n = formatSpecNumber(beds);
  return '$n ${beds == 1 ? 'bed' : 'beds'}';
}

String bathsLabel(num? baths) {
  if (baths == null) return '';
  final n = formatSpecNumber(baths);
  return '$n ${baths == 1 ? 'bath' : 'baths'}';
}

const List<String> _months = <String>[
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

String formatDate(DateTime date, {DateTime? now}) {
  final reference = now ?? DateTime.now();
  final sameYear = date.year == reference.year;
  final base = '${date.day} ${_months[date.month - 1]}';
  return sameYear ? base : '$base ${date.year}';
}

const List<String> _weekdays = <String>[
  'Mon',
  'Tue',
  'Wed',
  'Thu',
  'Fri',
  'Sat',
  'Sun',
];

String _formatTime12h(DateTime date) {
  final hour24 = date.hour;
  final period = hour24 >= 12 ? 'PM' : 'AM';
  final hour12 = hour24 % 12 == 0 ? 12 : hour24 % 12;
  final minute = date.minute.toString().padLeft(2, '0');
  return '$hour12:$minute $period';
}

/// Human-friendly visit slot, e.g. `Sat, 28 Dec · 10:30 AM`.
String formatTourDateTime(DateTime date, {DateTime? now}) {
  final reference = now ?? DateTime.now();
  final today = DateTime(reference.year, reference.month, reference.day);
  final target = DateTime(date.year, date.month, date.day);
  final days = target.difference(today).inDays;
  final time = _formatTime12h(date);
  if (days == 0) return 'Today · $time';
  if (days == 1) return 'Tomorrow · $time';
  final weekday = _weekdays[date.weekday - 1];
  return '$weekday, ${formatDate(date, now: reference)} · $time';
}

/// Short relative label for a scheduled visit (e.g. `In 2 days`, `Past visit`).
String formatTourCountdown(DateTime date, {DateTime? now}) {
  final reference = now ?? DateTime.now();
  if (!date.isAfter(reference)) return 'Past visit';
  final today = DateTime(reference.year, reference.month, reference.day);
  final target = DateTime(date.year, date.month, date.day);
  final days = target.difference(today).inDays;
  if (days == 0) {
    final minutes = date.difference(reference).inMinutes;
    if (minutes < 60) {
      return minutes <= 1 ? 'Starting soon' : 'In $minutes min';
    }
    final hours = date.difference(reference).inHours;
    return 'In $hours ${pluralize(hours, 'hr')}';
  }
  if (days == 1) return 'Tomorrow';
  return 'In $days days';
}

/// Friendly calendar-day distance: Today, Yesterday, 3 days ago, 2 weeks ago.
String relativeDay(DateTime value, {DateTime? now}) {
  final reference = now ?? DateTime.now();
  final a = DateTime(reference.year, reference.month, reference.day);
  final b = DateTime(value.year, value.month, value.day);
  final days = a.difference(b).inDays;
  if (days <= 0) return 'today';
  if (days == 1) return 'yesterday';
  if (days < 7) return '$days days ago';
  if (days < 14) return 'last week';
  if (days < 30) return '${days ~/ 7} weeks ago';
  if (days < 60) return 'last month';
  if (days < 365) return '${days ~/ 30} months ago';
  return formatDate(value, now: reference);
}

String initialsFor(String name) {
  final parts = name
      .trim()
      .split(RegExp(r'\s+'))
      .where((p) => p.isNotEmpty)
      .toList(growable: false);
  if (parts.isEmpty) return '';
  if (parts.length == 1) {
    final word = parts.first;
    return (word.length == 1 ? word : word.substring(0, 2)).toUpperCase();
  }
  return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
}

String pluralize(int count, String singular, {String? plural}) {
  return count == 1 ? singular : (plural ?? '${singular}s');
}
