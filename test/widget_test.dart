import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:perch/app.dart';
import 'package:perch/data/house_store.dart';
import 'package:perch/data/sample_house.dart';
import 'package:perch/models/house.dart';
import 'package:perch/screens/house_form_screen.dart';
import 'package:perch/screens/photo_viewer_screen.dart';
import 'package:perch/theme/perch_theme.dart';
import 'package:perch/widgets/house_card.dart';

import 'support/fakes.dart';

/// Gives widget tests a phone-sized canvas, a stable locale, and cleans up.
void usePhoneSurface(WidgetTester tester) {
  tester.view.physicalSize = const Size(1080, 2340);
  tester.view.devicePixelRatio = 2.625;
  tester.platformDispatcher.localeTestValue = const Locale('en', 'US');
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.platformDispatcher.clearLocaleTestValue);
}

Future<HouseStore> pumpPerch(
  WidgetTester tester,
  FakeHouseRepository repo,
) async {
  final store = HouseStore(repo);
  await store.load();
  await tester.pumpWidget(PerchApp(store: store));
  await tester.pumpAndSettle();
  return store;
}

Future<void> openForm(
  WidgetTester tester,
  HouseStore store, {
  House? existing,
  required ValueChanged<HouseFormResult?> onResult,
}) async {
  await tester.pumpWidget(
    HouseStoreScope(
      store: store,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildPerchTheme(),
        home: _FormHarness(existing: existing, onResult: onResult),
      ),
    ),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const ValueKey<String>('open_form')));
  await tester.pumpAndSettle();
}

Future<void> enterField(WidgetTester tester, String key, String value) async {
  final field = find.byKey(ValueKey<String>(key));
  await tester.ensureVisible(field);
  await tester.pumpAndSettle();
  await tester.enterText(field, value);
  await tester.pump();
}

class _FormHarness extends StatelessWidget {
  const _FormHarness({this.existing, required this.onResult});

  final House? existing;
  final ValueChanged<HouseFormResult?> onResult;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Builder(
          builder: (context) => FilledButton(
            key: const ValueKey<String>('open_form'),
            onPressed: () async {
              final result = await Navigator.of(context).push<HouseFormResult>(
                MaterialPageRoute<HouseFormResult>(
                  builder: (_) => HouseFormScreen(house: existing),
                ),
              );
              onResult(result);
            },
            child: const Text('Open form'),
          ),
        ),
      ),
    );
  }
}

/// Registers the bundled brand fonts so widget tests lay out text at its real
/// width instead of the square-glyph test font.
Future<void> loadPerchFonts() async {
  Future<ByteData> read(String path) async {
    final bytes = await File(path).readAsBytes();
    return ByteData.sublistView(Uint8List.fromList(bytes));
  }

  final manrope = FontLoader('Manrope');
  for (final weight in <String>[
    'Regular',
    'Medium',
    'SemiBold',
    'Bold',
    'ExtraBold',
  ]) {
    manrope.addFont(read('assets/fonts/Manrope-$weight.ttf'));
  }
  await manrope.load();

  final fraunces = FontLoader('Fraunces');
  for (final weight in <String>['SemiBold', 'Bold']) {
    fraunces.addFont(read('assets/fonts/Fraunces-$weight.ttf'));
  }
  await fraunces.load();
}

void main() {
  setUpAll(loadPerchFonts);

  group('Home', () {
    testWidgets('empty state welcomes you and adds a sample home', (
      tester,
    ) async {
      usePhoneSurface(tester);
      final repo = FakeHouseRepository();
      final store = await pumpPerch(tester, repo);

      expect(find.text('Your next place\nstarts here.'), findsOneWidget);
      expect(find.text('Explore with a sample home'), findsOneWidget);
      expect(find.text('Add your first home'), findsOneWidget);
      expect(find.byKey(const ValueKey<String>('add_home_fab')), findsNothing);

      await tester.tap(find.text('Explore with a sample home'));
      await tester.pumpAndSettle();

      expect(store.houses, hasLength(1));
      expect(store.houses.single.title, 'Cedar Lane Retreat');
      expect(repo.stored, hasLength(1));
      expect(repo.importCount, 0, reason: 'sample photos are bundled assets');
      expect(find.text('Cedar Lane Retreat'), findsOneWidget);
      expect(find.text(r'$685,000'), findsOneWidget);
      expect(find.text('Explore with a sample home'), findsNothing);
      expect(
        find.byKey(const ValueKey<String>('add_home_fab')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('search, status filters and sorting narrow the list', (
      tester,
    ) async {
      usePhoneSurface(tester);
      final repo = FakeHouseRepository(
        initial: <House>[
          makeHouse(
            id: 'maple',
            title: 'Maple House',
            address: '12 Oak Street',
            price: 500000,
            createdAt: DateTime(2026, 12, 1),
          ),
          makeHouse(
            id: 'cedar',
            title: 'Cedar Lane Retreat',
            address: '1428 Cedar Lane',
            price: 685000,
            status: HouseStatus.tourBooked,
            createdAt: DateTime(2026, 12, 2),
          ),
          makeHouse(
            id: 'oak',
            title: 'Oak Cottage',
            address: '9 Elm Road',
            price: 390000,
            status: HouseStatus.visited,
            createdAt: DateTime(2026, 12, 3),
          ),
        ],
      );
      await pumpPerch(tester, repo);

      expect(find.text('Oak Cottage'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'cedar');
      await tester.pumpAndSettle();
      expect(find.text('Cedar Lane Retreat'), findsOneWidget);
      expect(find.text('Oak Cottage'), findsNothing);
      expect(find.text('Maple House'), findsNothing);
      expect(find.text('Showing 1 of 3 homes'), findsOneWidget);

      await tester.tap(find.byTooltip('Clear search'));
      await tester.pumpAndSettle();
      expect(find.text('Showing 1 of 3 homes'), findsNothing);

      await tester.tap(find.byKey(const ValueKey<String>('filter_visited')));
      await tester.pumpAndSettle();
      expect(find.text('Oak Cottage'), findsOneWidget);
      expect(find.text('Cedar Lane Retreat'), findsNothing);
      expect(find.text('Showing 1 of 3 homes'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey<String>('filter_all')));
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Sort homes'));
      await tester.pumpAndSettle();
      expect(find.text('Recently updated'), findsOneWidget);
      await tester.tap(find.text('Price: high to low'));
      await tester.pumpAndSettle();

      final firstCard = tester.widget<HouseCard>(find.byType(HouseCard).first);
      expect(firstCard.house.title, 'Cedar Lane Retreat');
    });

    testWidgets('a new home can be added from the home screen', (tester) async {
      usePhoneSurface(tester);
      final repo = FakeHouseRepository();
      final store = await pumpPerch(tester, repo);

      await tester.tap(find.text('Add your first home'));
      await tester.pumpAndSettle();
      expect(find.text('Add a home'), findsOneWidget);

      await enterField(tester, 'field_title', 'Willow Cottage');
      await enterField(tester, 'field_address', '8 Willow Lane');
      await tester.tap(find.byKey(const ValueKey<String>('save_home')));
      await tester.pumpAndSettle();

      expect(store.houses, hasLength(1));
      expect(store.houses.single.title, 'Willow Cottage');
      expect(find.text('Willow Cottage'), findsOneWidget);
      expect(find.text('Willow Cottage added to your homes.'), findsOneWidget);
    });

    testWidgets('detail shows everything, edits, advances status and deletes', (
      tester,
    ) async {
      usePhoneSurface(tester);
      final sample = buildSampleHouse(
        now: DateTime(2026, 12, 20),
        currency: r'$',
      );
      final repo = FakeHouseRepository(initial: <House>[sample]);
      final store = await pumpPerch(tester, repo);

      // Open the sample from the list.
      await tester.tap(find.text('Cedar Lane Retreat'));
      await tester.pumpAndSettle();

      expect(find.text('Your progress'), findsOneWidget);
      expect(find.text('Open in Maps'), findsOneWidget);
      expect(find.text('View listing'), findsOneWidget);
      expect(find.text('Maya Bennett'), findsOneWidget);
      expect(find.textContaining('Sample home'), findsOneWidget);
      expect(find.byKey(const ValueKey<String>('detail_edit')), findsOneWidget);

      // Full-screen photo viewer opens from the gallery and closes again.
      await tester.tapAt(const Offset(205, 170));
      await tester.pumpAndSettle();
      expect(find.byType(PhotoViewerScreen), findsOneWidget);
      expect(find.text('1 / 3'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey<String>('viewer_close')));
      await tester.pumpAndSettle();
      expect(find.byType(PhotoViewerScreen), findsNothing);

      // Edit from the detail screen and return to the refreshed detail.
      await tester.tap(find.byKey(const ValueKey<String>('detail_edit')));
      await tester.pumpAndSettle();
      expect(find.text('Edit home'), findsOneWidget);
      expect(find.text('Save changes'), findsOneWidget);
      await enterField(tester, 'field_title', 'Cedar Lane Hideaway');
      await tester.tap(find.byKey(const ValueKey<String>('save_home')));
      await tester.pumpAndSettle();

      expect(store.houses.single.title, 'Cedar Lane Hideaway');
      expect(find.text('Cedar Lane Hideaway'), findsWidgets);
      expect(find.text('Changes saved.'), findsOneWidget);

      // Move along the pipeline from the status sheet.
      await tester.tap(find.byKey(const ValueKey<String>('open_status_sheet')));
      await tester.pumpAndSettle();
      expect(find.text('Where do things stand?'), findsOneWidget);
      await tester.tap(
        find.byKey(const ValueKey<String>('status_option_visited')),
      );
      await tester.pumpAndSettle();

      expect(store.houses.single.status, HouseStatus.visited);
      expect(repo.stored.single.status, HouseStatus.visited);
      expect(find.text('Moved to Visited.'), findsOneWidget);

      // Delete with confirmation, returning to the empty home screen.
      await tester.tap(find.byKey(const ValueKey<String>('detail_delete')));
      await tester.pumpAndSettle();
      expect(find.text('Delete this home?'), findsOneWidget);
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();

      expect(store.houses, isEmpty);
      expect(repo.stored, isEmpty);
      expect(
        repo.deleted,
        isEmpty,
        reason: 'bundled sample assets are never deleted',
      );
      expect(find.text('Your next place\nstarts here.'), findsOneWidget);
      expect(find.text('Cedar Lane Hideaway deleted.'), findsOneWidget);
    });
  });

  group('Add / edit form', () {
    testWidgets('validates, formats and saves a brand-new home', (
      tester,
    ) async {
      usePhoneSurface(tester);
      final repo = FakeHouseRepository();
      final store = HouseStore(repo);
      await store.load();
      HouseFormResult? result;

      await openForm(tester, store, onResult: (value) => result = value);
      expect(find.text('Add a home'), findsOneWidget);

      // Nothing filled in yet: identity error, nothing saved.
      await tester.tap(find.byKey(const ValueKey<String>('save_home')));
      await tester.pumpAndSettle();
      expect(
        find.text('Add a name or an address so you can recognize this home.'),
        findsOneWidget,
      );
      expect(result, isNull);
      expect(repo.stored, isEmpty);

      await enterField(tester, 'field_title', 'Oak House');
      expect(
        find.text('Add a name or an address so you can recognize this home.'),
        findsNothing,
      );
      await enterField(tester, 'field_price', '450000');
      await enterField(tester, 'field_beds', '3');
      await enterField(tester, 'field_baths', '2.5');
      await enterField(tester, 'field_area', '1720');
      await enterField(tester, 'field_listing', 'not a link');
      await enterField(tester, 'field_phone', '12');
      await enterField(tester, 'field_email', 'bad');

      final visited = find.text('Visited');
      await tester.ensureVisible(visited);
      await tester.pumpAndSettle();
      await tester.tap(visited);
      await tester.pumpAndSettle();

      // Invalid values are explained inline and block saving.
      await tester.tap(find.byKey(const ValueKey<String>('save_home')));
      await tester.pumpAndSettle();
      expect(result, isNull);
      expect(repo.stored, isEmpty);
      expect(
        find.text('Enter a full link, like zillow.com/123'),
        findsOneWidget,
      );
      expect(find.text('Check this phone number'), findsOneWidget);
      expect(find.text('Check this email address'), findsOneWidget);

      await enterField(tester, 'field_listing', 'zillow.com/listing/42');
      await enterField(tester, 'field_phone', '+1 555 014 2298');
      await enterField(tester, 'field_email', 'maya@example.com');
      await enterField(tester, 'field_notes', 'Big sunny kitchen.');

      await tester.tap(find.byKey(const ValueKey<String>('save_home')));
      await tester.pumpAndSettle();

      expect(result, isNotNull);
      expect(result!.isNew, isTrue);
      final saved = result!.house;
      expect(saved.title, 'Oak House');
      expect(saved.price, 450000);
      expect(saved.currency, r'$');
      expect(saved.beds, 3);
      expect(saved.baths, 2.5);
      expect(saved.areaSqft, 1720);
      expect(saved.listingUrl, 'https://zillow.com/listing/42');
      expect(saved.mapsUrl, '');
      expect(saved.contactPhone, '+1 555 014 2298');
      expect(saved.contactEmail, 'maya@example.com');
      expect(saved.notes, 'Big sunny kitchen.');
      expect(saved.status, HouseStatus.visited);
      expect(repo.stored.single.toJson(), saved.toJson());
      expect(find.byKey(const ValueKey<String>('open_form')), findsOneWidget);
    });

    testWidgets('asks before discarding a dirty draft', (tester) async {
      usePhoneSurface(tester);
      final repo = FakeHouseRepository();
      final store = HouseStore(repo);
      await store.load();
      HouseFormResult? result;

      await openForm(tester, store, onResult: (value) => result = value);
      await enterField(tester, 'field_title', 'Half-written idea');

      await tester.tap(find.byIcon(Icons.close_rounded));
      await tester.pumpAndSettle();
      expect(find.text('Discard this draft?'), findsOneWidget);

      await tester.tap(find.text('Keep editing'));
      await tester.pumpAndSettle();
      expect(find.text('Add a home'), findsOneWidget);
      expect(result, isNull);

      await tester.tap(find.byIcon(Icons.close_rounded));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Discard'));
      await tester.pumpAndSettle();

      expect(result, isNull);
      expect(repo.stored, isEmpty);
      expect(find.byKey(const ValueKey<String>('open_form')), findsOneWidget);
    });

    testWidgets('editing can reorder the cover and remove a photo', (
      tester,
    ) async {
      usePhoneSurface(tester);
      final existing = makeHouse(
        id: 'existing',
        title: 'Maple House',
        photos: const <String>[
          '/mem/photos/a.jpg',
          '/mem/photos/b.jpg',
          '/mem/photos/c.jpg',
        ],
        createdAt: DateTime(2026, 11, 5, 10),
      );
      final repo = FakeHouseRepository(initial: <House>[existing]);
      final store = HouseStore(repo);
      await store.load();
      HouseFormResult? result;

      await openForm(
        tester,
        store,
        existing: existing,
        onResult: (value) => result = value,
      );
      expect(find.text('Edit home'), findsOneWidget);

      // Promote the third photo to cover: [a, b, c] -> [c, a, b].
      await tester.tap(find.byKey(const ValueKey<String>('form_photo_2')));
      await tester.pumpAndSettle();

      // Remove the last photo (b).
      await tester.tap(find.byTooltip('Remove photo').at(2));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey<String>('save_home')));
      await tester.pumpAndSettle();

      expect(result, isNotNull);
      expect(result!.isNew, isFalse);
      expect(result!.house.photos, <String>[
        '/mem/photos/c.jpg',
        '/mem/photos/a.jpg',
      ]);
      expect(result!.house.title, 'Maple House');
      expect(result!.house.createdAt, DateTime(2026, 11, 5, 10));
      expect(repo.deleted, <String>['/mem/photos/b.jpg']);
      expect(store.houses.single.photos, <String>[
        '/mem/photos/c.jpg',
        '/mem/photos/a.jpg',
      ]);
    });

    testWidgets('prices use Indian grouping when the locale is India', (
      tester,
    ) async {
      usePhoneSurface(tester);
      tester.platformDispatcher.localeTestValue = const Locale('en', 'IN');

      final repo = FakeHouseRepository();
      final store = HouseStore(repo);
      await store.load();
      HouseFormResult? result;

      await openForm(tester, store, onResult: (value) => result = value);
      await enterField(tester, 'field_title', 'Palm Grove');
      await enterField(tester, 'field_price', '12500000');
      await tester.tap(find.byKey(const ValueKey<String>('save_home')));
      await tester.pumpAndSettle();

      expect(result, isNotNull);
      expect(result!.house.currency, '₹');
      expect(result!.house.price, 12500000);
      expect(repo.stored.single.price, 12500000);
    });
  });
}
