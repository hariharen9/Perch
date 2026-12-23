import 'package:perch/data/house_repository.dart';
import 'package:perch/models/house.dart';

/// In-memory repository so tests never touch the disk or platform channels.
class FakeHouseRepository implements HouseRepository {
  FakeHouseRepository({List<House> initial = const <House>[]})
    : stored = List<House>.of(initial);

  List<House> stored;
  bool failNextLoad = false;
  bool failNextSave = false;
  bool failNextDelete = false;
  int loadCount = 0;
  int saveCount = 0;
  int importCount = 0;
  final List<String> deleted = <String>[];

  @override
  Future<List<House>> loadHouses() async {
    loadCount++;
    if (failNextLoad) {
      failNextLoad = false;
      throw Exception('load failed');
    }
    return List<House>.of(stored);
  }

  @override
  Future<void> saveHouses(List<House> houses) async {
    saveCount++;
    if (failNextSave) {
      failNextSave = false;
      throw Exception('save failed');
    }
    stored = List<House>.of(houses);
  }

  @override
  Future<String> importPhoto(String sourcePath, String houseId) async {
    importCount++;
    final name = sourcePath.split(RegExp(r'[\\/]')).last;
    return '/mem/photos/${houseId}_${importCount}_$name';
  }

  @override
  Future<void> deletePhoto(String path) async {
    if (failNextDelete) {
      failNextDelete = false;
      throw Exception('delete failed');
    }
    deleted.add(path);
  }
}

House makeHouse({
  String id = 'house-1',
  String title = 'Test Home',
  String address = '1 Test Street',
  int? price = 500000,
  String currency = r'$',
  num? beds = 3,
  num? baths = 2,
  int? areaSqft = 1500,
  String listingUrl = '',
  String mapsUrl = '',
  String contactName = '',
  String contactRole = '',
  String contactPhone = '',
  String contactEmail = '',
  String notes = '',
  HouseStatus status = HouseStatus.saved,
  List<String> photos = const <String>[],
  DateTime? createdAt,
  DateTime? updatedAt,
}) {
  final created = createdAt ?? DateTime(2026, 12, 1, 9);
  return House(
    id: id,
    title: title,
    address: address,
    price: price,
    currency: currency,
    beds: beds,
    baths: baths,
    areaSqft: areaSqft,
    listingUrl: listingUrl,
    mapsUrl: mapsUrl,
    contactName: contactName,
    contactRole: contactRole,
    contactPhone: contactPhone,
    contactEmail: contactEmail,
    notes: notes,
    status: status,
    photos: photos,
    createdAt: created,
    updatedAt: updatedAt ?? created,
  );
}
