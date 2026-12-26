import 'dart:async';

import 'package:flutter/widgets.dart';

import '../models/house.dart';
import '../services/reminder_service.dart';
import 'house_repository.dart';

/// Holds the collection in memory, keeps order stable, and makes every write
/// either succeed completely or leave the previous state untouched.
class HouseStore extends ChangeNotifier {
  HouseStore(this._repository, {ReminderService? reminders})
    : _reminders = reminders ?? const NoopReminderService();

  final HouseRepository _repository;
  final ReminderService _reminders;
  final List<House> _houses = [];

  ReminderService get reminders => _reminders;

  bool _loaded = false;
  Object? _loadError;

  List<House> get houses => List<House>.unmodifiable(_houses);
  bool get isLoaded => _loaded;
  Object? get loadError => _loadError;

  House? houseById(String id) {
    for (final house in _houses) {
      if (house.id == id) return house;
    }
    return null;
  }

  Future<void> load() async {
    _loadError = null;
    try {
      final loaded = await _repository.loadHouses();
      _houses
        ..clear()
        ..addAll(loaded);
      _sortByNewest();
    } catch (error) {
      _loadError = error;
    }
    _loaded = true;
    notifyListeners();
  }

  void _sortByNewest() {
    _houses.sort((a, b) {
      final byCreated = b.createdAt.compareTo(a.createdAt);
      return byCreated != 0 ? byCreated : b.id.compareTo(a.id);
    });
  }

  /// Creates or updates a home, importing any freshly picked photos in the
  /// exact order shown in the form. Removed photos are deleted only after
  /// the new state is safely on disk.
  Future<House> saveHouse({
    required House house,
    required List<String> orderedPhotos,
    Set<String> pendingPhotoPaths = const {},
    List<String> photosToDelete = const [],
  }) async {
    final existingIndex = _houses.indexWhere((h) => h.id == house.id);
    final isNew = existingIndex == -1;
    final now = DateTime.now();

    final finalPhotos = <String>[];
    final imported = <String>[];
    late final House saved;
    try {
      for (final path in orderedPhotos) {
        if (pendingPhotoPaths.contains(path)) {
          final stored = await _repository.importPhoto(path, house.id);
          imported.add(stored);
          finalPhotos.add(stored);
        } else {
          finalPhotos.add(path);
        }
      }

      saved = house.copyWith(
        title: house.title.trim(),
        address: house.address.trim(),
        listingUrl: house.listingUrl.trim(),
        mapsUrl: house.mapsUrl.trim(),
        contactName: house.contactName.trim(),
        contactRole: house.contactRole.trim(),
        contactPhone: house.contactPhone.trim(),
        contactEmail: house.contactEmail.trim(),
        notes: house.notes.trim(),
        photos: List<String>.unmodifiable(finalPhotos),
        createdAt: isNew ? now : house.createdAt,
        updatedAt: now,
      );

      final next = List<House>.of(_houses);
      if (isNew) {
        next.add(saved);
      } else {
        next[existingIndex] = saved;
      }

      await _repository.saveHouses(next);
      _houses
        ..clear()
        ..addAll(next);
      _sortByNewest();
      notifyListeners();
    } catch (_) {
      // Roll back any orphaned files from a failed save.
      for (final path in imported) {
        try {
          await _repository.deletePhoto(path);
        } catch (_) {}
      }
      rethrow;
    }

    // The change is committed. Clearing old files is best-effort cleanup.
    final stillUsed = finalPhotos.toSet();
    for (final path in photosToDelete) {
      if (stillUsed.contains(path) || path.startsWith('asset:')) continue;
      try {
        await _repository.deletePhoto(path);
      } catch (_) {}
    }
    await _reminders.syncForHouse(saved);
    return saved;
  }

  /// Updates the scheduled tour date/time & reminder for a home and syncs
  /// the local notification. Rolls back cleanly if persistence fails.
  Future<void> updateTour(
    String id, {
    required DateTime? tourDateTime,
    required int? reminderMinutesBefore,
    bool markTourBooked = false,
  }) async {
    final index = _houses.indexWhere((h) => h.id == id);
    if (index == -1) return;

    final current = _houses[index];
    final previous = List<House>.of(_houses);
    final nextStatus =
        markTourBooked &&
            tourDateTime != null &&
            (current.status == HouseStatus.saved ||
                current.status == HouseStatus.contacted)
        ? HouseStatus.tourBooked
        : current.status;
    final updated = current.copyWith(
      tourDateTime: tourDateTime,
      tourReminderMinutesBefore: tourDateTime == null
          ? null
          : reminderMinutesBefore,
      status: nextStatus,
      updatedAt: DateTime.now(),
    );
    final next = List<House>.of(_houses)..[index] = updated;

    _houses
      ..clear()
      ..addAll(next);
    notifyListeners();

    try {
      await _repository.saveHouses(next);
    } catch (_) {
      _houses
        ..clear()
        ..addAll(previous);
      notifyListeners();
      rethrow;
    }

    await _reminders.syncForHouse(updated);
  }

  /// Updates the saved map pin coordinates for a home.
  Future<void> updateCoordinates(
    String id, {
    required double? latitude,
    required double? longitude,
  }) async {
    final index = _houses.indexWhere((h) => h.id == id);
    if (index == -1) return;

    final previous = List<House>.of(_houses);
    final updated = _houses[index].copyWith(
      latitude: latitude,
      longitude: longitude,
      updatedAt: DateTime.now(),
    );
    final next = List<House>.of(_houses)..[index] = updated;

    _houses
      ..clear()
      ..addAll(next);
    notifyListeners();

    try {
      await _repository.saveHouses(next);
    } catch (_) {
      _houses
        ..clear()
        ..addAll(previous);
      notifyListeners();
      rethrow;
    }
  }

  /// Moves a home along the pipeline instantly, with rollback on write error.
  Future<void> updateStatus(String id, HouseStatus status) async {
    final index = _houses.indexWhere((h) => h.id == id);
    if (index == -1 || _houses[index].status == status) return;

    final previous = List<House>.of(_houses);
    final updated = _houses[index].copyWith(
      status: status,
      updatedAt: DateTime.now(),
    );
    final next = List<House>.of(_houses)..[index] = updated;

    _houses
      ..clear()
      ..addAll(next);
    notifyListeners();

    try {
      await _repository.saveHouses(next);
    } catch (_) {
      _houses
        ..clear()
        ..addAll(previous);
      notifyListeners();
      rethrow;
    }

    await _reminders.syncForHouse(updated);
  }

  Future<void> deleteHouse(String id) async {
    final index = _houses.indexWhere((h) => h.id == id);
    if (index == -1) return;

    final removed = _houses[index];
    final previous = List<House>.of(_houses);
    final next = List<House>.of(_houses)..removeAt(index);

    _houses
      ..clear()
      ..addAll(next);
    notifyListeners();

    try {
      await _repository.saveHouses(next);
    } catch (_) {
      _houses
        ..clear()
        ..addAll(previous);
      notifyListeners();
      rethrow;
    }

    await _reminders.cancelForHouse(id);
    for (final path in removed.photos) {
      if (path.startsWith('asset:')) continue;
      try {
        await _repository.deletePhoto(path);
      } catch (_) {}
    }
  }

  /// Clears the whole collection in one write, then removes copied photos.
  /// Rolls back if the empty collection can't be saved.
  Future<void> deleteAllHouses() async {
    if (_houses.isEmpty) return;
    final previous = List<House>.of(_houses);
    final removedPhotos = <String>[
      for (final house in previous)
        for (final path in house.photos)
          if (!path.startsWith('asset:')) path,
    ];

    _houses.clear();
    notifyListeners();

    try {
      await _repository.saveHouses(const <House>[]);
    } catch (_) {
      _houses
        ..clear()
        ..addAll(previous);
      notifyListeners();
      rethrow;
    }

    await _reminders.cancelAll();
    for (final path in removedPhotos) {
      try {
        await _repository.deletePhoto(path);
      } catch (_) {}
    }
  }

  /// Replaces the entire collection (used by backup restore), rolls back if
  /// persistence fails, and resyncs scheduled tour reminders.
  Future<void> replaceAll(List<House> nextHouses) async {
    final previous = List<House>.of(_houses);
    final next = List<House>.of(nextHouses);

    _houses
      ..clear()
      ..addAll(next);
    _sortByNewest();
    notifyListeners();

    try {
      await _repository.saveHouses(_houses);
    } catch (_) {
      _houses
        ..clear()
        ..addAll(previous);
      _sortByNewest();
      notifyListeners();
      rethrow;
    }

    await _reminders.syncAll(_houses);
  }
}

/// Lightweight dependency injection without a state-management package.
class HouseStoreScope extends InheritedNotifier<HouseStore> {
  const HouseStoreScope({
    super.key,
    required HouseStore store,
    required super.child,
  }) : super(notifier: store);

  /// Subscribes the caller to store changes.
  static HouseStore of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<HouseStoreScope>();
    assert(scope != null, 'No HouseStoreScope found above this widget');
    return scope!.notifier!;
  }

  /// Reads the store without subscribing (for callbacks and initState).
  static HouseStore read(BuildContext context) {
    final scope = context.getInheritedWidgetOfExactType<HouseStoreScope>();
    assert(scope != null, 'No HouseStoreScope found above this widget');
    return scope!.notifier!;
  }
}
