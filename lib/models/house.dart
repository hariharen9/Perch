import 'dart:math';

/// Where a home stands in the hunting journey.
enum HouseStatus { saved, contacted, tourBooked, visited, offerMade, passed }

/// The single source of truth in Perch is tiny on purpose: a list of homes
/// stored as JSON on-device. Photos live as files next to that JSON.
class House {
  const House({
    required this.id,
    this.title = '',
    this.address = '',
    this.price,
    this.currency = '₹',
    this.beds,
    this.baths,
    this.areaSqft,
    this.listingUrl = '',
    this.mapsUrl = '',
    this.contactName = '',
    this.contactRole = '',
    this.contactPhone = '',
    this.contactEmail = '',
    this.notes = '',
    this.status = HouseStatus.saved,
    this.photos = const [],
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String title;
  final String address;
  final int? price;
  final String currency;
  final num? beds;
  final num? baths;
  final int? areaSqft;
  final String listingUrl;
  final String mapsUrl;
  final String contactName;
  final String contactRole;
  final String contactPhone;
  final String contactEmail;
  final String notes;
  final HouseStatus status;

  /// Ordered gallery. The first entry is the cover. Entries are either an
  /// absolute file path in app storage or `asset:assets/...` for the sample.
  final List<String> photos;
  final DateTime createdAt;
  final DateTime updatedAt;

  static final Random _random = Random();

  static String newId() {
    final time = DateTime.now().microsecondsSinceEpoch.toRadixString(36);
    final noise = _random.nextInt(0x7fffffff).toRadixString(36);
    return '$time-$noise';
  }

  bool get hasContact =>
      contactName.trim().isNotEmpty ||
      contactRole.trim().isNotEmpty ||
      contactPhone.trim().isNotEmpty ||
      contactEmail.trim().isNotEmpty;

  bool get hasSpecs => beds != null || baths != null || areaSqft != null;

  /// A home always needs something to call it by in the UI.
  String get displayTitle {
    final name = title.trim();
    if (name.isNotEmpty) return name;
    final place = address.trim();
    if (place.isNotEmpty) return place;
    return 'Untitled home';
  }

  String get coverPhoto => photos.isEmpty ? '' : photos.first;

  static const Object _unset = Object();

  House copyWith({
    String? id,
    String? title,
    String? address,
    Object? price = _unset,
    String? currency,
    Object? beds = _unset,
    Object? baths = _unset,
    Object? areaSqft = _unset,
    String? listingUrl,
    String? mapsUrl,
    String? contactName,
    String? contactRole,
    String? contactPhone,
    String? contactEmail,
    String? notes,
    HouseStatus? status,
    List<String>? photos,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return House(
      id: id ?? this.id,
      title: title ?? this.title,
      address: address ?? this.address,
      price: identical(price, _unset) ? this.price : price as int?,
      currency: currency ?? this.currency,
      beds: identical(beds, _unset) ? this.beds : beds as num?,
      baths: identical(baths, _unset) ? this.baths : baths as num?,
      areaSqft: identical(areaSqft, _unset) ? this.areaSqft : areaSqft as int?,
      listingUrl: listingUrl ?? this.listingUrl,
      mapsUrl: mapsUrl ?? this.mapsUrl,
      contactName: contactName ?? this.contactName,
      contactRole: contactRole ?? this.contactRole,
      contactPhone: contactPhone ?? this.contactPhone,
      contactEmail: contactEmail ?? this.contactEmail,
      notes: notes ?? this.notes,
      status: status ?? this.status,
      photos: photos ?? this.photos,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'title': title,
      'address': address,
      'price': price,
      'currency': currency,
      'beds': beds,
      'baths': baths,
      'areaSqft': areaSqft,
      'listingUrl': listingUrl,
      'mapsUrl': mapsUrl,
      'contactName': contactName,
      'contactRole': contactRole,
      'contactPhone': contactPhone,
      'contactEmail': contactEmail,
      'notes': notes,
      'status': status.name,
      'photos': photos,
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': updatedAt.toIso8601String(),
    };
  }

  factory House.fromJson(Map<String, dynamic> json) {
    final now = DateTime.now();
    final created = DateTime.tryParse(_string(json['createdAt'])) ?? now;
    final updated = DateTime.tryParse(_string(json['updatedAt'])) ?? created;

    final rawPhotos = json['photos'];
    final photos = rawPhotos is List
        ? rawPhotos
              .whereType<String>()
              .where((p) => p.trim().isNotEmpty)
              .toList()
        : const <String>[];

    return House(
      id: _string(json['id']),
      title: _string(json['title']),
      address: _string(json['address']),
      price: _intOrNull(json['price']),
      currency: _string(json['currency'], fallback: '₹'),
      beds: _numOrNull(json['beds']),
      baths: _numOrNull(json['baths']),
      areaSqft: _intOrNull(json['areaSqft']),
      listingUrl: _string(json['listingUrl']),
      mapsUrl: _string(json['mapsUrl']),
      contactName: _string(json['contactName']),
      contactRole: _string(json['contactRole']),
      contactPhone: _string(json['contactPhone']),
      contactEmail: _string(json['contactEmail']),
      notes: _string(json['notes']),
      status: HouseStatus.values.firstWhere(
        (s) => s.name == json['status'],
        orElse: () => HouseStatus.saved,
      ),
      photos: photos,
      createdAt: created,
      updatedAt: updated,
    );
  }

  static String _string(Object? value, {String fallback = ''}) {
    return value is String ? value : fallback;
  }

  static int? _intOrNull(Object? value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value);
    return null;
  }

  static num? _numOrNull(Object? value) {
    if (value is num) return value;
    if (value is String) return num.tryParse(value);
    return null;
  }
}
