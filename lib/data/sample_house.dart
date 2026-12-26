import '../models/house.dart';
import '../utils/formatters.dart';

/// A fully-formed example home so a brand-new user can explore Perch in one
/// tap. It is India-first (rupees, Bengaluru address, +91 contact) and uses
/// bundled, credited photos. It can be edited or deleted freely.
House buildSampleHouse({DateTime? now, String? currency}) {
  final created = now ?? DateTime.now();
  final symbol = kSupportedCurrencies.contains(currency) ? currency! : '₹';
  final price = switch (symbol) {
    '₹' => 12500000, // ₹1,25,00,000 — one crore twenty-five lakh
    '€' => 625000,
    '£' => 565000,
    _ => 685000,
  };
  return House(
    id: House.newId(),
    title: 'Mango Tree Villa',
    address: '412, 12th Main, Indiranagar, Bengaluru 560038',
    price: price,
    currency: symbol,
    beds: 3,
    baths: 3,
    areaSqft: 1720,
    listingUrl: 'https://www.housing.com/',
    mapsUrl: '',
    contactName: 'Ananya Iyer',
    contactRole: 'Listing agent · Prestige Realty',
    contactPhone: '+91 98450 12345',
    contactEmail: 'ananya.iyer@example.com',
    notes:
        'Sample home — feel free to edit or delete me.\n\n'
        'Loved the light-filled living room and the big mango tree in the front yard. '
        'Quiet street. Ask about the roof age, covered parking and whether the kitchen appliances stay.',
    status: HouseStatus.tourBooked,
    photos: const <String>[
      'asset:assets/sample-cover.jpg',
      'asset:assets/sample-front.jpg',
      'asset:assets/sample-dining.jpg',
    ],
    checklist: const HouseChecklist(
      vastu: 'East',
      waterSupply: true,
      powerBackup: true,
      coveredParking: true,
      lift: false,
      gatedSociety: true,
      carpetAreaSqft: 1380,
      superBuiltUpAreaSqft: 1720,
      monthlyMaintenance: 4500,
    ),
    latitude: 12.9716,
    longitude: 77.6412,
    createdAt: created,
    updatedAt: created,
  );
}
