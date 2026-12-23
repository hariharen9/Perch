import '../models/house.dart';

enum HouseSort { newest, recentlyUpdated, priceLowHigh, priceHighLow }

extension HouseSortLabel on HouseSort {
  String get label => switch (this) {
    HouseSort.newest => 'Newest first',
    HouseSort.recentlyUpdated => 'Recently updated',
    HouseSort.priceLowHigh => 'Price: low to high',
    HouseSort.priceHighLow => 'Price: high to low',
  };
}

/// Pure filter + sort used by the home screen. Kept out of widgets so the
/// behavior is easy to reason about and test.
List<House> queryHouses(
  List<House> houses, {
  String query = '',
  HouseStatus? status,
  HouseSort sort = HouseSort.newest,
}) {
  final tokens = query
      .toLowerCase()
      .trim()
      .split(RegExp(r'\s+'))
      .where((t) => t.isNotEmpty)
      .toList(growable: false);

  final filtered = houses.where((house) {
    if (status != null && house.status != status) return false;
    if (tokens.isEmpty) return true;

    final haystack = <String>[
      house.title,
      house.address,
      house.contactName,
      house.contactRole,
      house.contactPhone,
      house.contactEmail,
      house.notes,
      house.currency,
      if (house.price != null) house.price.toString(),
    ].join('\n').toLowerCase();

    return tokens.every(haystack.contains);
  }).toList();

  int newestFirst(House a, House b) {
    final created = b.createdAt.compareTo(a.createdAt);
    return created != 0 ? created : b.id.compareTo(a.id);
  }

  int priceCompare(House a, House b, {required bool ascending}) {
    final pa = a.price;
    final pb = b.price;
    if (pa == null && pb == null) return newestFirst(a, b);
    if (pa == null) return 1; // Homes without a price always sink to the end.
    if (pb == null) return -1;
    final cmp = ascending ? pa.compareTo(pb) : pb.compareTo(pa);
    return cmp != 0 ? cmp : newestFirst(a, b);
  }

  switch (sort) {
    case HouseSort.newest:
      filtered.sort(newestFirst);
    case HouseSort.recentlyUpdated:
      filtered.sort((a, b) {
        final updated = b.updatedAt.compareTo(a.updatedAt);
        return updated != 0 ? updated : newestFirst(a, b);
      });
    case HouseSort.priceLowHigh:
      filtered.sort((a, b) => priceCompare(a, b, ascending: true));
    case HouseSort.priceHighLow:
      filtered.sort((a, b) => priceCompare(a, b, ascending: false));
  }

  return filtered;
}

/// Status counts drive both the filter chips and the friendly header summary.
Map<HouseStatus, int> statusCounts(List<House> houses) {
  final counts = <HouseStatus, int>{
    for (final status in HouseStatus.values) status: 0,
  };
  for (final house in houses) {
    counts[house.status] = (counts[house.status] ?? 0) + 1;
  }
  return counts;
}
