import 'dart:math';

/// Where a home stands in the hunting journey.
enum HouseStatus { saved, contacted, tourBooked, visited, offerMade, passed }

/// Common Vastu facing directions used when evaluating Indian homes.
const List<String> kVastuDirections = <String>[
  'North',
  'North-East',
  'East',
  'South-East',
  'South',
  'South-West',
  'West',
  'North-West',
];

/// India-first due-diligence checklist attached to each saved home.
/// Booleans are tri-state: `null` means not checked yet, `true` means yes,
/// and `false` means no.
class HouseChecklist {
  const HouseChecklist({
    this.vastu = '',
    this.waterSupply,
    this.powerBackup,
    this.coveredParking,
    this.lift,
    this.gatedSociety,
    this.carpetAreaSqft,
    this.superBuiltUpAreaSqft,
    this.monthlyMaintenance,
  });

  final String vastu;
  final bool? waterSupply;
  final bool? powerBackup;
  final bool? coveredParking;
  final bool? lift;
  final bool? gatedSociety;
  final int? carpetAreaSqft;
  final int? superBuiltUpAreaSqft;
  final int? monthlyMaintenance;

  bool get hasAmenities =>
      waterSupply != null ||
      powerBackup != null ||
      coveredParking != null ||
      lift != null ||
      gatedSociety != null;

  bool get hasAreas => carpetAreaSqft != null || superBuiltUpAreaSqft != null;

  bool get hasAny =>
      vastu.trim().isNotEmpty ||
      hasAmenities ||
      hasAreas ||
      monthlyMaintenance != null;

  int get yesCount {
    var count = 0;
    if (waterSupply == true) count++;
    if (powerBackup == true) count++;
    if (coveredParking == true) count++;
    if (lift == true) count++;
    if (gatedSociety == true) count++;
    return count;
  }

  int get answeredCount {
    var count = 0;
    if (waterSupply != null) count++;
    if (powerBackup != null) count++;
    if (coveredParking != null) count++;
    if (lift != null) count++;
    if (gatedSociety != null) count++;
    return count;
  }

  /// Percentage of super built-up area that is usable carpet area.
  int? get carpetRatioPercent {
    final carpet = carpetAreaSqft;
    final sbu = superBuiltUpAreaSqft;
    if (carpet == null || sbu == null || carpet <= 0 || sbu <= 0) return null;
    if (carpet > sbu) return null;
    return ((carpet / sbu) * 100).round();
  }

  static const Object _unset = Object();

  HouseChecklist copyWith({
    String? vastu,
    Object? waterSupply = _unset,
    Object? powerBackup = _unset,
    Object? coveredParking = _unset,
    Object? lift = _unset,
    Object? gatedSociety = _unset,
    Object? carpetAreaSqft = _unset,
    Object? superBuiltUpAreaSqft = _unset,
    Object? monthlyMaintenance = _unset,
  }) {
    return HouseChecklist(
      vastu: vastu ?? this.vastu,
      waterSupply: identical(waterSupply, _unset)
          ? this.waterSupply
          : waterSupply as bool?,
      powerBackup: identical(powerBackup, _unset)
          ? this.powerBackup
          : powerBackup as bool?,
      coveredParking: identical(coveredParking, _unset)
          ? this.coveredParking
          : coveredParking as bool?,
      lift: identical(lift, _unset) ? this.lift : lift as bool?,
      gatedSociety: identical(gatedSociety, _unset)
          ? this.gatedSociety
          : gatedSociety as bool?,
      carpetAreaSqft: identical(carpetAreaSqft, _unset)
          ? this.carpetAreaSqft
          : carpetAreaSqft as int?,
      superBuiltUpAreaSqft: identical(superBuiltUpAreaSqft, _unset)
          ? this.superBuiltUpAreaSqft
          : superBuiltUpAreaSqft as int?,
      monthlyMaintenance: identical(monthlyMaintenance, _unset)
          ? this.monthlyMaintenance
          : monthlyMaintenance as int?,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'vastu': vastu,
    'waterSupply': waterSupply,
    'powerBackup': powerBackup,
    'coveredParking': coveredParking,
    'lift': lift,
    'gatedSociety': gatedSociety,
    'carpetAreaSqft': carpetAreaSqft,
    'superBuiltUpAreaSqft': superBuiltUpAreaSqft,
    'monthlyMaintenance': monthlyMaintenance,
  };

  factory HouseChecklist.fromJson(Map<String, dynamic> json) {
    bool? boolOrNull(Object? value) => value is bool ? value : null;
    int? intOrNull(Object? value) {
      if (value is int) return value > 0 ? value : null;
      if (value is num) {
        final v = value.toInt();
        return v > 0 ? v : null;
      }
      if (value is String) {
        final v = int.tryParse(value);
        return v != null && v > 0 ? v : null;
      }
      return null;
    }

    final rawVastu = json['vastu'];
    return HouseChecklist(
      vastu: rawVastu is String ? rawVastu.trim() : '',
      waterSupply: boolOrNull(json['waterSupply']),
      powerBackup: boolOrNull(json['powerBackup']),
      coveredParking: boolOrNull(json['coveredParking']),
      lift: boolOrNull(json['lift']),
      gatedSociety: boolOrNull(json['gatedSociety']),
      carpetAreaSqft: intOrNull(json['carpetAreaSqft']),
      superBuiltUpAreaSqft: intOrNull(json['superBuiltUpAreaSqft']),
      monthlyMaintenance: intOrNull(json['monthlyMaintenance']),
    );
  }
}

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
    this.checklist = const HouseChecklist(),
    this.tourDateTime,
    this.tourReminderMinutesBefore,
    this.latitude,
    this.longitude,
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
  final HouseChecklist checklist;
  final DateTime? tourDateTime;
  final int? tourReminderMinutesBefore;
  final double? latitude;
  final double? longitude;
  final DateTime createdAt;
  final DateTime updatedAt;

  bool get hasCoordinates =>
      latitude != null &&
      longitude != null &&
      latitude! >= -90 &&
      latitude! <= 90 &&
      longitude! >= -180 &&
      longitude! <= 180;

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
    HouseChecklist? checklist,
    Object? tourDateTime = _unset,
    Object? tourReminderMinutesBefore = _unset,
    Object? latitude = _unset,
    Object? longitude = _unset,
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
      checklist: checklist ?? this.checklist,
      tourDateTime: identical(tourDateTime, _unset)
          ? this.tourDateTime
          : tourDateTime as DateTime?,
      tourReminderMinutesBefore: identical(tourReminderMinutesBefore, _unset)
          ? this.tourReminderMinutesBefore
          : tourReminderMinutesBefore as int?,
      latitude: identical(latitude, _unset)
          ? this.latitude
          : latitude as double?,
      longitude: identical(longitude, _unset)
          ? this.longitude
          : longitude as double?,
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
      'checklist': checklist.toJson(),
      'tourDateTime': tourDateTime?.toIso8601String(),
      'tourReminderMinutesBefore': tourReminderMinutesBefore,
      'latitude': latitude,
      'longitude': longitude,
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

    final rawChecklist = json['checklist'];
    final checklist = rawChecklist is Map
        ? HouseChecklist.fromJson(Map<String, dynamic>.from(rawChecklist))
        : const HouseChecklist();

    final rawTour = json['tourDateTime'];
    final tourDateTime = rawTour is String ? DateTime.tryParse(rawTour) : null;
    final tourReminder = _intOrNull(json['tourReminderMinutesBefore']);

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
      checklist: checklist,
      tourDateTime: tourDateTime,
      tourReminderMinutesBefore: tourReminder != null && tourReminder >= 0
          ? tourReminder
          : null,
      latitude: _doubleOrNull(json['latitude']),
      longitude: _doubleOrNull(json['longitude']),
      createdAt: created,
      updatedAt: updated,
    );
  }

  static double? _doubleOrNull(Object? value) {
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value);
    return null;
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
