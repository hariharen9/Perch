import 'dart:convert';

import '../models/house.dart';
import 'links.dart';

/// Structured draft extracted from an Android Share Intent (and optionally
/// enriched from public OpenGraph / JSON-LD metadata on the shared URL).
class HousePrefill {
  const HousePrefill({
    this.title = '',
    this.address = '',
    this.price,
    this.currency,
    this.beds,
    this.baths,
    this.areaSqft,
    this.listingUrl = '',
    this.mapsUrl = '',
    this.contactName = '',
    this.contactPhone = '',
    this.contactEmail = '',
    this.notes = '',
    this.checklist = const HouseChecklist(),
    this.photoPaths = const <String>[],
    this.imageUrls = const <String>[],
    this.sourceLabel = 'Shared',
  });

  final String title;
  final String address;
  final int? price;
  final String? currency;
  final num? beds;
  final num? baths;
  final int? areaSqft;
  final String listingUrl;
  final String mapsUrl;
  final String contactName;
  final String contactPhone;
  final String contactEmail;
  final String notes;
  final HouseChecklist checklist;
  final List<String> photoPaths;
  final List<String> imageUrls;
  final String sourceLabel;

  /// Human-readable summary chips of what was extracted.
  List<String> get extractedFields => <String>[
    if (title.trim().isNotEmpty) 'Name',
    if (price != null) 'Price',
    if (beds != null) 'Beds',
    if (areaSqft != null) 'Area',
    if (address.trim().isNotEmpty) 'Location',
    if (contactPhone.trim().isNotEmpty || contactName.trim().isNotEmpty)
      'Contact',
    if (listingUrl.trim().isNotEmpty) 'Link',
    if (mapsUrl.trim().isNotEmpty) 'Maps',
    if (photoPaths.isNotEmpty)
      photoPaths.length == 1 ? '1 photo' : '${photoPaths.length} photos',
  ];

  HousePrefill mergeWith(HousePrefill extra) {
    final mergedChecklist = HouseChecklist(
      vastu: checklist.vastu.isNotEmpty ? checklist.vastu : extra.checklist.vastu,
      waterSupply: checklist.waterSupply ?? extra.checklist.waterSupply,
      powerBackup: checklist.powerBackup ?? extra.checklist.powerBackup,
      coveredParking:
          checklist.coveredParking ?? extra.checklist.coveredParking,
      lift: checklist.lift ?? extra.checklist.lift,
      gatedSociety: checklist.gatedSociety ?? extra.checklist.gatedSociety,
      carpetAreaSqft:
          checklist.carpetAreaSqft ?? extra.checklist.carpetAreaSqft,
      superBuiltUpAreaSqft:
          checklist.superBuiltUpAreaSqft ??
          extra.checklist.superBuiltUpAreaSqft,
      monthlyMaintenance:
          checklist.monthlyMaintenance ?? extra.checklist.monthlyMaintenance,
    );
    final combinedPhotos = <String>[
      ...photoPaths,
      for (final path in extra.photoPaths)
        if (!photoPaths.contains(path)) path,
    ];
    final combinedUrls = <String>[
      ...imageUrls,
      for (final url in extra.imageUrls)
        if (!imageUrls.contains(url)) url,
    ];
    return HousePrefill(
      title: title.trim().isNotEmpty ? title : extra.title,
      address: address.trim().isNotEmpty ? address : extra.address,
      price: price ?? extra.price,
      currency: currency ?? extra.currency,
      beds: beds ?? extra.beds,
      baths: baths ?? extra.baths,
      areaSqft: areaSqft ?? extra.areaSqft,
      listingUrl: listingUrl.trim().isNotEmpty ? listingUrl : extra.listingUrl,
      mapsUrl: mapsUrl.trim().isNotEmpty ? mapsUrl : extra.mapsUrl,
      contactName: contactName.trim().isNotEmpty
          ? contactName
          : extra.contactName,
      contactPhone: contactPhone.trim().isNotEmpty
          ? contactPhone
          : extra.contactPhone,
      contactEmail: contactEmail.trim().isNotEmpty
          ? contactEmail
          : extra.contactEmail,
      notes: notes.trim().isNotEmpty ? notes : extra.notes,
      checklist: mergedChecklist,
      photoPaths: combinedPhotos,
      imageUrls: combinedUrls,
      sourceLabel: sourceLabel != 'Shared' ? sourceLabel : extra.sourceLabel,
    );
  }
}

/// Best-effort parser tuned for Indian property portals (99acres, Housing,
/// Magicbricks, NoBroker, SquareYards, Google Maps) and WhatsApp broker forwards.
abstract final class ShareListingParser {
  static bool isMapsUrl(String url) {
    final lower = url.toLowerCase();
    return lower.contains('maps.app.goo.gl') ||
        lower.contains('goo.gl/maps') ||
        lower.contains('google.com/maps') ||
        lower.contains('google.co.in/maps') ||
        lower.contains('maps.google.');
  }

  static String detectSourceLabel(String url, String combinedText) {
    final lower = '$url $combinedText'.toLowerCase();
    if (lower.contains('99acres')) return '99acres';
    if (lower.contains('housing.com')) return 'Housing.com';
    if (lower.contains('magicbricks')) return 'Magicbricks';
    if (lower.contains('nobroker')) return 'NoBroker';
    if (lower.contains('squareyards')) return 'SquareYards';
    if (lower.contains('commonfloor')) return 'CommonFloor';
    if (lower.contains('makaan')) return 'Makaan';
    if (isMapsUrl(url)) return 'Google Maps';
    if (url.isNotEmpty) return 'Shared link';
    return 'Shared';
  }

  /// Parses raw shared intent fields (`text`, `subject`, `photoPaths`).
  static HousePrefill parseShared({
    String text = '',
    String subject = '',
    List<String> photoPaths = const <String>[],
  }) {
    final rawParts = <String>[
      if (subject.trim().isNotEmpty) subject.trim(),
      if (text.trim().isNotEmpty && text.trim() != subject.trim()) text.trim(),
    ];
    final combined = rawParts.join('\n').trim();
    final url = extractFirstUrl(combined) ?? '';
    final isMaps = url.isNotEmpty && isMapsUrl(url);
    final listingUrl = isMaps ? '' : normalizeWebUrl(url);
    final mapsUrl = isMaps ? normalizeWebUrl(url) : '';

    final sourceLabel = detectSourceLabel(url, combined);
    final cleanedText = _stripUrlsAndBoilerplate(combined);

    final priceResult = _extractPrice(cleanedText);
    final beds = _extractBeds(cleanedText);
    final baths = _extractBaths(cleanedText);
    final areas = _extractAreas(cleanedText);
    final phone = _extractPhone(cleanedText);
    final email = _extractEmail(cleanedText);
    final contactName = _extractContactName(cleanedText);
    final checklist = _extractChecklist(cleanedText);

    var address = isMaps ? _extractMapsPlace(url) : '';
    if (address.isEmpty) {
      address = _extractLocation(cleanedText);
    }

    var title = _extractTitle(subject, cleanedText);
    if (title.isEmpty && url.isNotEmpty && !isMaps) {
      title = _humanizeUrlSlug(url);
    }
    if (title.isEmpty && isMaps && address.isNotEmpty) {
      title = address.split(',').first.trim();
    }

    final notes = cleanedText.length > 20 ? cleanedText : '';

    return HousePrefill(
      title: title,
      address: address,
      price: priceResult?.amount,
      currency: priceResult?.currency,
      beds: beds,
      baths: baths,
      areaSqft: areas.total ?? areas.superBuiltUp ?? areas.carpet,
      listingUrl: listingUrl,
      mapsUrl: mapsUrl,
      contactName: contactName,
      contactPhone: phone,
      contactEmail: email,
      notes: notes,
      checklist: HouseChecklist(
        vastu: checklist.vastu,
        waterSupply: checklist.waterSupply,
        powerBackup: checklist.powerBackup,
        coveredParking: checklist.coveredParking,
        lift: checklist.lift,
        gatedSociety: checklist.gatedSociety,
        carpetAreaSqft: areas.carpet,
        superBuiltUpAreaSqft: areas.superBuiltUp,
        monthlyMaintenance: _extractMaintenance(cleanedText),
      ),
      photoPaths: List<String>.of(photoPaths),
      sourceLabel: sourceLabel,
    );
  }

  /// Extracts public OpenGraph, Twitter Card, `<title>`, and Schema.org JSON-LD
  /// metadata from an HTML document.
  static HousePrefill parseHtml(String html, {required String pageUrl}) {
    final metas = _extractMetaTags(html);
    final ogTitle = _cleanHtmlText(
      metas['og:title'] ?? metas['twitter:title'] ?? _extractHtmlTitle(html),
    );
    final ogDesc = _cleanHtmlText(
      metas['og:description'] ??
          metas['description'] ??
          metas['twitter:description'] ??
          '',
    );

    final imageUrls = <String>[];
    for (final key in const <String>[
      'og:image',
      'og:image:secure_url',
      'twitter:image',
    ]) {
      final resolved = _resolveImageUrl(metas[key], pageUrl);
      if (resolved != null && !imageUrls.contains(resolved)) {
        imageUrls.add(resolved);
      }
    }

    // Parse Schema.org JSON-LD blocks (often carry structured price, beds, area, images).
    String ldTitle = '';
    String ldAddress = '';
    int? ldPrice;
    String? ldCurrency;
    num? ldBeds;
    num? ldBaths;
    int? ldArea;
    for (final block in _extractJsonLdBlocks(html)) {
      _walkJsonLd(block, (map) {
        if (ldTitle.isEmpty && map['name'] is String) {
          ldTitle = _cleanHtmlText(map['name'] as String);
        }
        if (ldAddress.isEmpty && map['address'] != null) {
          final addr = _formatJsonLdAddress(map['address']);
          if (addr.isNotEmpty) ldAddress = addr;
        }
        if (ldPrice == null && map['offers'] is Map) {
          final offers = map['offers'] as Map;
          final rawPrice = offers['price'] ?? offers['lowPrice'];
          final parsed = _parseRawNumber(rawPrice);
          if (parsed != null && parsed >= 1000) {
            ldPrice = parsed.round();
            final curr = offers['priceCurrency'];
            if (curr is String) {
              ldCurrency = _currencySymbolFromCode(curr);
            }
          }
        }
        if (ldBeds == null && map['numberOfBedrooms'] != null) {
          ldBeds = _parseRawNumber(map['numberOfBedrooms']);
        }
        if (ldBaths == null && map['numberOfBathroomsTotal'] != null) {
          ldBaths = _parseRawNumber(map['numberOfBathroomsTotal']);
        }
        if (ldArea == null && map['floorSize'] is Map) {
          final val = _parseRawNumber((map['floorSize'] as Map)['value']);
          if (val != null && val >= 100) ldArea = val.round();
        }
        final rawImg = map['image'];
        if (rawImg is String) {
          final resolved = _resolveImageUrl(rawImg, pageUrl);
          if (resolved != null && !imageUrls.contains(resolved)) {
            imageUrls.add(resolved);
          }
        } else if (rawImg is List) {
          for (final item in rawImg.take(4)) {
            final urlStr = item is String
                ? item
                : (item is Map && item['url'] is String
                      ? item['url'] as String
                      : null);
            final resolved = _resolveImageUrl(urlStr, pageUrl);
            if (resolved != null && !imageUrls.contains(resolved)) {
              imageUrls.add(resolved);
            }
          }
        }
      });
    }

    final fromText = parseShared(text: ogDesc, subject: ogTitle);
    final strippedTitle = _stripPortalSuffix(
      ldTitle.isNotEmpty ? ldTitle : ogTitle,
    );

    return fromText.mergeWith(
      HousePrefill(
        title: strippedTitle,
        address: ldAddress,
        price: ldPrice,
        currency: ldCurrency,
        beds: ldBeds,
        baths: ldBaths,
        areaSqft: ldArea,
        imageUrls: imageUrls.take(4).toList(),
        sourceLabel: detectSourceLabel(pageUrl, '$ogTitle $ogDesc'),
      ),
    );
  }

  static String _stripUrlsAndBoilerplate(String input) {
    var out = input.replaceAll(RegExp(r'https?://[^\s<>"' "'" r']+'), ' ');
    out = out.replaceAll(
      RegExp(
        r'(check out this property( on)?|download the (app|magicbricks|99acres|housing|nobroker) app|click here|visit us at|shared via|found this (great )?(home|property|listing))[:\s\-–—]*',
        caseSensitive: false,
      ),
      ' ',
    );
    out = out.replaceAll(RegExp(r'[ \t]+'), ' ');
    out = out.replaceAll(RegExp(r'\n{3,}'), '\n\n');
    return out.trim();
  }

  static String _stripPortalSuffix(String title) {
    var out = title.trim();
    out = out.replaceFirst(
      RegExp(
        r'\s*[\|\-–—:]\s*(99acres\.com|99acres|housing\.com|housing|magicbricks\.com|magicbricks|nobroker\.in|nobroker|squareyards\.com|squareyards|commonfloor|makaan).*$',
        caseSensitive: false,
      ),
      '',
    );
    return out.trim();
  }

  static String _extractTitle(String subject, String cleanedText) {
    final cleanSubj = _stripPortalSuffix(_stripUrlsAndBoilerplate(subject));
    if (cleanSubj.length >= 4 && cleanSubj.length <= 96) {
      return cleanSubj;
    }
    final lines = cleanedText
        .split('\n')
        .map((l) => l.trim())
        .where((l) => l.length >= 4)
        .toList();
    if (lines.isEmpty) return '';
    final first = _stripPortalSuffix(lines.first);
    if (first.length <= 90) return first;
    return '${first.substring(0, 87).trim()}…';
  }

  static ({int amount, String currency})? _extractPrice(String text) {
    // Crores / Cr
    final cr = RegExp(
      r'(?:₹|rs\.?|inr)?\s*(\d+(?:\.\d{1,2})?)\s*(?:cr(?:ore)?s?)\b',
      caseSensitive: false,
    ).firstMatch(text);
    if (cr != null) {
      final value = double.tryParse(cr.group(1)!);
      if (value != null && value > 0) {
        return (amount: (value * 10000000).round(), currency: '₹');
      }
    }

    // Lakhs / Lac / L
    final lac = RegExp(
      r'(?:₹|rs\.?|inr)?\s*(\d+(?:\.\d{1,2})?)\s*(?:lakhs?|lacs?|l)\b',
      caseSensitive: false,
    ).firstMatch(text);
    if (lac != null) {
      final value = double.tryParse(lac.group(1)!);
      if (value != null && value > 0 && value < 1000) {
        return (amount: (value * 100000).round(), currency: '₹');
      }
    }

    // Full numeric with currency symbol / code (handles Indian 1,25,00,000 and 12,500,000).
    final full = RegExp(
      r'(₹|rs\.?|inr|\$|€|£)\s*([\d,]{4,14})',
      caseSensitive: false,
    ).firstMatch(text);
    if (full != null) {
      final symRaw = full.group(1)!.toLowerCase();
      final digits = full.group(2)!.replaceAll(',', '');
      final amount = int.tryParse(digits);
      if (amount != null && amount >= 1000) {
        final currency = symRaw == '₹' || symRaw.startsWith('rs') || symRaw == 'inr'
            ? '₹'
            : full.group(1)!;
        return (amount: amount, currency: currency);
      }
    }

    return null;
  }

  static num? _extractBeds(String text) {
    final m = RegExp(
      r'\b(\d+(?:\.5)?)\s*(?:bhk|bed(?:room)?s?|rk)\b',
      caseSensitive: false,
    ).firstMatch(text);
    if (m == null) return null;
    final val = num.tryParse(m.group(1)!);
    return val != null && val > 0 && val <= 20 ? val : null;
  }

  static num? _extractBaths(String text) {
    final m = RegExp(
      r'\b(\d+(?:\.5)?)\s*(?:bath(?:room)?s?|washrooms?)\b',
      caseSensitive: false,
    ).firstMatch(text);
    if (m == null) return null;
    final val = num.tryParse(m.group(1)!);
    return val != null && val > 0 && val <= 20 ? val : null;
  }

  static ({int? total, int? carpet, int? superBuiltUp}) _extractAreas(
    String text,
  ) {
    int? parseMatch(RegExpMatch? m) {
      if (m == null) return null;
      final digits = m.group(1)!.replaceAll(',', '');
      final v = int.tryParse(digits);
      return v != null && v >= 100 && v <= 100000 ? v : null;
    }

    final carpet = parseMatch(
      RegExp(
        r'carpet(?:\s+area)?[:\s\-–]*([\d,]{3,6})\s*(?:sq\.?\s*ft\.?|sqft|sft)',
        caseSensitive: false,
      ).firstMatch(text),
    );
    final sbu = parseMatch(
      RegExp(
        r'super\s*built[\s\-]*up(?:\s+area)?[:\s\-–]*([\d,]{3,6})\s*(?:sq\.?\s*ft\.?|sqft|sft)',
        caseSensitive: false,
      ).firstMatch(text),
    );
    final generic = parseMatch(
      RegExp(
        r'\b([\d,]{3,6})\s*(?:sq\.?\s*ft\.?|sqft|sft)\b',
        caseSensitive: false,
      ).firstMatch(text),
    );
    return (total: generic, carpet: carpet, superBuiltUp: sbu);
  }

  static int? _extractMaintenance(String text) {
    final m = RegExp(
      r'maintenance[:\s\-–]*(?:₹|rs\.?|inr)?\s*([\d,]{3,7})',
      caseSensitive: false,
    ).firstMatch(text);
    if (m == null) return null;
    final digits = m.group(1)!.replaceAll(',', '');
    final val = int.tryParse(digits);
    return val != null && val > 0 ? val : null;
  }

  static String _extractPhone(String text) {
    // Prefer explicit Indian +91 / 10-digit mobile starting with 6-9.
    final indian = RegExp(
      r'(?:\+91[\s\-]?|0)?([6-9]\d{4}[\s\-]?\d{5})\b',
    ).firstMatch(text);
    if (indian != null) {
      final ten = indian.group(1)!.replaceAll(RegExp(r'[^0-9]'), '');
      if (ten.length == 10) {
        return '+91 ${ten.substring(0, 5)} ${ten.substring(5)}';
      }
    }
    final intl = RegExp(r'\+\d[\d\s\-()]{8,16}\d').firstMatch(text);
    return intl?.group(0)?.trim() ?? '';
  }

  static String _extractEmail(String text) {
    final m = RegExp(r'[^\s@,;]+@[^\s@,;]+\.[^\s@,;]+').firstMatch(text);
    return m?.group(0)?.trim() ?? '';
  }

  static String _extractContactName(String text) {
    final m = RegExp(
      r'\b(?:[Cc]ontact|[Cc]all|[Aa]gent|[Bb]roker|[Oo]wner)[:\s\-–]+([A-Z][a-z]+(?:\s+[A-Z][a-z]+)?)',
    ).firstMatch(text);
    return m?.group(1)?.trim() ?? '';
  }

  static String _extractLocation(String text) {
    final m = RegExp(
      r'\b(?:in|at|near)\s+([A-Z][A-Za-z0-9\s,\.\-]{3,65}?)(?=\s*(?:\||\-|–|—|\n|for\b|₹|rs\.?|inr|\d{3,}|call\b|contact\b|$))',
    ).firstMatch(text);
    if (m == null) return '';
    return m.group(1)!.replaceAll(RegExp(r'[,\s]+$'), '').trim();
  }

  static String _extractMapsPlace(String url) {
    final uri = Uri.tryParse(url);
    if (uri == null) return '';
    final q = uri.queryParameters['q'] ?? uri.queryParameters['query'];
    if (q != null && q.trim().isNotEmpty && !_looksLikeCoords(q)) {
      return q.trim();
    }
    final segments = uri.pathSegments;
    final placeIdx = segments.indexOf('place');
    if (placeIdx != -1 && placeIdx + 1 < segments.length) {
      final decoded = Uri.decodeComponent(segments[placeIdx + 1])
          .replaceAll('+', ' ')
          .trim();
      if (decoded.isNotEmpty && !_looksLikeCoords(decoded)) return decoded;
    }
    return '';
  }

  static bool _looksLikeCoords(String text) =>
      RegExp(r'^-?\d+\.\d+\s*,\s*-?\d+\.\d+$').hasMatch(text.trim());

  static String _humanizeUrlSlug(String url) {
    final uri = Uri.tryParse(url);
    if (uri == null || uri.pathSegments.isEmpty) return '';
    // Pick the longest hyphenated slug segment.
    var best = '';
    for (final seg in uri.pathSegments) {
      final cleaned = seg
          .replaceAll(RegExp(r'\.(html?|php|aspx?)$', caseSensitive: false), '')
          .replaceAll(RegExp(r'[-_]+'), ' ')
          .trim();
      if (cleaned.split(' ').length >= 3 && cleaned.length > best.length) {
        best = cleaned;
      }
    }
    if (best.isEmpty) return '';
    // Remove trailing long numeric listing IDs.
    best = best.replaceFirst(RegExp(r'\s+\d{5,}$'), '').trim();
    final words = best.split(RegExp(r'\s+')).map((w) {
      final lw = w.toLowerCase();
      if (lw == 'bhk' || lw == 'rk') return lw.toUpperCase();
      if (lw == 'in' || lw == 'for' || lw == 'at' || lw == 'and') return lw;
      if (w.isEmpty) return w;
      return w[0].toUpperCase() + w.substring(1).toLowerCase();
    });
    return words.join(' ');
  }

  static HouseChecklist _extractChecklist(String text) {
    final lower = text.toLowerCase();
    var vastu = '';
    for (final dir in kVastuDirections) {
      if (RegExp(
        '\\b${RegExp.escape(dir.toLowerCase())}\\s+facing\\b',
      ).hasMatch(lower)) {
        vastu = dir;
        break;
      }
    }
    return HouseChecklist(
      vastu: vastu,
      waterSupply:
          RegExp(r'24\s*[x×/]\s*7\s*water').hasMatch(lower) ? true : null,
      powerBackup:
          lower.contains('power backup') || lower.contains('dg backup')
          ? true
          : null,
      coveredParking:
          lower.contains('covered parking') || lower.contains('car parking')
          ? true
          : null,
      lift: RegExp(r'\blift\b|\belevator\b').hasMatch(lower) ? true : null,
      gatedSociety:
          lower.contains('gated society') || lower.contains('gated community')
          ? true
          : null,
    );
  }

  // ---------------------------------------------------------------------------
  // HTML / JSON-LD helpers
  // ---------------------------------------------------------------------------

  static Map<String, String> _extractMetaTags(String html) {
    final result = <String, String>{};
    final tagRegex = RegExp(r'<meta\b[^>]*>', caseSensitive: false);
    final attrRegex = RegExp(
      r'''([a-zA-Z0-9_:\-]+)\s*=\s*(?:"([^"]*)"|'([^']*)'|([^\s>]+))''',
    );
    for (final tagMatch in tagRegex.allMatches(html)) {
      final tag = tagMatch.group(0)!;
      String? key;
      String? content;
      for (final attr in attrRegex.allMatches(tag)) {
        final name = attr.group(1)!.toLowerCase();
        final value = attr.group(2) ?? attr.group(3) ?? attr.group(4) ?? '';
        if (name == 'property' || name == 'name') {
          key = value.toLowerCase().trim();
        } else if (name == 'content') {
          content = value.trim();
        }
      }
      if (key != null && content != null && content.isNotEmpty) {
        result.putIfAbsent(key, () => content!);
      }
    }
    return result;
  }

  static String _extractHtmlTitle(String html) {
    final m = RegExp(
      r'<title[^>]*>(.*?)</title>',
      caseSensitive: false,
      dotAll: true,
    ).firstMatch(html);
    return m?.group(1) ?? '';
  }

  static List<dynamic> _extractJsonLdBlocks(String html) {
    final blocks = <dynamic>[];
    final rx = RegExp(
      r'''<script[^>]*type\s*=\s*["']application/ld\+json["'][^>]*>(.*?)</script>''',
      caseSensitive: false,
      dotAll: true,
    );
    for (final m in rx.allMatches(html)) {
      final raw = m.group(1)?.trim() ?? '';
      if (raw.isEmpty) continue;
      try {
        blocks.add(jsonDecode(raw));
      } catch (_) {}
    }
    return blocks;
  }

  static void _walkJsonLd(dynamic node, void Function(Map<String, dynamic>) fn) {
    if (node is Map) {
      final map = Map<String, dynamic>.from(node);
      fn(map);
      if (map['@graph'] is List) {
        for (final item in map['@graph'] as List) {
          _walkJsonLd(item, fn);
        }
      }
    } else if (node is List) {
      for (final item in node) {
        _walkJsonLd(item, fn);
      }
    }
  }

  static String _formatJsonLdAddress(dynamic raw) {
    if (raw is String) return _cleanHtmlText(raw);
    if (raw is Map) {
      final parts = <String>[
        for (final k in const <String>[
          'streetAddress',
          'addressLocality',
          'addressRegion',
          'postalCode',
        ])
          if (raw[k] is String && (raw[k] as String).trim().isNotEmpty)
            _cleanHtmlText(raw[k] as String),
      ];
      return parts.join(', ');
    }
    return '';
  }

  static num? _parseRawNumber(Object? raw) {
    if (raw is num) return raw;
    if (raw is String) {
      return num.tryParse(raw.replaceAll(RegExp(r'[^0-9.]'), ''));
    }
    return null;
  }

  static String _currencySymbolFromCode(String code) => switch (code
      .toUpperCase()) {
    'INR' => '₹',
    'USD' => r'$',
    'EUR' => '€',
    'GBP' => '£',
    _ => '₹',
  };

  static String? _resolveImageUrl(String? raw, String baseUrl) {
    final trimmed = raw?.trim() ?? '';
    if (trimmed.isEmpty) return null;
    final resolved = Uri.tryParse(baseUrl)?.resolve(trimmed);
    if (resolved == null) return null;
    if (resolved.scheme != 'http' && resolved.scheme != 'https') return null;
    return resolved.toString();
  }

  static String _cleanHtmlText(String input) {
    var out = input
        .replaceAll('&amp;', '&')
        .replaceAll('&quot;', '"')
        .replaceAll('&#39;', "'")
        .replaceAll('&apos;', "'")
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll('&nbsp;', ' ')
        .replaceAll('&#8377;', '₹')
        .replaceAll(RegExp(r'\s+'), ' ');
    return out.trim();
  }
}
