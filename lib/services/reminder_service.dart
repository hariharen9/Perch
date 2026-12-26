import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../models/house.dart';
import '../utils/formatters.dart';

/// Lead-time presets (in minutes before the visit) offered in the scheduler.
const List<int> kReminderLeadMinutes = <int>[0, 30, 60, 1440];

String reminderLeadLabel(int? minutesBefore) {
  return switch (minutesBefore) {
    null => 'No reminder',
    0 => 'At visit time',
    30 => '30 min before',
    60 => '1 hour before',
    1440 => '1 day before',
    _ => '$minutesBefore min before',
  };
}

/// Deterministic 31-bit notification id derived from a home's string id.
int notificationIdForHouse(String houseId) {
  var hash = 0x811c9dc5;
  for (final code in houseId.codeUnits) {
    hash ^= code;
    hash = (hash * 0x01000193) & 0x7fffffff;
  }
  return hash == 0 ? 1 : hash;
}

/// Small abstraction so unit/widget tests never touch platform channels.
abstract class ReminderService {
  Future<void> init();
  Future<bool> requestPermission();
  Future<void> syncForHouse(House house);
  Future<void> cancelForHouse(String houseId);
  Future<void> cancelAll();
  Future<void> syncAll(List<House> houses);
}

class NoopReminderService implements ReminderService {
  const NoopReminderService();

  @override
  Future<void> init() async {}

  @override
  Future<bool> requestPermission() async => true;

  @override
  Future<void> syncForHouse(House house) async {}

  @override
  Future<void> cancelForHouse(String houseId) async {}

  @override
  Future<void> cancelAll() async {}

  @override
  Future<void> syncAll(List<House> houses) async {}
}

class LocalReminderService implements ReminderService {
  LocalReminderService();

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  static const String _channelId = 'perch_tour_reminders';
  static const String _channelName = 'Tour reminders';
  static const String _channelDescription =
      'Notifications for scheduled home visits.';

  bool get _supported =>
      !kIsWeb && (Platform.isAndroid || Platform.isIOS || Platform.isMacOS);

  @override
  Future<void> init() async {
    if (_initialized || !_supported) return;
    try {
      tz_data.initializeTimeZones();
      const androidSettings = AndroidInitializationSettings(
        '@mipmap/ic_launcher',
      );
      const settings = InitializationSettings(android: androidSettings);
      await _plugin.initialize(settings: settings);
      _initialized = true;
    } catch (_) {
      // Never block app launch if notification initialization fails.
    }
  }

  @override
  Future<bool> requestPermission() async {
    if (!_supported) return false;
    await init();
    try {
      final android = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      if (android == null) return true;
      final granted = await android.requestNotificationsPermission();
      return granted ?? false;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<void> syncForHouse(House house) async {
    if (!_supported) return;
    await init();
    if (!_initialized) return;

    final id = notificationIdForHouse(house.id);
    final visitAt = house.tourDateTime;
    final lead = house.tourReminderMinutesBefore;
    final shouldCancel =
        visitAt == null ||
        lead == null ||
        house.status == HouseStatus.visited ||
        house.status == HouseStatus.passed;

    if (shouldCancel) {
      await _safeCancel(id);
      return;
    }

    final remindAt = visitAt.subtract(Duration(minutes: lead));
    if (!remindAt.isAfter(DateTime.now())) {
      await _safeCancel(id);
      return;
    }

    try {
      await _safeCancel(id);
      final scheduled = tz.TZDateTime.from(remindAt, tz.local);
      final where = house.address.trim().isEmpty
          ? ''
          : ' · ${house.address.trim()}';
      final details = NotificationDetails(
        android: AndroidNotificationDetails(
          _channelId,
          _channelName,
          channelDescription: _channelDescription,
          importance: Importance.high,
          priority: Priority.high,
        ),
      );
      await _plugin.zonedSchedule(
        id: id,
        scheduledDate: scheduled,
        notificationDetails: details,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        title: 'Visit: ${house.displayTitle}',
        body: '${formatTourDateTime(visitAt)}$where',
        payload: house.id,
      );
    } catch (_) {
      // Best-effort scheduling; saving the home always succeeds.
    }
  }

  @override
  Future<void> cancelForHouse(String houseId) async {
    if (!_supported) return;
    await init();
    if (!_initialized) return;
    await _safeCancel(notificationIdForHouse(houseId));
  }

  @override
  Future<void> cancelAll() async {
    if (!_supported) return;
    await init();
    if (!_initialized) return;
    try {
      await _plugin.cancelAll();
    } catch (_) {}
  }

  @override
  Future<void> syncAll(List<House> houses) async {
    if (!_supported) return;
    await init();
    if (!_initialized) return;
    await cancelAll();
    for (final house in houses) {
      await syncForHouse(house);
    }
  }

  Future<void> _safeCancel(int id) async {
    try {
      await _plugin.cancel(id: id);
    } catch (_) {}
  }
}
