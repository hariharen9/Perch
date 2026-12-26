import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/backup_service.dart';
import '../data/file_house_repository.dart';
import '../data/house_store.dart';
import '../data/perch_settings.dart';
import '../data/sample_house.dart';
import '../theme/perch_theme.dart';
import '../utils/formatters.dart';
import '../utils/haptics.dart';
import '../widgets/brand.dart';
import '../widgets/motion.dart';
import '../widgets/perch_snack_bar.dart';

/// Everything adjustable in Perch, plus the small "about" details. Every
/// control here is wired: preferences persist, the sample home is added with
/// the chosen currency, "delete all" clears homes and photos, and the creator
/// credit opens hariharen.space.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _addingSample = false;
  bool _clearingAll = false;
  bool _exportingBackup = false;
  bool _restoringBackup = false;

  String _currencyCode(String symbol) {
    return switch (symbol) {
      '₹' => 'INR',
      '\$' => 'USD',
      '€' => 'EUR',
      '£' => 'GBP',
      _ => '',
    };
  }

  void _showError(String message) {
    if (!mounted) return;
    showPerchSnackBar(
      context,
      message,
      icon: Icons.error_outline_rounded,
      iconColor: const Color(0xFFF3B18E),
    );
  }

  Future<void> _pickCurrency() async {
    PerchHaptics.selectionClick();
    final controller = SettingsScope.read(context);
    final chosen = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      barrierColor: const Color(0x80101814),
      builder: (_) => _CurrencySheet(selected: controller.currency),
    );
    if (chosen == null || !mounted || chosen == controller.currency) return;
    try {
      await controller.setCurrency(chosen);
      PerchHaptics.selectionClick();
      if (!mounted) return;
      showPerchSnackBar(
        context,
        'New homes will use ${currencyName(chosen)}.',
        icon: Icons.check_circle_outline_rounded,
        iconColor: const Color(0xFF9CD3B7),
      );
    } catch (_) {
      _showError('Couldn\'t save that preference. Please try again.');
    }
  }

  Future<void> _setHaptics(bool value) async {
    final controller = SettingsScope.read(context);
    try {
      await controller.setHaptics(value);
      if (value) PerchHaptics.selectionClick();
    } catch (_) {
      _showError('Couldn\'t save that preference. Please try again.');
    }
  }

  Future<void> _setThemeMode(ThemeMode mode) async {
    final controller = SettingsScope.read(context);
    PerchHaptics.selectionClick();
    try {
      await controller.setThemeMode(mode);
    } catch (_) {
      _showError('Couldn\'t save appearance preference. Please try again.');
    }
  }

  Future<void> _addSampleHome() async {
    if (_addingSample) return;
    PerchHaptics.selectionClick();
    setState(() => _addingSample = true);
    final store = HouseStoreScope.read(context);
    final currency = SettingsScope.read(context).currency;
    final sample = buildSampleHouse(currency: currency);
    try {
      await store.saveHouse(house: sample, orderedPhotos: sample.photos);
      if (!mounted) return;
      showPerchSnackBar(
        context,
        '${sample.title} added to your homes.',
        icon: Icons.cottage_rounded,
        iconColor: const Color(0xFF9CD3B7),
      );
    } catch (_) {
      _showError('Couldn\'t add the sample home. Please try again.');
    } finally {
      if (mounted) setState(() => _addingSample = false);
    }
  }

  Future<void> _deleteAllHomes(int count) async {
    if (_clearingAll || count == 0) return;
    PerchHaptics.selectionClick();
    final confirmed =
        await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: const Text('Delete all homes?'),
            content: Text(
              'This removes all $count ${pluralize(count, 'home')} and their '
              'copied photos from this device. It can\'t be undone.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.of(dialogContext).pop(true),
                style: FilledButton.styleFrom(
                  backgroundColor: PerchColors.danger,
                  minimumSize: const Size(0, 46),
                ),
                child: const Text('Delete all'),
              ),
            ],
          ),
        ) ??
        false;
    if (!confirmed || !mounted) return;

    final store = HouseStoreScope.read(context);
    setState(() => _clearingAll = true);
    try {
      await store.deleteAllHouses();
      if (!mounted) return;
      showPerchSnackBar(
        context,
        'All ${pluralize(count, 'home')} deleted.',
        icon: Icons.delete_outline_rounded,
        iconColor: const Color(0xFFF3B18E),
      );
    } catch (_) {
      _showError('Couldn\'t delete your homes. Please try again.');
    } finally {
      if (mounted) setState(() => _clearingAll = false);
    }
  }

  Future<void> _exportBackup() async {
    if (_exportingBackup) return;
    PerchHaptics.selectionClick();
    final store = HouseStoreScope.read(context);
    final settings = SettingsScope.read(context).settings;
    if (store.houses.isEmpty) {
      showPerchSnackBar(
        context,
        'Save at least one home before exporting a backup.',
        icon: Icons.info_outline_rounded,
      );
      return;
    }
    setState(() => _exportingBackup = true);
    try {
      final exported = await BackupService.exportToTempFile(
        houses: store.houses,
        settings: settings,
      );
      if (!mounted) return;
      final summary = exported.summary;
      await SharePlus.instance.share(
        ShareParams(
          files: <XFile>[
            XFile(exported.filePath, mimeType: 'application/zip'),
          ],
          subject: 'Perch backup',
          text:
              'Perch backup: ${summary.houseCount} ${pluralize(summary.houseCount, 'home')}, '
              '${summary.photoCount} ${pluralize(summary.photoCount, 'photo')}.',
        ),
      );
    } catch (_) {
      _showError('Couldn\'t export your backup. Please try again.');
    } finally {
      if (mounted) setState(() => _exportingBackup = false);
    }
  }

  Future<void> _restoreBackup() async {
    if (_restoringBackup) return;
    PerchHaptics.selectionClick();
    final store = HouseStoreScope.read(context);
    final settingsController = SettingsScope.read(context);
    setState(() => _restoringBackup = true);
    try {
      final file = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: <String>['zip', 'json'],
      );
      if (file == null || !mounted) return;
      final bytes = await file.readAsBytes();
      if (bytes.isEmpty) {
        _showError('Couldn\'t read that backup file.');
        return;
      }

      final backup = BackupService.parseBytes(bytes);
      if (backup.houses.isEmpty) {
        _showError('No saved homes were found in that backup.');
        return;
      }

      if (!mounted) return;
      final existingIds = store.houses.map((h) => h.id).toSet();
      final duplicateCount = backup.houses
          .where((h) => existingIds.contains(h.id))
          .length;

      final mode = await showModalBottomSheet<RestoreMode>(
        context: context,
        isScrollControlled: true,
        barrierColor: const Color(0x80101814),
        builder: (_) => _RestoreSheet(
          backup: backup,
          duplicateCount: duplicateCount,
          hasExisting: store.houses.isNotEmpty,
        ),
      );
      if (mode == null || !mounted) return;

      final prepared = await BackupService.prepareRestore(
        backup: backup,
        existingHouses: store.houses,
        mode: mode,
        repository: FileHouseRepository(),
      );
      await store.replaceAll(prepared.houses);
      if (mode == RestoreMode.replace && backup.settings != null) {
        await settingsController.setCurrency(backup.settings!.currency);
        await settingsController.setHaptics(backup.settings!.haptics);
      }

      if (!mounted) return;
      final r = prepared.result;
      final skippedNote = r.skippedCount > 0
          ? ' (${r.skippedCount} already saved)'
          : '';
      showPerchSnackBar(
        context,
        'Restored ${r.addedCount} ${pluralize(r.addedCount, 'home')}$skippedNote.',
        icon: Icons.check_circle_outline_rounded,
        iconColor: const Color(0xFF9CD3B7),
      );
    } on FormatException catch (error) {
      _showError(error.message);
    } catch (_) {
      _showError('Couldn\'t restore that backup. Make sure it\'s a valid Perch ZIP or JSON.');
    } finally {
      if (mounted) setState(() => _restoringBackup = false);
    }
  }

  Future<void> _openCreator() async {
    PerchHaptics.light();
    try {
      final opened = await launchUrl(
        Uri.parse(kCreatorUrl),
        mode: LaunchMode.externalApplication,
      );
      if (!opened) _showError('Couldn\'t open hariharen.space.');
    } catch (_) {
      _showError('Couldn\'t open hariharen.space.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final settings = SettingsScope.of(context);
    final store = HouseStoreScope.of(context);
    final houseCount = store.houses.length;
    final currency = settings.currency;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: p.systemBars,
      child: Scaffold(
        backgroundColor: p.cream,
        body: SafeArea(
          bottom: false,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                child: Row(
                  children: [
                    _TopBarButton(
                      key: const ValueKey<String>('settings_back'),
                      icon: Icons.arrow_back_rounded,
                      tooltip: 'Back',
                      onTap: () => Navigator.of(context).maybePop(),
                    ),
                    Expanded(
                      child: Text(
                        'Settings',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontFamily: 'Manrope',
                          fontSize: 16.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.1,
                          color: p.ink,
                        ),
                      ),
                    ),
                    const SizedBox(width: 42),
                  ],
                ),
              ),
              Expanded(
                child: ListView(
                  physics: const BouncingScrollPhysics(
                    parent: AlwaysScrollableScrollPhysics(),
                  ),
                  padding: const EdgeInsets.fromLTRB(20, 22, 20, 36),
                  children: [
                    FadeSlideIn(
                      offsetY: 12,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Make Perch\nyour own.',
                            style: TextStyle(
                              fontFamily: 'Fraunces',
                              fontSize: 34,
                              fontWeight: FontWeight.w600,
                              height: 1.04,
                              letterSpacing: -0.9,
                              color: p.ink,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            'A few defaults for how you hunt — they stick for every '
                            'home you save.',
                            style: TextStyle(
                              fontFamily: 'Manrope',
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                              height: 1.5,
                              color: p.muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                    FadeSlideIn(
                      delay: const Duration(milliseconds: 60),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const _SectionLabel('APPEARANCE'),
                          _ThemeSegmentedCard(
                            selected: settings.themeMode,
                            onSelected: _setThemeMode,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 22),
                    FadeSlideIn(
                      delay: const Duration(milliseconds: 110),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const _SectionLabel('PREFERENCES'),
                          _SettingsCard(
                            children: [
                              _SettingsTile(
                                key: const ValueKey<String>(
                                  'settings_currency',
                                ),
                                icon: Icons.payments_outlined,
                                title: 'Currency for new homes',
                                subtitle:
                                    'Used on new homes and the sample home.',
                                onTap: _pickCurrency,
                                trailing: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 6,
                                      ),
                                      decoration: BoxDecoration(
                                        color: p.pineSoft,
                                        borderRadius: BorderRadius.circular(
                                          100,
                                        ),
                                      ),
                                      child: Text(
                                        '$currency ${_currencyCode(currency)}'
                                            .trim(),
                                        style: TextStyle(
                                          fontFamily: 'Manrope',
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w800,
                                          height: 1.15,
                                          color: p.pine,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 4),
                                    Icon(
                                      Icons.chevron_right_rounded,
                                      size: 22,
                                      color: p.faint,
                                    ),
                                  ],
                                ),
                              ),
                              const _TileDivider(),
                              _SettingsTile(
                                key: const ValueKey<String>('settings_haptics'),
                                icon: Icons.touch_app_outlined,
                                title: 'Haptic feedback',
                                subtitle:
                                    'Gentle taps when you save or change stage.',
                                onTap: () => _setHaptics(!settings.haptics),
                                trailing: Switch(
                                  value: settings.haptics,
                                  onChanged: _setHaptics,
                                  thumbColor:
                                      WidgetStateProperty.resolveWith<Color?>(
                                        (states) =>
                                            states.contains(
                                              WidgetState.selected,
                                            )
                                            ? Colors.white
                                            : null,
                                      ),
                                  trackColor:
                                      WidgetStateProperty.resolveWith<Color?>(
                                        (states) =>
                                            states.contains(
                                              WidgetState.selected,
                                            )
                                            ? p.primaryFill
                                            : null,
                                      ),
                                  trackOutlineColor:
                                      WidgetStateProperty.resolveWith<Color?>(
                                        (states) =>
                                            states.contains(
                                              WidgetState.selected,
                                            )
                                            ? p.primaryFill
                                            : p.lineStrong,
                                      ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 22),
                    FadeSlideIn(
                      delay: const Duration(milliseconds: 160),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const _SectionLabel('YOUR HOMES'),
                          _SettingsCard(
                            children: [
                              _SettingsTile(
                                key: const ValueKey<String>('settings_sample'),
                                icon: Icons.auto_awesome_outlined,
                                iconColor: p.terracottaDeep,
                                iconBackground: p.terracottaSoft,
                                title: 'Add the sample home',
                                subtitle:
                                    'Mango Tree Villa — an Indian example to explore.',
                                onTap: _addingSample ? null : _addSampleHome,
                                trailing: _addingSample
                                    ? const SizedBox(
                                        width: 20,
                                        height: 20,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2.2,
                                        ),
                                      )
                                    : Icon(
                                        Icons.add_circle_outline_rounded,
                                        size: 22,
                                        color: p.pine,
                                      ),
                              ),
                              const _TileDivider(),
                              _SettingsTile(
                                key: const ValueKey<String>(
                                  'settings_delete_all',
                                ),
                                icon: Icons.delete_sweep_outlined,
                                iconColor: p.danger,
                                iconBackground: p.dangerSoft,
                                title: 'Delete all homes',
                                titleColor: houseCount == 0
                                    ? p.faint
                                    : p.danger,
                                subtitle: houseCount == 0
                                    ? 'Nothing saved yet.'
                                    : 'Removes $houseCount '
                                          '${pluralize(houseCount, 'home')} and their '
                                          'photos from this device.',
                                onTap: houseCount == 0 || _clearingAll
                                    ? null
                                    : () => _deleteAllHomes(houseCount),
                                trailing: _clearingAll
                                    ? SizedBox(
                                        width: 20,
                                        height: 20,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2.2,
                                          color: p.danger,
                                        ),
                                      )
                                    : Icon(
                                        Icons.chevron_right_rounded,
                                        size: 22,
                                        color: houseCount == 0
                                            ? p.line
                                            : p.faint,
                                      ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 22),
                    FadeSlideIn(
                      delay: const Duration(milliseconds: 210),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const _SectionLabel('BACKUP & RESTORE'),
                          _SettingsCard(
                            children: [
                              _SettingsTile(
                                key: const ValueKey<String>('settings_export'),
                                icon: Icons.ios_share_rounded,
                                title: 'Export backup',
                                subtitle: houseCount == 0
                                    ? 'Save a home first to create a backup.'
                                    : '$houseCount ${pluralize(houseCount, 'home')} · '
                                          '${BackupService.countLocalPhotos(store.houses)} '
                                          '${pluralize(BackupService.countLocalPhotos(store.houses), 'photo')} (ZIP)',
                                onTap: _exportingBackup ? null : _exportBackup,
                                trailing: _exportingBackup
                                    ? const SizedBox(
                                        width: 20,
                                        height: 20,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2.2,
                                        ),
                                      )
                                    : Icon(
                                        Icons.chevron_right_rounded,
                                        size: 22,
                                        color: p.faint,
                                      ),
                              ),
                              const _TileDivider(),
                              _SettingsTile(
                                key: const ValueKey<String>('settings_restore'),
                                icon: Icons.restore_rounded,
                                title: 'Restore from backup',
                                subtitle:
                                    'Import a Perch .zip (with photos) or .json.',
                                onTap: _restoringBackup ? null : _restoreBackup,
                                trailing: _restoringBackup
                                    ? const SizedBox(
                                        width: 20,
                                        height: 20,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2.2,
                                        ),
                                      )
                                    : Icon(
                                        Icons.chevron_right_rounded,
                                        size: 22,
                                        color: p.faint,
                                      ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 22),
                    FadeSlideIn(
                      delay: const Duration(milliseconds: 260),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const _SectionLabel('ABOUT'),
                          _SettingsCard(
                            children: [
                              _SettingsTile(
                                key: const ValueKey<String>('settings_creator'),
                                icon: Icons.person_outline_rounded,
                                title: 'Made by $kCreatorName',
                                subtitle: 'hariharen.space',
                                onTap: _openCreator,
                                trailing: Icon(
                                  Icons.open_in_new_rounded,
                                  size: 19,
                                  color: p.pine,
                                ),
                              ),
                              const _TileDivider(),
                              const _SettingsTile(
                                icon: Icons.lock_outline_rounded,
                                title: 'Version $kPerchVersion',
                                subtitle:
                                    'Offline-first · No account · No tracking',
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const PerchMark(size: 18),
                        const SizedBox(width: 7),
                        Flexible(
                          child: Text(
                            'Your homes and photos stay on this device.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontFamily: 'Manrope',
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              height: 1.4,
                              color: p.muted,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Crafted in India · © 2026 $kCreatorName',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: 'Manrope',
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        height: 1.4,
                        color: p.faint,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ThemeSegmentedCard extends StatelessWidget {
  const _ThemeSegmentedCard({
    required this.selected,
    required this.onSelected,
  });

  final ThemeMode selected;
  final ValueChanged<ThemeMode> onSelected;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    const modes = <(ThemeMode, String, IconData)>[
      (ThemeMode.system, 'System', Icons.brightness_auto_rounded),
      (ThemeMode.light, 'Light', Icons.light_mode_rounded),
      (ThemeMode.dark, 'Dark', Icons.dark_mode_rounded),
    ];
    final selectedIndex = modes.indexWhere((m) => m.$1 == selected);

    return Container(
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: p.line),
        boxShadow: p.isDark
            ? const <BoxShadow>[]
            : const <BoxShadow>[
                BoxShadow(
                  color: Color(0x0D14261E),
                  blurRadius: 18,
                  offset: Offset(0, 6),
                ),
              ],
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final segmentWidth = constraints.maxWidth / modes.length;
          return Stack(
            children: [
              AnimatedPositioned(
                duration: const Duration(milliseconds: 260),
                curve: Curves.easeOutCubic,
                left: segmentWidth * (selectedIndex < 0 ? 0 : selectedIndex),
                top: 0,
                bottom: 0,
                width: segmentWidth,
                child: Container(
                  decoration: BoxDecoration(
                    color: p.pineSoft,
                    borderRadius: BorderRadius.circular(15),
                    border: Border.all(color: p.pine.withValues(alpha: 0.25)),
                  ),
                ),
              ),
              Row(
                children: [
                  for (final (mode, label, icon) in modes)
                    Expanded(
                      child: Material(
                        type: MaterialType.transparency,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(15),
                          onTap: () => onSelected(mode),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  icon,
                                  size: 16,
                                  color: mode == selected ? p.pine : p.muted,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  label,
                                  style: TextStyle(
                                    fontFamily: 'Manrope',
                                    fontSize: 13,
                                    fontWeight: mode == selected
                                        ? FontWeight.w800
                                        : FontWeight.w600,
                                    color: mode == selected ? p.pine : p.muted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}

class _TopBarButton extends StatelessWidget {
  const _TopBarButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Tooltip(
      message: tooltip,
      child: Semantics(
        button: true,
        label: tooltip,
        child: PressableScale(
          pressedScale: 0.92,
          child: Material(
            color: p.surface,
            shape: CircleBorder(side: BorderSide(color: p.line)),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onTap,
              customBorder: const CircleBorder(),
              child: SizedBox(
                width: 42,
                height: 42,
                child: Icon(icon, size: 21, color: p.ink),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 0, 6, 9),
      child: Text(
        text,
        style: TextStyle(
          fontFamily: 'Manrope',
          fontSize: 11.5,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.9,
          height: 1.2,
          color: p.muted,
        ),
      ),
    );
  }
}

class _SettingsCard extends StatelessWidget {
  const _SettingsCard({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        boxShadow: p.isDark
            ? const <BoxShadow>[]
            : const <BoxShadow>[
                BoxShadow(
                  color: Color(0x0D14261E),
                  blurRadius: 18,
                  offset: Offset(0, 6),
                ),
              ],
      ),
      child: Material(
        color: p.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(color: p.line),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(children: children),
      ),
    );
  }
}

class _TileDivider extends StatelessWidget {
  const _TileDivider();

  @override
  Widget build(BuildContext context) {
    return Divider(
      height: 1,
      thickness: 1,
      indent: 68,
      endIndent: 16,
      color: context.palette.line,
    );
  }
}

class _SettingsTile extends StatelessWidget {
  const _SettingsTile({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.trailing,
    this.onTap,
    this.iconColor,
    this.iconBackground,
    this.titleColor,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;
  final Color? iconColor;
  final Color? iconBackground;
  final Color? titleColor;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return InkWell(
      onTap: onTap,
      splashColor: p.pine.withValues(alpha: 0.08),
      highlightColor: p.pine.withValues(alpha: 0.04),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: iconBackground ?? p.pineSoft,
                borderRadius: BorderRadius.circular(13),
              ),
              alignment: Alignment.center,
              child: Icon(icon, size: 20, color: iconColor ?? p.pine),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontFamily: 'Manrope',
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                      height: 1.3,
                      letterSpacing: -0.1,
                      color: titleColor ?? p.ink,
                    ),
                  ),
                  if (subtitle != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitle!,
                      style: TextStyle(
                        fontFamily: 'Manrope',
                        fontSize: 12.5,
                        fontWeight: FontWeight.w500,
                        height: 1.4,
                        color: p.muted,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (trailing != null) ...[const SizedBox(width: 10), trailing!],
          ],
        ),
      ),
    );
  }
}

/// Bottom sheet with the four supported currencies. Tapping a row pops the
/// chosen symbol; the caller persists it.
class _CurrencySheet extends StatelessWidget {
  const _CurrencySheet({required this.selected});

  final String selected;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return SafeArea(
      top: false,
      child: Container(
        decoration: BoxDecoration(
          color: p.surfaceElevated,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          border: p.isDark ? Border(top: BorderSide(color: p.line)) : null,
        ),
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(
                  color: p.lineStrong,
                  borderRadius: BorderRadius.circular(100),
                ),
              ),
            ),
            const SizedBox(height: 18),
            Text(
              'Default currency',
              style: TextStyle(
                fontFamily: 'Fraunces',
                fontSize: 24,
                fontWeight: FontWeight.w600,
                height: 1.1,
                letterSpacing: -0.4,
                color: p.ink,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Applied to new homes and the sample home. Each saved home keeps '
              'its own currency.',
              style: TextStyle(
                fontFamily: 'Manrope',
                fontSize: 13,
                fontWeight: FontWeight.w500,
                height: 1.45,
                color: p.muted,
              ),
            ),
            const SizedBox(height: 16),
            for (final symbol in kSupportedCurrencies) ...[
              _CurrencyOption(
                symbol: symbol,
                name: currencyName(symbol),
                selected: symbol == selected,
                onTap: () => Navigator.of(context).pop(symbol),
              ),
              if (symbol != kSupportedCurrencies.last) const SizedBox(height: 8),
            ],
          ],
        ),
      ),
    );
  }
}

class _CurrencyOption extends StatelessWidget {
  const _CurrencyOption({
    required this.symbol,
    required this.name,
    required this.selected,
    required this.onTap,
  });

  final String symbol;
  final String name;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Material(
      color: selected ? p.pineSoft : p.cream,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: selected ? p.pine : p.line,
          width: selected ? 1.4 : 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: p.surface,
                  shape: BoxShape.circle,
                  border: Border.all(color: p.line),
                ),
                alignment: Alignment.center,
                child: Text(
                  symbol,
                  style: TextStyle(
                    fontFamily: 'Fraunces',
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    height: 1.1,
                    color: p.pine,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  name,
                  style: TextStyle(
                    fontFamily: 'Manrope',
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                    height: 1.3,
                    color: p.ink,
                  ),
                ),
              ),
              if (selected)
                Icon(
                  Icons.check_circle_rounded,
                  size: 21,
                  color: p.pine,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RestoreSheet extends StatelessWidget {
  const _RestoreSheet({
    required this.backup,
    required this.duplicateCount,
    required this.hasExisting,
  });

  final ParsedBackup backup;
  final int duplicateCount;
  final bool hasExisting;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final exported = backup.exportedAt != null
        ? 'Exported ${formatDate(backup.exportedAt!)}'
        : 'Legacy JSON backup';
    return SafeArea(
      top: false,
      child: Container(
        decoration: BoxDecoration(
          color: p.surfaceElevated,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          border: p.isDark ? Border(top: BorderSide(color: p.line)) : null,
        ),
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(
                  color: p.lineStrong,
                  borderRadius: BorderRadius.circular(100),
                ),
              ),
            ),
            const SizedBox(height: 18),
            Text(
              'Restore backup?',
              style: TextStyle(
                fontFamily: 'Fraunces',
                fontSize: 24,
                fontWeight: FontWeight.w600,
                height: 1.1,
                letterSpacing: -0.4,
                color: p.ink,
              ),
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(13),
              decoration: BoxDecoration(
                color: p.cream,
                borderRadius: BorderRadius.circular(15),
                border: Border.all(color: p.line),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${backup.houses.length} ${pluralize(backup.houses.length, 'home')} · '
                    '${backup.photoCount} ${pluralize(backup.photoCount, 'photo')}',
                    style: TextStyle(
                      fontFamily: 'Manrope',
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: p.ink,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    duplicateCount > 0
                        ? '$exported · $duplicateCount already on this device'
                        : exported,
                    style: TextStyle(
                      fontFamily: 'Manrope',
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: p.muted,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: () => Navigator.of(context).pop(RestoreMode.merge),
              icon: const Icon(Icons.merge_rounded, size: 19),
              label: Text(
                hasExisting ? 'Merge with current homes' : 'Restore homes',
              ),
            ),
            if (hasExisting) ...[
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: () => Navigator.of(context).pop(RestoreMode.replace),
                icon: const Icon(Icons.swap_horiz_rounded, size: 19),
                label: const Text('Replace all current homes'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: p.danger,
                  side: BorderSide(color: p.danger.withValues(alpha: 0.35)),
                ),
              ),
            ],
            const SizedBox(height: 6),
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Cancel'),
            ),
          ],
        ),
      ),
    );
  }
}
