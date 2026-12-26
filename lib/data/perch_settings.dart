import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';

import '../utils/formatters.dart';
import '../utils/haptics.dart';

/// Shown in Settings › About.
const String kPerchVersion = '1.0.0';

/// The creator credit shown in Settings and opened in the browser.
const String kCreatorName = 'Hariharen';
const String kCreatorUrl = 'https://hariharen.space';

/// Small, user-owned preferences that stick across launches.
class PerchSettings {
  const PerchSettings({
    this.currency = '₹',
    this.haptics = true,
    this.themeMode = ThemeMode.system,
  });

  /// Currency symbol used for new homes and the sample home.
  final String currency;

  /// Subtle haptic taps on save, status changes and selections.
  final bool haptics;

  /// Light, dark, or follow system appearance.
  final ThemeMode themeMode;

  PerchSettings copyWith({
    String? currency,
    bool? haptics,
    ThemeMode? themeMode,
  }) {
    return PerchSettings(
      currency: currency ?? this.currency,
      haptics: haptics ?? this.haptics,
      themeMode: themeMode ?? this.themeMode,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'version': 1,
    'currency': currency,
    'haptics': haptics,
    'themeMode': themeMode.name,
  };

  factory PerchSettings.fromJson(Map<String, dynamic> json) {
    final symbol = json['currency'];
    final haptic = json['haptics'];
    final modeName = json['themeMode'];
    final mode = switch (modeName) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
    return PerchSettings(
      currency: symbol is String && kSupportedCurrencies.contains(symbol)
          ? symbol
          : '₹',
      haptics: haptic is bool ? haptic : true,
      themeMode: mode,
    );
  }
}

abstract class SettingsRepository {
  Future<PerchSettings> load();
  Future<void> save(PerchSettings settings);
}

/// Used by tests and as a safe fallback before the file repository loads.
class InMemorySettingsRepository implements SettingsRepository {
  PerchSettings _value = const PerchSettings();

  @override
  Future<PerchSettings> load() async => _value;

  @override
  Future<void> save(PerchSettings settings) async {
    _value = settings;
  }
}

/// Stores preferences next to the homes file:
/// `<documents>/perch/perch_settings.json`.
class FileSettingsRepository implements SettingsRepository {
  FileSettingsRepository({Future<Directory> Function()? directoryProvider})
    : _directoryProvider = directoryProvider ?? getApplicationDocumentsDirectory;

  final Future<Directory> Function() _directoryProvider;
  static const String _fileName = 'perch_settings.json';

  Future<File> _file() async {
    final base = await _directoryProvider();
    final dir = Directory('${base.path}${Platform.pathSeparator}perch');
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return File('${dir.path}${Platform.pathSeparator}$_fileName');
  }

  @override
  Future<PerchSettings> load() async {
    try {
      final file = await _file();
      if (!await file.exists()) return const PerchSettings();
      final raw = await file.readAsString();
      if (raw.trim().isEmpty) return const PerchSettings();
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return const PerchSettings();
      return PerchSettings.fromJson(Map<String, dynamic>.from(decoded));
    } catch (_) {
      // Preferences should never block launch; fall back to defaults.
      return const PerchSettings();
    }
  }

  @override
  Future<void> save(PerchSettings settings) async {
    final file = await _file();
    final temp = File('${file.path}.tmp');
    await temp.writeAsString(jsonEncode(settings.toJson()), flush: true);
    try {
      await temp.rename(file.path);
    } on FileSystemException {
      if (await file.exists()) {
        await file.delete();
      }
      await temp.rename(file.path);
    }
  }
}

/// Holds preferences in memory, persists changes, and rolls back if a write
/// fails so the Settings screen always shows what is actually saved.
class SettingsController extends ChangeNotifier {
  SettingsController(this._repository);

  final SettingsRepository _repository;
  PerchSettings _settings = const PerchSettings();

  PerchSettings get settings => _settings;
  String get currency => _settings.currency;
  bool get haptics => _settings.haptics;
  ThemeMode get themeMode => _settings.themeMode;

  Future<void> load() async {
    try {
      _settings = await _repository.load();
    } catch (_) {
      _settings = const PerchSettings();
    }
    PerchHaptics.enabled = _settings.haptics;
    notifyListeners();
  }

  Future<void> setCurrency(String value) async {
    if (!kSupportedCurrencies.contains(value) ||
        value == _settings.currency) {
      return;
    }
    await _commit(_settings.copyWith(currency: value));
  }

  Future<void> setHaptics(bool enabled) async {
    if (enabled == _settings.haptics) return;
    await _commit(_settings.copyWith(haptics: enabled));
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    if (mode == _settings.themeMode) return;
    await _commit(_settings.copyWith(themeMode: mode));
  }

  Future<void> _commit(PerchSettings next) async {
    final previous = _settings;
    _settings = next;
    PerchHaptics.enabled = next.haptics;
    notifyListeners();
    try {
      await _repository.save(next);
    } catch (_) {
      _settings = previous;
      PerchHaptics.enabled = previous.haptics;
      notifyListeners();
      rethrow;
    }
  }
}

/// Lightweight dependency injection for preferences, mirroring HouseStoreScope.
class SettingsScope extends InheritedNotifier<SettingsController> {
  const SettingsScope({
    super.key,
    required SettingsController controller,
    required super.child,
  }) : super(notifier: controller);

  /// Subscribes the caller to settings changes.
  static SettingsController of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<SettingsScope>();
    assert(scope != null, 'No SettingsScope found above this widget');
    return scope!.notifier!;
  }

  /// Reads settings in callbacks and initState without subscribing.
  static SettingsController read(BuildContext context) {
    final scope = context.getInheritedWidgetOfExactType<SettingsScope>();
    assert(scope != null, 'No SettingsScope found above this widget');
    return scope!.notifier!;
  }
}
