// Link, phone, and email normalization. All pure functions, easy to test.

final RegExp _schemePattern = RegExp(r'^[a-zA-Z][a-zA-Z0-9+.\-]*://');
final RegExp _emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
final RegExp _urlInText = RegExp(
  r'https?://[^\s<>"'
  ']+',
  caseSensitive: false,
);

/// Returns the first URL embedded in shared text, if any.
String? extractFirstUrl(String text) {
  final match = _urlInText.firstMatch(text);
  if (match == null) return null;
  return match.group(0)!.replaceFirst(RegExp(r'[),.;!]+$'), '');
}

bool isValidEmail(String value) => _emailPattern.hasMatch(value.trim());

bool hasEnoughPhoneDigits(String value) {
  final digits = value.replaceAll(RegExp(r'[^0-9]'), '');
  return digits.length >= 5;
}

bool _looksLikeHost(String value) {
  final host = value.toLowerCase();
  if (host == 'localhost') return true;
  // Require a dot with something on both sides: "99acres.com", "maps.app.goo.gl".
  return RegExp(r'^[^\s/]+\.[^\s/]{2,}([/:?#].*)?$').hasMatch(host);
}

/// Validates a listing link as the user typed it. Accepts bare domains.
bool looksLikeWebLinkInput(String raw) {
  final value = raw.trim();
  if (value.isEmpty) return false;
  final withScheme = _schemePattern.hasMatch(value) ? value : 'https://$value';
  if (RegExp(r'\s').hasMatch(value)) return false;
  final uri = Uri.tryParse(withScheme);
  if (uri == null) return false;
  if (uri.scheme != 'http' && uri.scheme != 'https') return false;
  return _looksLikeHost(uri.host);
}

/// Adds https:// to bare domains and encodes stray characters.
String normalizeWebUrl(String raw) {
  final value = raw.trim();
  if (value.isEmpty) return '';
  final withScheme = _schemePattern.hasMatch(value) ? value : 'https://$value';
  final uri = Uri.tryParse(withScheme);
  if (uri == null || uri.host.isEmpty) return value;
  return uri.replace(scheme: uri.scheme.toLowerCase()).toString();
}

String normalizeListingUrl(String raw) {
  final value = raw.trim();
  if (value.isEmpty) return '';
  // If shared text with a URL was pasted, use the URL itself.
  final extracted = extractFirstUrl(value);
  return normalizeWebUrl(extracted ?? value);
}

String mapsSearchUrl(String query) {
  return 'https://www.google.com/maps/search/?api=1&query=${Uri.encodeQueryComponent(query.trim())}';
}

/// The maps field is forgiving: a real URL is kept, while plain text becomes
/// a Google Maps search for that place.
String normalizeMapsInput(String raw) {
  final value = raw.trim();
  if (value.isEmpty) return '';
  if (looksLikeWebLinkInput(value)) {
    return normalizeWebUrl(value);
  }
  return mapsSearchUrl(value);
}

/// What the "Open in Maps" action should launch. A specific maps link wins;
/// otherwise we search for the home's address.
String resolveMapsUrl(String mapsLink, String address) {
  final link = mapsLink.trim();
  if (link.isNotEmpty) return normalizeMapsInput(link);
  final place = address.trim();
  if (place.isNotEmpty) return mapsSearchUrl(place);
  return '';
}

Uri phoneUri(String phone) {
  return Uri(scheme: 'tel', path: phone.replaceAll(RegExp(r'[^0-9+]'), ''));
}

Uri emailUri(String email) => Uri(scheme: 'mailto', path: email.trim());

/// Normalizes a phone number for `wa.me` links. Indian 10-digit mobiles
/// (e.g. `98450 12345`) and trunk-prefixed 11-digit numbers (`098450 12345`)
/// automatically receive the `91` country code.
String normalizeWhatsAppDigits(String phone) {
  final digits = phone.replaceAll(RegExp(r'[^0-9]'), '');
  if (digits.isEmpty) return '';
  if (digits.length == 10) return '91$digits';
  if (digits.length == 11 && digits.startsWith('0')) {
    return '91${digits.substring(1)}';
  }
  return digits;
}

/// Builds a `https://wa.me/...` URI with an optional pre-filled message.
Uri whatsappUri(String phone, {String message = ''}) {
  final digits = normalizeWhatsAppDigits(phone);
  final trimmed = message.trim();
  if (trimmed.isEmpty) {
    return Uri.https('wa.me', '/$digits');
  }
  return Uri.https('wa.me', '/$digits', <String, String>{'text': trimmed});
}
