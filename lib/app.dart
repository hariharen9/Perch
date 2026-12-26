import 'package:flutter/material.dart';

import 'data/house_store.dart';
import 'data/perch_settings.dart';
import 'screens/splash_screen.dart';
import 'theme/perch_theme.dart';

class PerchApp extends StatefulWidget {
  const PerchApp({super.key, required this.store, this.settings});

  final HouseStore store;

  /// When omitted (tests, previews) preferences live in memory with the
  /// India-first defaults.
  final SettingsController? settings;

  @override
  State<PerchApp> createState() => _PerchAppState();
}

class _PerchAppState extends State<PerchApp> {
  late final SettingsController _settings =
      widget.settings ?? SettingsController(InMemorySettingsRepository());

  @override
  Widget build(BuildContext context) {
    return SettingsScope(
      controller: _settings,
      child: HouseStoreScope(
        store: widget.store,
        child: ListenableBuilder(
          listenable: _settings,
          builder: (context, _) {
            return MaterialApp(
              title: 'Perch',
              debugShowCheckedModeBanner: false,
              theme: buildPerchTheme(brightness: Brightness.light),
              darkTheme: buildPerchTheme(brightness: Brightness.dark),
              themeMode: _settings.themeMode,
              themeAnimationDuration: const Duration(milliseconds: 300),
              themeAnimationCurve: Curves.easeInOutCubic,
              home: const SplashScreen(),
            );
          },
        ),
      ),
    );
  }
}
