import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Preset icon types for saved commute anchor pins.
enum CommutePinKind { office, school, family, metro, gym, custom }

extension CommutePinKindStyle on CommutePinKind {
  String get label => switch (this) {
    CommutePinKind.office => 'Office',
    CommutePinKind.school => 'School',
    CommutePinKind.family => 'Parents',
    CommutePinKind.metro => 'Metro',
    CommutePinKind.gym => 'Gym',
    CommutePinKind.custom => 'Place',
  };

  IconData get icon => switch (this) {
    CommutePinKind.office => Icons.work_outline_rounded,
    CommutePinKind.school => Icons.school_outlined,
    CommutePinKind.family => Icons.family_restroom_rounded,
    CommutePinKind.metro => Icons.directions_subway_outlined,
    CommutePinKind.gym => Icons.fitness_center_rounded,
    CommutePinKind.custom => Icons.push_pin_outlined,
  };
}

/// A saved reference pin (e.g. Office, School, Parents' house) used to show
/// distance and commute context for every pinned home.
class CommutePin {
  const CommutePin({
    required this.id,
    required this.label,
    required this.kind,
    required this.latitude,
    required this.longitude,
  });

  final String id;
  final String label;
  final CommutePinKind kind;
  final double latitude;
  final double longitude;

  String get displayLabel => label.trim().isNotEmpty ? label.trim() : kind.label;

  static String newId() {
    final t = DateTime.now().microsecondsSinceEpoch.toRadixString(36);
    final r = math.Random().nextInt(0xffffff).toRadixString(36);
    return 'pin-$t-$r';
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'label': label,
    'kind': kind.name,
    'latitude': latitude,
    'longitude': longitude,
  };

  factory CommutePin.fromJson(Map<String, dynamic> json) {
    final lat = (json['latitude'] as num?)?.toDouble();
    final lng = (json['longitude'] as num?)?.toDouble();
    if (lat == null || lng == null) {
      throw const FormatException('Invalid commute pin coordinates');
    }
    return CommutePin(
      id: json['id'] is String ? json['id'] as String : newId(),
      label: json['label'] is String ? json['label'] as String : '',
      kind: CommutePinKind.values.firstWhere(
        (k) => k.name == json['kind'],
        orElse: () => CommutePinKind.custom,
      ),
      latitude: lat,
      longitude: lng,
    );
  }
}

/// Coordinate pair extracted from a Maps URL or geocoder result.
typedef GeoPoint = ({double lat, double lng});

bool isValidLatLng(double? lat, double? lng) {
  if (lat == null || lng == null) return false;
  if (lat.isNaN || lng.isNaN || lat.isInfinite || lng.isInfinite) return false;
  return lat >= -90 && lat <= 90 && lng >= -180 && lng <= 180;
}

/// Extracts latitude/longitude from common Google Maps URL formats:
/// - `https://www.google.com/maps/place/.../@12.9716,77.5946,15z`
/// - `https://www.google.com/maps?q=12.9716,77.5946`
/// - `https://maps.google.com/?ll=12.9716,77.5946`
/// - `...!3d12.9716!4d77.5946...`
/// - Plain `"12.9716, 77.5946"`
GeoPoint? parseCoordsFromMapsUrl(String input) {
  final text = input.trim();
  if (text.isEmpty) return null;

  GeoPoint? validate(String? latStr, String? lngStr) {
    if (latStr == null || lngStr == null) return null;
    final lat = double.tryParse(latStr);
    final lng = double.tryParse(lngStr);
    if (!isValidLatLng(lat, lng)) return null;
    return (lat: lat!, lng: lng!);
  }

  // !3dLAT!4dLNG (Google Maps precise place pin)
  final pin = RegExp(
    r'!3d(-?\d+(?:\.\d+)?)!4d(-?\d+(?:\.\d+)?)',
  ).firstMatch(text);
  if (pin != null) {
    final point = validate(pin.group(1), pin.group(2));
    if (point != null) return point;
  }

  // @LAT,LNG
  final at = RegExp(
    r'@(-?\d+(?:\.\d+)?)\s*,\s*(-?\d+(?:\.\d+)?)',
  ).firstMatch(text);
  if (at != null) {
    final point = validate(at.group(1), at.group(2));
    if (point != null) return point;
  }

  // Query param ?q=lat,lng / ?query=lat,lng / ?ll=lat,lng
  final uri = Uri.tryParse(text);
  if (uri != null) {
    for (final key in const <String>['q', 'query', 'll', 'center']) {
      final value = uri.queryParameters[key];
      if (value == null) continue;
      final m = RegExp(
        r'^\s*(-?\d+(?:\.\d+)?)\s*,\s*(-?\d+(?:\.\d+)?)\s*$',
      ).firstMatch(value);
      if (m != null) {
        final point = validate(m.group(1), m.group(2));
        if (point != null) return point;
      }
    }
  }

  // Plain coordinate pair.
  final plain = RegExp(
    r'^\s*(-?\d+(?:\.\d+)?)\s*,\s*(-?\d+(?:\.\d+)?)\s*$',
  ).firstMatch(text);
  if (plain != null) {
    return validate(plain.group(1), plain.group(2));
  }
  return null;
}

/// Great-circle distance in kilometers using the Haversine formula.
double haversineKm(double lat1, double lng1, double lat2, double lng2) {
  const earthRadiusKm = 6371.0;
  double toRad(double deg) => deg * math.pi / 180.0;
  final dLat = toRad(lat2 - lat1);
  final dLng = toRad(lng2 - lng1);
  final a =
      math.sin(dLat / 2) * math.sin(dLat / 2) +
      math.cos(toRad(lat1)) *
          math.cos(toRad(lat2)) *
          math.sin(dLng / 2) *
          math.sin(dLng / 2);
  final c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
  return earthRadiusKm * c;
}

String formatDistanceKm(double km) {
  if (km < 1.0) {
    final meters = (km * 1000).round();
    return '$meters m';
  }
  if (km < 10.0) {
    return '${km.toStringAsFixed(1)} km';
  }
  return '${km.round()} km';
}

/// Realistic urban road-commute range estimate for Indian cities.
/// Straight-line distance is multiplied by ~1.35 road factor; speed ranges
/// between ~26 km/h (off-peak) and ~15 km/h (peak traffic).
String estimateCommuteLabel(double straightLineKm) {
  final roadKm = straightLineKm * 1.35;
  final lowMin = math.max(3, (roadKm / 26 * 60).round());
  final highMin = math.max(lowMin + 4, (roadKm / 15 * 60).round());
  if (highMin < 60) {
    return '$lowMin–$highMin min';
  }
  String fmt(int mins) {
    final h = mins ~/ 60;
    final m = mins % 60;
    return m == 0 ? '${h}h' : '${h}h ${m}m';
  }

  return '${fmt(lowMin)}–${fmt(highMin)}';
}

class GeocodedPlace {
  const GeocodedPlace({
    required this.displayName,
    required this.latitude,
    required this.longitude,
  });

  final String displayName;
  final double latitude;
  final double longitude;
}

/// Lightweight, key-free geocoding backed by OpenStreetMap Nominatim.
/// Politely biased toward India with a short timeout and graceful failures.
abstract final class GeocodingService {
  static Future<List<GeocodedPlace>> search(
    String query, {
    int limit = 4,
  }) async {
    final q = query.trim();
    if (q.length < 3) return const <GeocodedPlace>[];
    final uri = Uri.https('nominatim.openstreetmap.org', '/search', <String, String>{
      'q': q,
      'format': 'json',
      'limit': '$limit',
      'countrycodes': 'in',
    });
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 6);
    try {
      final req = await client.getUrl(uri).timeout(const Duration(seconds: 6));
      req.headers.set(
        HttpHeaders.userAgentHeader,
        'PerchHouseHunter/1.0 (https://hariharen.space)',
      );
      req.headers.set(HttpHeaders.acceptHeader, 'application/json');
      final res = await req.close().timeout(const Duration(seconds: 6));
      if (res.statusCode < 200 || res.statusCode >= 300) {
        return const <GeocodedPlace>[];
      }
      final body = await res.transform(utf8.decoder).join();
      final decoded = jsonDecode(body);
      if (decoded is! List) return const <GeocodedPlace>[];
      final results = <GeocodedPlace>[];
      for (final item in decoded) {
        if (item is! Map) continue;
        final lat = double.tryParse('${item['lat']}');
        final lng = double.tryParse('${item['lon']}');
        if (!isValidLatLng(lat, lng)) continue;
        final name = item['display_name'] is String
            ? (item['display_name'] as String).trim()
            : q;
        results.add(
          GeocodedPlace(displayName: name, latitude: lat!, longitude: lng!),
        );
      }
      return results;
    } catch (_) {
      return const <GeocodedPlace>[];
    } finally {
      client.close(force: true);
    }
  }
}
