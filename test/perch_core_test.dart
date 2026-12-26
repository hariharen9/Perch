import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:perch/data/backup_service.dart';
import 'package:perch/data/house_repository.dart';
import 'package:perch/data/house_store.dart';
import 'package:perch/data/perch_settings.dart';
import 'package:perch/domain/house_query.dart';
import 'package:perch/models/house.dart';
import 'package:perch/screens/compare_screen.dart';
import 'package:perch/utils/formatters.dart';
import 'package:perch/utils/geo.dart';
import 'package:perch/utils/input_formatters.dart';
import 'package:perch/utils/links.dart';
import 'package:perch/utils/share_listing_parser.dart';

import 'support/fakes.dart';

void main() {
  group('House model', () {
    final created = DateTime(2026, 12, 1, 9, 30);
    final updated = DateTime(2026, 12, 3, 18, 0);
    final full = House(
      id: 'h1',
      title: 'Cedar Lane Retreat',
      address: '1428 Cedar Lane, Willow Glen',
      price: 12500000,
      currency: '₹',
      beds: 3,
      baths: 2.5,
      areaSqft: 1720,
      listingUrl: 'https://example.com/listing/1',
      mapsUrl: 'https://maps.app.goo.gl/abc',
      contactName: 'Maya Bennett',
      contactRole: 'Listing agent · Summit & Co.',
      contactPhone: '+1 555 014 2298',
      contactEmail: 'maya@example.com',
      notes: 'Sunny kitchen — ask about the roof.\nQuiet street.',
      status: HouseStatus.tourBooked,
      photos: const <String>['/storage/a.jpg', 'asset:assets/sample-front.jpg'],
      createdAt: created,
      updatedAt: updated,
    );

    test('round-trips through JSON without losing anything', () {
      final encoded = jsonEncode(full.toJson());
      final restored = House.fromJson(
        jsonDecode(encoded) as Map<String, dynamic>,
      );
      expect(restored.toJson(), full.toJson());
      expect(restored.currency, '₹');
      expect(restored.status, HouseStatus.tourBooked);
      expect(restored.baths, 2.5);
      expect(restored.notes, contains('roof'));
    });

    test('copyWith can explicitly clear nullable fields', () {
      final cleared = full.copyWith(
        price: null,
        beds: null,
        baths: null,
        areaSqft: null,
      );
      expect(cleared.price, isNull);
      expect(cleared.beds, isNull);
      expect(cleared.baths, isNull);
      expect(cleared.areaSqft, isNull);
      expect(cleared.title, full.title);
      expect(cleared.photos, full.photos);

      final kept = full.copyWith(title: 'Renamed');
      expect(kept.price, 12500000);
      expect(kept.beds, 3);
      expect(kept.title, 'Renamed');
    });

    test('fromJson tolerates wrong types and unknown values', () {
      final restored = House.fromJson(<String, dynamic>{
        'id': 42,
        'title': null,
        'price': '510000',
        'beds': '2.5',
        'baths': true,
        'areaSqft': 1300.0,
        'status': 'nonsense',
        'photos': <dynamic>['a.jpg', 7, '  ', 'b.jpg'],
        'createdAt': 'not-a-date',
      });
      expect(restored.id, '');
      expect(restored.title, '');
      expect(restored.price, 510000);
      expect(restored.beds, 2.5);
      expect(restored.baths, isNull);
      expect(restored.areaSqft, 1300);
      expect(restored.status, HouseStatus.saved);
      expect(restored.photos, <String>['a.jpg', 'b.jpg']);
      expect(restored.currency, '₹');
      expect(restored.createdAt, isA<DateTime>());
      expect(restored.updatedAt, restored.createdAt);
    });

    test('displayTitle falls back from name to address to a placeholder', () {
      expect(
        makeHouse(title: '  Maple House ', address: '1 Oak St').displayTitle,
        'Maple House',
      );
      expect(
        makeHouse(title: '   ', address: ' 1 Oak St ').displayTitle,
        '1 Oak St',
      );
      expect(
        makeHouse(title: '', address: '   ').displayTitle,
        'Untitled home',
      );
    });

    test('hasContact, hasSpecs and coverPhoto reflect content', () {
      expect(
        makeHouse(
          contactName: '',
          contactRole: '',
          contactPhone: '',
          contactEmail: '',
        ).hasContact,
        isFalse,
      );
      expect(makeHouse(contactEmail: 'a@b.co').hasContact, isTrue);
      expect(
        makeHouse(beds: null, baths: null, areaSqft: null).hasSpecs,
        isFalse,
      );
      expect(
        makeHouse(beds: null, baths: null, areaSqft: 900).hasSpecs,
        isTrue,
      );
      expect(makeHouse(photos: const <String>[]).coverPhoto, '');
      expect(
        makeHouse(photos: const <String>['a.jpg', 'b.jpg']).coverPhoto,
        'a.jpg',
      );
    });

    test('newId is unique enough for a local collection', () {
      final ids = List<String>.generate(200, (_) => House.newId()).toSet();
      expect(ids.length, 200);
    });

    test('HouseChecklist round-trips and computes counts and efficiency', () {
      const empty = HouseChecklist();
      expect(empty.hasAny, isFalse);
      expect(empty.yesCount, 0);
      expect(empty.answeredCount, 0);
      expect(empty.carpetRatioPercent, isNull);

      const checklist = HouseChecklist(
        vastu: 'East',
        waterSupply: true,
        powerBackup: true,
        coveredParking: true,
        lift: false,
        gatedSociety: null,
        carpetAreaSqft: 1380,
        superBuiltUpAreaSqft: 1720,
        monthlyMaintenance: 4500,
      );
      expect(checklist.hasAny, isTrue);
      expect(checklist.yesCount, 3);
      expect(checklist.answeredCount, 4);
      expect(checklist.carpetRatioPercent, 80);

      final roundTrip = HouseChecklist.fromJson(
        jsonDecode(jsonEncode(checklist.toJson())) as Map<String, dynamic>,
      );
      expect(roundTrip.toJson(), checklist.toJson());
      expect(roundTrip.vastu, 'East');
      expect(roundTrip.lift, isFalse);
      expect(roundTrip.gatedSociety, isNull);

      final cleared = checklist.copyWith(
        waterSupply: null,
        monthlyMaintenance: null,
      );
      expect(cleared.waterSupply, isNull);
      expect(cleared.monthlyMaintenance, isNull);
      expect(cleared.powerBackup, isTrue);
    });
  });

  group('Formatters', () {
    test('currency defaults follow the device region', () {
      expect(defaultCurrencyForLocale('IN'), '₹');
      expect(defaultCurrencyForLocale('gb'), '£');
      expect(defaultCurrencyForLocale('DE'), '€');
      expect(defaultCurrencyForLocale('US'), r'$');
      expect(defaultCurrencyForLocale(null), '₹');
      expect(kSupportedCurrencies, <String>['₹', r'$', '€', '£']);
    });

    test('digit grouping handles western and Indian styles', () {
      expect(groupDigits(''), '');
      expect(groupDigits('999'), '999');
      expect(groupDigits('1720'), '1,720');
      expect(groupDigits('1234567'), '1,234,567');
      expect(groupDigits('001234'), '1,234');
      expect(groupDigits('12500000', indian: true), '1,25,00,000');
      expect(groupDigits('125000', indian: true), '1,25,000');
      expect(groupDigits('9999', indian: true), '9,999');
    });

    test('prices format with the right currency and grouping', () {
      expect(formatPrice(685000, r'$'), r'$685,000');
      expect(formatPrice(12500000, '₹'), '₹1,25,00,000');
      expect(formatPrice(625000, '€'), '€625,000');
      expect(formatPrice(565000, '£'), '£565,000');
      expect(formatPrice(null, r'$'), '');
    });

    test('price shorthand and price per sq ft format cleanly', () {
      expect(formatPriceShort(12500000, '₹'), '₹1.25 Cr');
      expect(formatPriceShort(10000000, '₹'), '₹1 Cr');
      expect(formatPriceShort(8500000, '₹'), '₹85 L');
      expect(formatPriceShort(8550000, '₹'), '₹85.5 L');
      expect(formatPriceShort(45000, '₹'), '₹45 K');
      expect(formatPriceShort(950, '₹'), '₹950');
      expect(formatPriceShort(685000, r'$'), r'$685K');
      expect(formatPriceShort(1250000, r'$'), r'$1.25M');
      expect(formatPriceShort(null, '₹'), '');
      expect(formatPriceShort(0, '₹'), '');

      expect(pricePerSqft(12500000, 1720), 7267);
      expect(pricePerSqft(null, 1720), isNull);
      expect(pricePerSqft(12500000, 0), isNull);
      expect(formatPricePerSqft(12500000, 1720, '₹'), '₹7,267/sq ft');
      expect(formatPricePerSqft(685000, 1720, r'$'), r'$398/sq ft');
      expect(
        formatPriceMeta(12500000, 1720, '₹'),
        '₹1.25 Cr · ₹7,267/sq ft',
      );
      expect(formatPriceMeta(8500000, null, '₹'), '₹85 L');
      expect(formatPriceMeta(null, 1720, '₹'), '');
    });

    test('specs, area, labels and dates read naturally', () {
      expect(formatSpecNumber(2), '2');
      expect(formatSpecNumber(2.0), '2');
      expect(formatSpecNumber(1.5), '1.5');
      expect(formatSpecNumber(1.50), '1.5');
      expect(formatSpecNumber(2.25), '2.25');
      expect(formatArea(1720), '1,720 sq ft');
      expect(formatArea(null), '');
      expect(bedsLabel(1), '1 bed');
      expect(bedsLabel(3), '3 beds');
      expect(bathsLabel(2.5), '2.5 baths');
      expect(bathsLabel(null), '');

      final now = DateTime(2026, 12, 23);
      expect(formatDate(DateTime(2026, 3, 8), now: now), '8 Mar');
      expect(formatDate(DateTime(2025, 3, 8), now: now), '8 Mar 2025');
      expect(relativeDay(DateTime(2026, 12, 23, 23), now: now), 'today');
      expect(relativeDay(DateTime(2026, 12, 22, 1), now: now), 'yesterday');
      expect(relativeDay(DateTime(2026, 12, 20), now: now), '3 days ago');
      expect(relativeDay(DateTime(2026, 12, 15), now: now), 'last week');
      expect(relativeDay(DateTime(2026, 12, 3), now: now), '2 weeks ago');
      expect(relativeDay(DateTime(2026, 11, 8), now: now), 'last month');
      expect(relativeDay(DateTime(2026, 9, 14), now: now), '3 months ago');
      final lastYear = DateTime(2025, 12, 23);
      expect(relativeDay(lastYear, now: now), formatDate(lastYear, now: now));

      expect(
        formatTourDateTime(DateTime(2026, 12, 23, 10, 30), now: now),
        'Today · 10:30 AM',
      );
      expect(
        formatTourDateTime(DateTime(2026, 12, 24, 16, 5), now: now),
        'Tomorrow · 4:05 PM',
      );
      expect(
        formatTourDateTime(DateTime(2026, 12, 26, 11, 0), now: now),
        'Sat, 26 Dec · 11:00 AM',
      );
      expect(
        formatTourCountdown(DateTime(2026, 12, 22, 10, 0), now: now),
        'Past visit',
      );
      expect(
        formatTourCountdown(DateTime(2026, 12, 24, 10, 0), now: now),
        'Tomorrow',
      );
      expect(
        formatTourCountdown(DateTime(2026, 12, 27, 10, 0), now: now),
        'In 4 days',
      );
    });

    test('initials and pluralization', () {
      expect(initialsFor('Maya Bennett'), 'MB');
      expect(initialsFor('maya'), 'MA');
      expect(initialsFor('A'), 'A');
      expect(initialsFor('  mary   jane watson '), 'MW');
      expect(initialsFor('   '), '');
      expect(pluralize(1, 'home'), 'home');
      expect(pluralize(2, 'home'), 'homes');
      expect(pluralize(2, 'city', plural: 'cities'), 'cities');
    });

    test('input formatters group digits and limit small decimals', () {
      const price = GroupedNumberInputFormatter(maxDigits: 7);
      TextEditingValue apply(
        TextInputFormatter formatter,
        String oldText,
        String newText,
      ) {
        return formatter.formatEditUpdate(
          TextEditingValue(
            text: oldText,
            selection: TextSelection.collapsed(offset: oldText.length),
          ),
          TextEditingValue(
            text: newText,
            selection: TextSelection.collapsed(offset: newText.length),
          ),
        );
      }

      expect(apply(price, '', '685000').text, '685,000');
      expect(apply(price, '', '1234567').text, '1,234,567');
      // Over the digit limit, the previous value is kept.
      expect(apply(price, '1,234,567', '12,345,678').text, '1,234,567');

      const small = SmallDecimalInputFormatter();
      expect(apply(small, '', '2').text, '2');
      expect(apply(small, '2', '2.5').text, '2.5');
      expect(apply(small, '2.5', '2.55').text, '2.5');
      expect(apply(small, '2', '2.').text, '2.');
      expect(apply(small, '2', 'abc').text, '2');
      expect(apply(small, '', '').text, '');
    });
  });

  group('Links, phone and email', () {
    test('extracts the first URL from shared text', () {
      expect(
        extractFirstUrl(
          'Look at this: https://www.zillow.com/homedetails/123.',
        ),
        'https://www.zillow.com/homedetails/123',
      );
      expect(
        extractFirstUrl('first https://a.co/x then https://b.co/y'),
        'https://a.co/x',
      );
      expect(extractFirstUrl('no links here'), isNull);
    });

    test('validates and normalizes web links', () {
      expect(looksLikeWebLinkInput('zillow.com/123'), isTrue);
      expect(looksLikeWebLinkInput('https://maps.app.goo.gl/abc'), isTrue);
      expect(looksLikeWebLinkInput('http://localhost:8080/listing'), isTrue);
      expect(looksLikeWebLinkInput('not a link'), isFalse);
      expect(looksLikeWebLinkInput('ftp://example.com'), isFalse);
      expect(looksLikeWebLinkInput(''), isFalse);

      expect(normalizeWebUrl('zillow.com/123'), 'https://zillow.com/123');
      expect(
        normalizeWebUrl('  HTTPS://Example.com/A  '),
        'https://example.com/A',
      );
      expect(normalizeWebUrl(''), '');
      expect(
        normalizeListingUrl('See https://www.redfin.com/x.'),
        'https://www.redfin.com/x',
      );
      expect(normalizeListingUrl(''), '');
    });

    test('maps inputs are forgiving', () {
      expect(
        mapsSearchUrl('1428 Cedar Lane'),
        'https://www.google.com/maps/search/?api=1&query=1428+Cedar+Lane',
      );
      expect(
        normalizeMapsInput('https://maps.app.goo.gl/abc'),
        'https://maps.app.goo.gl/abc',
      );
      expect(
        normalizeMapsInput('1428 Cedar Lane'),
        mapsSearchUrl('1428 Cedar Lane'),
      );
      expect(normalizeMapsInput('   '), '');

      expect(resolveMapsUrl('', '12 Oak St'), mapsSearchUrl('12 Oak St'));
      expect(
        resolveMapsUrl('https://maps.app.goo.gl/abc', '12 Oak St'),
        'https://maps.app.goo.gl/abc',
      );
      expect(resolveMapsUrl(' 12 Oak St ', ''), mapsSearchUrl('12 Oak St'));
      expect(resolveMapsUrl('', '  '), '');
    });

    test('phone and email helpers', () {
      expect(hasEnoughPhoneDigits('+1 (555) 014-2298'), isTrue);
      expect(hasEnoughPhoneDigits('12-34'), isFalse);
      expect(isValidEmail('maya@example.com'), isTrue);
      expect(isValidEmail('  maya@example.com '), isTrue);
      expect(isValidEmail('maya@example'), isFalse);
      expect(isValidEmail('maya bennett@example.com'), isFalse);
      expect(
        phoneUri('+1 (555) 014-2298'),
        Uri(scheme: 'tel', path: '+15550142298'),
      );
      expect(
        emailUri(' maya@example.com '),
        Uri(scheme: 'mailto', path: 'maya@example.com'),
      );
      expect(normalizeWhatsAppDigits('98450 12345'), '919845012345');
      expect(normalizeWhatsAppDigits('098450 12345'), '919845012345');
      expect(normalizeWhatsAppDigits('+91 98450 12345'), '919845012345');
      expect(normalizeWhatsAppDigits('+1 (555) 014-2298'), '15550142298');
      expect(
        whatsappUri('98450 12345').toString(),
        'https://wa.me/919845012345',
      );
      expect(
        whatsappUri('+91 98450 12345', message: 'Hi there').toString(),
        'https://wa.me/919845012345?text=Hi+there',
      );
    });
  });

  group('queryHouses', () {
    final maple = makeHouse(
      id: 'a',
      title: 'Maple House',
      address: '12 Oak Street',
      price: 500000,
      notes: 'quiet street',
      contactName: 'Alice',
      createdAt: DateTime(2026, 12, 1),
      updatedAt: DateTime(2026, 12, 5),
    );
    final cedar = makeHouse(
      id: 'b',
      title: 'Cedar Lane Retreat',
      address: '1428 Cedar Lane',
      price: 685000,
      notes: 'sunny kitchen',
      status: HouseStatus.tourBooked,
      createdAt: DateTime(2026, 12, 3),
      updatedAt: DateTime(2026, 12, 4),
    );
    final oak = makeHouse(
      id: 'c',
      title: 'Oak Cottage',
      address: '9 Elm Road',
      price: null,
      contactName: 'Maya Bennett',
      status: HouseStatus.visited,
      createdAt: DateTime(2026, 12, 2),
      updatedAt: DateTime(2026, 12, 10),
    );
    final pine = makeHouse(
      id: 'd',
      title: 'Pine Bungalow',
      address: '4 Pine Court',
      price: 420000,
      status: HouseStatus.passed,
      createdAt: DateTime(2026, 12, 4),
      updatedAt: DateTime(2026, 12, 5),
    );
    final all = <House>[maple, cedar, oak, pine];

    List<String> ids(List<House> houses) => houses.map((h) => h.id).toList();

    test('sorts by newest, recently updated and price with nulls last', () {
      expect(ids(queryHouses(all)), <String>['d', 'b', 'c', 'a']);
      expect(ids(queryHouses(all, sort: HouseSort.recentlyUpdated)), <String>[
        'c',
        'd',
        'a',
        'b',
      ]);
      expect(ids(queryHouses(all, sort: HouseSort.priceLowHigh)), <String>[
        'd',
        'a',
        'b',
        'c',
      ]);
      expect(ids(queryHouses(all, sort: HouseSort.priceHighLow)), <String>[
        'b',
        'a',
        'd',
        'c',
      ]);
      expect(HouseSort.priceLowHigh.label, 'Price: low to high');
    });

    test('searches every word across title, address, notes and contact', () {
      expect(ids(queryHouses(all, query: 'oak')), <String>['c', 'a']);
      expect(ids(queryHouses(all, query: 'OAK street')), <String>['a']);
      expect(ids(queryHouses(all, query: 'sunny kitchen')), <String>['b']);
      expect(ids(queryHouses(all, query: 'maya')), <String>['c']);
      expect(ids(queryHouses(all, query: '685000')), <String>['b']);
      expect(ids(queryHouses(all, query: '  ')), <String>['d', 'b', 'c', 'a']);
      expect(queryHouses(all, query: 'castle'), isEmpty);
    });

    test('filters by status and combines with search', () {
      expect(ids(queryHouses(all, status: HouseStatus.visited)), <String>['c']);
      expect(
        queryHouses(all, status: HouseStatus.saved, query: 'cedar'),
        isEmpty,
      );
      expect(
        ids(
          queryHouses(
            all,
            status: HouseStatus.tourBooked,
            sort: HouseSort.priceLowHigh,
          ),
        ),
        <String>['b'],
      );
    });

    test('statusCounts includes zeroes for every stage', () {
      final counts = statusCounts(<House>[
        maple,
        cedar,
        cedar.copyWith(id: 'b2'),
      ]);
      expect(counts[HouseStatus.saved], 1);
      expect(counts[HouseStatus.tourBooked], 2);
      expect(counts[HouseStatus.visited], 0);
      expect(counts[HouseStatus.passed], 0);
      expect(counts.length, HouseStatus.values.length);
    });
  });

  group('HouseStore', () {
    test('load sorts newest first and reports errors gracefully', () async {
      final older = makeHouse(id: 'old', createdAt: DateTime(2026, 1, 1));
      final newer = makeHouse(id: 'new', createdAt: DateTime(2026, 6, 1));
      final repo = FakeHouseRepository(initial: <House>[older, newer]);
      final store = HouseStore(repo);
      await store.load();
      expect(store.isLoaded, isTrue);
      expect(store.loadError, isNull);
      expect(store.houses.map((h) => h.id), <String>['new', 'old']);

      repo.failNextLoad = true;
      await store.load();
      expect(store.loadError, isNotNull);
      expect(store.isLoaded, isTrue);
      // A failed refresh never wipes the homes already in memory.
      expect(store.houses.map((h) => h.id), <String>['new', 'old']);
    });

    test(
      'saveHouse imports pending photos in the chosen order and trims text',
      () async {
        final repo = FakeHouseRepository();
        final store = HouseStore(repo);
        await store.load();

        final draft = makeHouse(
          id: 'h1',
          title: '  Oak House  ',
          address: ' 4 Oak Street ',
          contactName: ' Maya ',
          listingUrl: ' https://example.com/x ',
          notes: '  bright  ',
        );
        final saved = await store.saveHouse(
          house: draft,
          orderedPhotos: const <String>[
            '/picked/new-cover.jpg',
            '/stored/old.jpg',
          ],
          pendingPhotoPaths: const <String>{'/picked/new-cover.jpg'},
        );

        expect(repo.importCount, 1);
        expect(saved.photos, <String>[
          '/mem/photos/h1_1_new-cover.jpg',
          '/stored/old.jpg',
        ]);
        expect(saved.title, 'Oak House');
        expect(saved.address, '4 Oak Street');
        expect(saved.contactName, 'Maya');
        expect(saved.listingUrl, 'https://example.com/x');
        expect(saved.notes, 'bright');
        expect(store.houses.single.id, 'h1');
        expect(repo.stored.single.photos, saved.photos);
        expect(saved.createdAt, isNotNull);
      },
    );

    test('saveHouse rolls back imported files when the write fails', () async {
      final existing = makeHouse(id: 'h1', title: 'Original');
      final repo = FakeHouseRepository(initial: <House>[existing]);
      final store = HouseStore(repo);
      await store.load();
      var notifications = 0;
      store.addListener(() => notifications++);

      repo.failNextSave = true;
      await expectLater(
        store.saveHouse(
          house: existing.copyWith(title: 'Changed'),
          orderedPhotos: const <String>['/picked/a.jpg'],
          pendingPhotoPaths: const <String>{'/picked/a.jpg'},
        ),
        throwsA(isA<Exception>()),
      );

      expect(store.houses.single.title, 'Original');
      expect(repo.stored.single.title, 'Original');
      expect(repo.deleted, <String>['/mem/photos/h1_1_a.jpg']);
      expect(notifications, 0);
    });

    test(
      'saveHouse deletes only removed, non-asset photos after committing',
      () async {
        final existing = makeHouse(
          id: 'h1',
          photos: const <String>[
            '/storage/old1.jpg',
            'asset:assets/sample-cover.jpg',
            '/storage/keep.jpg',
            '/storage/old2.jpg',
          ],
        );
        final repo = FakeHouseRepository(initial: <House>[existing]);
        final store = HouseStore(repo);
        await store.load();

        final saved = await store.saveHouse(
          house: existing,
          orderedPhotos: const <String>[
            '/storage/keep.jpg',
            'asset:assets/sample-cover.jpg',
          ],
          photosToDelete: const <String>[
            '/storage/old1.jpg',
            'asset:assets/sample-cover.jpg',
            '/storage/keep.jpg',
            '/storage/old2.jpg',
          ],
        );

        expect(saved.photos, <String>[
          '/storage/keep.jpg',
          'asset:assets/sample-cover.jpg',
        ]);
        expect(repo.deleted, <String>[
          '/storage/old1.jpg',
          '/storage/old2.jpg',
        ]);
      },
    );

    test('saving an update keeps createdAt and bumps updatedAt', () async {
      final created = DateTime(2026, 1, 1, 8);
      final existing = makeHouse(
        id: 'h1',
        title: 'Before',
        createdAt: created,
        updatedAt: created,
      );
      final repo = FakeHouseRepository(initial: <House>[existing]);
      final store = HouseStore(repo);
      await store.load();

      final saved = await store.saveHouse(
        house: existing.copyWith(title: 'After', price: null),
        orderedPhotos: existing.photos,
      );
      expect(saved.title, 'After');
      expect(saved.price, isNull);
      expect(saved.createdAt, created);
      expect(saved.updatedAt.isAfter(created), isTrue);
      expect(store.houses.single.title, 'After');
    });

    test(
      'updateStatus is optimistic and rolls back on write failure',
      () async {
        final existing = makeHouse(id: 'h1', status: HouseStatus.saved);
        final repo = FakeHouseRepository(initial: <House>[existing]);
        final store = HouseStore(repo);
        await store.load();

        var seenStatusDuringWrite = HouseStatus.saved;
        store.addListener(() {
          seenStatusDuringWrite = store.houses.single.status;
        });

        await store.updateStatus('h1', HouseStatus.tourBooked);
        expect(seenStatusDuringWrite, HouseStatus.tourBooked);
        expect(repo.stored.single.status, HouseStatus.tourBooked);
        expect(store.houses.single.status, HouseStatus.tourBooked);

        repo.failNextSave = true;
        await expectLater(
          store.updateStatus('h1', HouseStatus.visited),
          throwsA(isA<Exception>()),
        );
        expect(store.houses.single.status, HouseStatus.tourBooked);
        expect(repo.stored.single.status, HouseStatus.tourBooked);

        // Unknown id or same status are harmless no-ops.
        await store.updateStatus('missing', HouseStatus.visited);
        await store.updateStatus('h1', HouseStatus.tourBooked);
        expect(repo.saveCount, 2);
      },
    );

    test(
      'deleteHouse removes photos after committing and restores on failure',
      () async {
        final house = makeHouse(
          id: 'h1',
          photos: const <String>[
            '/storage/a.jpg',
            'asset:assets/sample-cover.jpg',
            '/storage/b.jpg',
          ],
        );
        final repo = FakeHouseRepository(initial: <House>[house]);
        final store = HouseStore(repo);
        await store.load();

        repo.failNextSave = true;
        await expectLater(store.deleteHouse('h1'), throwsA(isA<Exception>()));
        expect(store.houses, hasLength(1));
        expect(repo.deleted, isEmpty);

        await store.deleteHouse('h1');
        expect(store.houses, isEmpty);
        expect(repo.stored, isEmpty);
        expect(repo.deleted, <String>['/storage/a.jpg', '/storage/b.jpg']);
        await store.deleteHouse('missing');
      },
    );
  });

  group('FileHouseRepository', () {
    late Directory tempDir;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('perch_repo_test_');
    });

    tearDown(() async {
      if (await tempDir.exists()) await tempDir.delete(recursive: true);
    });

    test('saves and reloads houses, skipping broken records', () async {
      final repo = FileHouseRepository(directoryProvider: () async => tempDir);
      final created = DateTime(2026, 5, 4, 12);
      final house = makeHouse(
        id: 'h1',
        title: 'Saved Home',
        createdAt: created,
      );
      await repo.saveHouses(<House>[house]);

      final dataFile = File(
        '${tempDir.path}${Platform.pathSeparator}perch${Platform.pathSeparator}perch_homes.json',
      );
      expect(await dataFile.exists(), isTrue);

      final loaded = await repo.loadHouses();
      expect(loaded.single.toJson(), house.toJson());

      // Corrupt entries alongside a valid one never hide the rest.
      await dataFile.writeAsString(
        jsonEncode(<String, dynamic>{
          'version': 1,
          'houses': <dynamic>[
            'not a map',
            <String, dynamic>{'id': ''},
            house.toJson(),
          ],
        }),
      );
      final afterCorruption = await repo.loadHouses();
      expect(afterCorruption.map((h) => h.id), <String>['h1']);

      // Legacy bare-list files still load.
      await dataFile.writeAsString(jsonEncode(<dynamic>[house.toJson()]));
      expect((await repo.loadHouses()).single.id, 'h1');

      await dataFile.writeAsString('{"unexpected": true}');
      await expectLater(repo.loadHouses(), throwsA(isA<FormatException>()));
    });

    test('missing data file returns an empty list', () async {
      final repo = FileHouseRepository(directoryProvider: () async => tempDir);
      expect(await repo.loadHouses(), isEmpty);
    });

    test('importPhoto copies into Perch storage and deletePhoto stays inside it', () async {
      final repo = FileHouseRepository(directoryProvider: () async => tempDir);
      final source = File('${tempDir.path}${Platform.pathSeparator}picked.PNG');
      await source.writeAsBytes(<int>[1, 2, 3, 4]);
      final outside = File(
        '${tempDir.path}${Platform.pathSeparator}outside.jpg',
      );
      await outside.writeAsBytes(<int>[9]);

      final stored = await repo.importPhoto(source.path, 'home/../1');
      expect(
        stored,
        contains(
          '${Platform.pathSeparator}perch${Platform.pathSeparator}photos${Platform.pathSeparator}',
        ),
      );
      expect(stored.endsWith('.png'), isTrue);
      expect(await File(stored).readAsBytes(), <int>[1, 2, 3, 4]);

      // Delete removes the imported copy, not the original.
      await repo.deletePhoto(stored);
      expect(await File(stored).exists(), isFalse);
      expect(await source.exists(), isTrue);

      // Files outside the photo directory and asset entries are left alone.
      await repo.deletePhoto(outside.path);
      await repo.deletePhoto('asset:assets/sample-cover.jpg');
      expect(await outside.exists(), isTrue);
    });
  });

  group('Compare helpers', () {
    test('bestNumericIndices picks lowest or highest and skips ties', () {
      expect(
        bestNumericIndices(<num?>[12500000, 9500000, 11000000], lowerIsBetter: true),
        <int>{1},
      );
      expect(
        bestNumericIndices(<num?>[1200, 1720, 1720], lowerIsBetter: false),
        <int>{1, 2},
      );
      expect(
        bestNumericIndices(<num?>[1000, 1000], lowerIsBetter: true),
        isEmpty,
      );
      expect(
        bestNumericIndices(<num?>[1000, null], lowerIsBetter: true),
        isEmpty,
      );
    });
  });

  group('BackupService', () {
    late Directory tempDir;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('perch_backup_test_');
    });

    tearDown(() async {
      if (await tempDir.exists()) await tempDir.delete(recursive: true);
    });

    test('round-trips homes, photos, checklist, tour date and settings', () async {
      final photoFile = File('${tempDir.path}${Platform.pathSeparator}front.jpg');
      await photoFile.writeAsBytes(<int>[10, 20, 30, 40]);

      final tourAt = DateTime(2026, 12, 29, 10, 30);
      final home = makeHouse(
        id: 'b1',
        title: 'Mango Tree Villa',
        currency: '₹',
        price: 12500000,
        photos: <String>[photoFile.path, 'asset:assets/sample-cover.jpg'],
      ).copyWith(
        checklist: const HouseChecklist(vastu: 'East', waterSupply: true),
        tourDateTime: tourAt,
        tourReminderMinutesBefore: 60,
      );

      final built = await BackupService.buildArchive(
        houses: <House>[home],
        settings: const PerchSettings(currency: '₹', haptics: false),
      );
      expect(built.summary.houseCount, 1);
      expect(built.summary.photoCount, 1);

      final parsed = BackupService.parseBytes(built.bytes);
      expect(parsed.houses, hasLength(1));
      expect(parsed.photoCount, 1);
      expect(parsed.settings?.haptics, isFalse);
      expect(parsed.settings?.currency, '₹');
      expect(parsed.settings?.themeMode.name, 'system');
      expect(
        PerchSettings.fromJson(
          const PerchSettings(currency: '₹', themeMode: ThemeMode.dark).toJson(),
        ).themeMode,
        ThemeMode.dark,
      );
      expect(parsed.houses.single.checklist.vastu, 'East');
      expect(parsed.houses.single.tourDateTime, tourAt);

      final repo = FileHouseRepository(directoryProvider: () async => tempDir);
      final existing = makeHouse(id: 'existing', title: 'Existing Home');

      // Merge keeps existing and adds new.
      final merged = await BackupService.prepareRestore(
        backup: parsed,
        existingHouses: <House>[existing],
        mode: RestoreMode.merge,
        repository: repo,
      );
      expect(merged.result.addedCount, 1);
      expect(merged.result.skippedCount, 0);
      expect(merged.result.totalCount, 2);
      expect(merged.result.photosRestored, 1);

      final restoredHome = merged.houses.firstWhere((h) => h.id == 'b1');
      expect(restoredHome.photos, hasLength(2));
      expect(await File(restoredHome.photos.first).readAsBytes(), <int>[10, 20, 30, 40]);
      expect(restoredHome.photos.last, 'asset:assets/sample-cover.jpg');

      // Merge again skips duplicate ID.
      final mergedAgain = await BackupService.prepareRestore(
        backup: parsed,
        existingHouses: merged.houses,
        mode: RestoreMode.merge,
        repository: repo,
      );
      expect(mergedAgain.result.addedCount, 0);
      expect(mergedAgain.result.skippedCount, 1);

      // Replace keeps only backed-up homes.
      final replaced = await BackupService.prepareRestore(
        backup: parsed,
        existingHouses: <House>[existing],
        mode: RestoreMode.replace,
        repository: repo,
      );
      expect(replaced.result.totalCount, 1);
      expect(replaced.houses.single.id, 'b1');
    });

    test('rejects unsafe zip photo entry names', () {
      expect(BackupService.isSafePhotoEntry('photos/0001.jpg'), isTrue);
      expect(BackupService.isSafePhotoEntry('photos/../evil.jpg'), isFalse);
      expect(BackupService.isSafePhotoEntry('photos/sub/0001.jpg'), isFalse);
      expect(BackupService.isSafePhotoEntry('/etc/passwd'), isFalse);
    });

    test('parses legacy plain JSON backups', () {
      final home = makeHouse(id: 'legacy1', title: 'Legacy Home');
      final bytes = utf8.encode(
        jsonEncode(<String, dynamic>{
          'version': 1,
          'houses': <dynamic>[home.toJson()],
        }),
      );
      final parsed = BackupService.parseBytes(Uint8List.fromList(bytes));
      expect(parsed.houses.single.id, 'legacy1');
      expect(parsed.photoCount, 0);
    });
  });

  group('ShareListingParser', () {
    test('extracts Indian listing details from WhatsApp / portal text', () {
      final parsed = ShareListingParser.parseShared(
        subject: '3 BHK Apartment in Indiranagar, Bengaluru | 99acres',
        text:
            'Check out this property on 99acres: 3 BHK Flat, 2 bath, '
            'carpet area 1,380 sq ft, super built-up 1,720 sq ft for ₹1.25 Cr. '
            'East facing, power backup, lift, covered parking, gated society, '
            '24x7 water. Maintenance ₹4,500. Contact: Ananya Iyer +91 98450 12345 '
            'ananya@example.com https://www.99acres.com/3-bhk-flat-in-indiranagar-12345',
      );
      expect(parsed.sourceLabel, '99acres');
      expect(parsed.title, '3 BHK Apartment in Indiranagar, Bengaluru');
      expect(parsed.price, 12500000);
      expect(parsed.currency, '₹');
      expect(parsed.beds, 3);
      expect(parsed.baths, 2);
      expect(parsed.checklist.carpetAreaSqft, 1380);
      expect(parsed.checklist.superBuiltUpAreaSqft, 1720);
      expect(parsed.checklist.monthlyMaintenance, 4500);
      expect(parsed.checklist.vastu, 'East');
      expect(parsed.checklist.waterSupply, isTrue);
      expect(parsed.checklist.powerBackup, isTrue);
      expect(parsed.checklist.coveredParking, isTrue);
      expect(parsed.checklist.lift, isTrue);
      expect(parsed.checklist.gatedSociety, isTrue);
      expect(parsed.contactName, 'Ananya Iyer');
      expect(parsed.contactPhone, '+91 98450 12345');
      expect(parsed.contactEmail, 'ananya@example.com');
      expect(parsed.listingUrl, 'https://www.99acres.com/3-bhk-flat-in-indiranagar-12345');
      expect(parsed.mapsUrl, isEmpty);
    });

    test('parses lakhs, Google Maps links and URL slugs', () {
      final lacParsed = ShareListingParser.parseShared(
        text: '2.5 BHK in Koramangala for Rs. 85.5 L https://housing.com/in/buy/2-5-bhk-flat-in-koramangala-bengaluru-987654',
      );
      expect(lacParsed.sourceLabel, 'Housing.com');
      expect(lacParsed.price, 8550000);
      expect(lacParsed.beds, 2.5);
      expect(lacParsed.address, 'Koramangala');

      final mapsParsed = ShareListingParser.parseShared(
        text: 'https://www.google.com/maps/place/Indiranagar,+Bengaluru/@12.97,77.64,15z',
      );
      expect(mapsParsed.sourceLabel, 'Google Maps');
      expect(mapsParsed.mapsUrl, contains('google.com/maps'));
      expect(mapsParsed.listingUrl, isEmpty);
      expect(mapsParsed.address, 'Indiranagar, Bengaluru');
    });

    test('extracts OpenGraph and JSON-LD metadata from HTML', () {
      const html = '''
      <html>
        <head>
          <meta property="og:title" content="Sunny 3 BHK Villa in Whitefield | Magicbricks" />
          <meta property="og:description" content="Spacious 3 BHK, 1,950 sq ft for ₹1.6 Cr" />
          <meta property="og:image" content="/images/cover.jpg" />
          <script type="application/ld+json">
            {
              "@type": "Residence",
              "name": "Palm Courtyard Villa",
              "numberOfBedrooms": 3,
              "numberOfBathroomsTotal": 3,
              "floorSize": {"value": 1950},
              "address": {
                "streetAddress": "14 Palm Road",
                "addressLocality": "Whitefield",
                "addressRegion": "Bengaluru"
              },
              "offers": {"price": 16000000, "priceCurrency": "INR"},
              "image": ["https://cdn.example.com/1.jpg"]
            }
          </script>
        </head>
      </html>
      ''';
      final parsed = ShareListingParser.parseHtml(
        html,
        pageUrl: 'https://www.magicbricks.com/listing/123',
      );
      expect(parsed.sourceLabel, 'Magicbricks');
      expect(parsed.price, 16000000);
      expect(parsed.currency, '₹');
      expect(parsed.beds, 3);
      expect(parsed.baths, 3);
      expect(parsed.areaSqft, 1950);
      expect(parsed.address, contains('Whitefield'));
      expect(
        parsed.imageUrls,
        containsAll(<String>[
          'https://www.magicbricks.com/images/cover.jpg',
          'https://cdn.example.com/1.jpg',
        ]),
      );
    });
  });

  group('Geo and commute helpers', () {
    test('parseCoordsFromMapsUrl handles common Google Maps URLs', () {
      final at = parseCoordsFromMapsUrl(
        'https://www.google.com/maps/place/Indiranagar/@12.9716,77.6412,15z',
      );
      expect(at?.lat, closeTo(12.9716, 0.0001));
      expect(at?.lng, closeTo(77.6412, 0.0001));

      final pin = parseCoordsFromMapsUrl(
        'https://www.google.com/maps/place/X/data=!3d12.9352!4d77.6245',
      );
      expect(pin?.lat, closeTo(12.9352, 0.0001));
      expect(pin?.lng, closeTo(77.6245, 0.0001));

      final q = parseCoordsFromMapsUrl(
        'https://www.google.com/maps?q=19.0760,72.8777',
      );
      expect(q?.lat, closeTo(19.0760, 0.0001));
      expect(q?.lng, closeTo(72.8777, 0.0001));

      expect(parseCoordsFromMapsUrl('12.9716, 77.6412')?.lat, closeTo(12.9716, 0.0001));
      expect(parseCoordsFromMapsUrl('not a coordinate'), isNull);
      expect(parseCoordsFromMapsUrl('95.0, 77.0'), isNull);
    });

    test('distance and commute estimates format naturally', () {
      // Indiranagar to MG Road Bengaluru (~3.7 km straight line)
      final km = haversineKm(12.9716, 77.6412, 12.9756, 77.6066);
      expect(km, greaterThan(3.0));
      expect(km, lessThan(4.5));
      expect(formatDistanceKm(0.64), '640 m');
      expect(formatDistanceKm(3.8), '3.8 km');
      expect(formatDistanceKm(14.6), '15 km');
      expect(estimateCommuteLabel(3.8), contains('min'));
      expect(estimateCommuteLabel(40), contains('h'));
    });

    test('CommutePin and House coordinates round-trip in JSON', () {
      const pin = CommutePin(
        id: 'p1',
        label: 'Manyata Office',
        kind: CommutePinKind.office,
        latitude: 13.0451,
        longitude: 77.6203,
      );
      final settings = PerchSettings(commutePins: <CommutePin>[pin]);
      final restoredSettings = PerchSettings.fromJson(
        jsonDecode(jsonEncode(settings.toJson())) as Map<String, dynamic>,
      );
      expect(restoredSettings.commutePins, hasLength(1));
      expect(restoredSettings.commutePins.single.displayLabel, 'Manyata Office');
      expect(restoredSettings.commutePins.single.kind, CommutePinKind.office);

      final home = makeHouse(id: 'geo1').copyWith(
        latitude: 12.9716,
        longitude: 77.6412,
      );
      expect(home.hasCoordinates, isTrue);
      final restoredHome = House.fromJson(
        jsonDecode(jsonEncode(home.toJson())) as Map<String, dynamic>,
      );
      expect(restoredHome.latitude, closeTo(12.9716, 0.0001));
      expect(restoredHome.longitude, closeTo(77.6412, 0.0001));
      expect(home.copyWith(latitude: null).hasCoordinates, isFalse);
    });
  });
}
