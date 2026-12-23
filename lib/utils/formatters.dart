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
