import 'dart:async';

import 'package:flutter/material.dart';

import 'data/house_store.dart';
import 'data/perch_settings.dart';
import 'screens/home_screen.dart';
import 'screens/house_form_screen.dart';
import 'screens/splash_screen.dart';
import 'services/share_capture_service.dart';
import 'theme/perch_theme.dart';
import 'utils/share_listing_parser.dart';
import 'widgets/motion.dart';
import 'widgets/perch_snack_bar.dart';

class PerchApp extends StatefulWidget {
  const PerchApp({
    super.key,
    required this.store,
    this.settings,
    this.shareService,
  });

  final HouseStore store;

  /// When omitted (tests, previews) preferences live in memory with the
  /// India-first defaults.
  final SettingsController? settings;

  /// Optional override for tests; defaults to the native Android share bridge.
  final ShareCaptureService? shareService;

  @override
  State<PerchApp> createState() => _PerchAppState();
}

class _PerchAppState extends State<PerchApp> {
  final GlobalKey<NavigatorState> _navKey = GlobalKey<NavigatorState>();
  late final SettingsController _settings =
      widget.settings ?? SettingsController(InMemorySettingsRepository());
  late final ShareCaptureService _shareService =
      widget.shareService ?? ShareCaptureService();
  StreamSubscription<IncomingShare>? _shareSub;
  bool _openingShare = false;

  @override
  void initState() {
    super.initState();
    _shareSub = _shareService.onShare.listen(_handleIncomingShare);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final initial = await _shareService.getInitialShare();
      if (initial != null && mounted) {
        _handleIncomingShare(initial, coldStart: true);
      }
    });
  }

  @override
  void dispose() {
    _shareSub?.cancel();
    super.dispose();
  }

  Future<void> _handleIncomingShare(
    IncomingShare share, {
    bool coldStart = false,
  }) async {
    if (_openingShare || !mounted) return;
    final nav = _navKey.currentState;
    if (nav == null) return;
    _openingShare = true;
    try {
      final prefill = ShareListingParser.parseShared(
        text: share.text,
        subject: share.subject,
        photoPaths: share.imagePaths,
      );
      if (coldStart) {
        nav.pushAndRemoveUntil<void>(
          PageRouteBuilder<void>(
            pageBuilder: (_, _, _) => const HomeScreen(),
            transitionDuration: Duration.zero,
          ),
          (_) => false,
        );
      }
      final result = await nav.push<HouseFormResult>(
        PerchPageRoute<HouseFormResult>(
          builder: (_) => HouseFormScreen(prefill: prefill),
        ),
      );
      final ctx = _navKey.currentContext;
      if (result != null && ctx != null && ctx.mounted) {
        showPerchSnackBar(
          ctx,
          '${result.house.displayTitle} saved from ${prefill.sourceLabel}.',
          icon: Icons.auto_awesome_rounded,
          iconColor: const Color(0xFF9CD3B7),
        );
      }
    } finally {
      _openingShare = false;
    }
  }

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
              navigatorKey: _navKey,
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
