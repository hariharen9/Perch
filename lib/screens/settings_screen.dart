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
    final settings = SettingsScope.of(context);
    final store = HouseStoreScope.of(context);
    final houseCount = store.houses.length;
    final currency = settings.currency;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: kDarkSystemBars,
      child: Scaffold(
        backgroundColor: PerchColors.cream,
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
                    const Expanded(
                      child: Text(
                        'Settings',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontFamily: 'Manrope',
                          fontSize: 16.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.1,
                          color: PerchColors.ink,
                        ),
                      ),
                    ),
                    const SizedBox(width: 42),
                  ],
                ),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 22, 20, 36),
                  children: [
                    const Text(
                      'Make Perch\nyour own.',
                      style: TextStyle(
                        fontFamily: 'Fraunces',
                        fontSize: 34,
                        fontWeight: FontWeight.w600,
                        height: 1.04,
                        letterSpacing: -0.9,
                        color: PerchColors.ink,
                      ),
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'A few defaults for how you hunt — they stick for every '
                      'home you save.',
                      style: TextStyle(
                        fontFamily: 'Manrope',
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        height: 1.5,
                        color: PerchColors.muted,
                      ),
                    ),
                    const SizedBox(height: 24),
                    const _SectionLabel('PREFERENCES'),
                    _SettingsCard(
                      children: [
                        _SettingsTile(
                          key: const ValueKey<String>('settings_currency'),
                          icon: Icons.payments_outlined,
                          title: 'Currency for new homes',
                          subtitle: 'Used on new homes and the sample home.',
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
                                  color: PerchColors.pineSoft,
                                  borderRadius: BorderRadius.circular(100),
                                ),
                                child: Text(
                                  '$currency ${_currencyCode(currency)}'.trim(),
                                  style: const TextStyle(
                                    fontFamily: 'Manrope',
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w800,
                                    height: 1.15,
                                    color: PerchColors.pine,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 4),
                              const Icon(
                                Icons.chevron_right_rounded,
                                size: 22,
                                color: PerchColors.faint,
                              ),
                            ],
                          ),
                        ),
                        const _TileDivider(),
                        _SettingsTile(
                          key: const ValueKey<String>('settings_haptics'),
                          icon: Icons.touch_app_outlined,
                          title: 'Haptic feedback',
                          subtitle: 'Gentle taps when you save or change stage.',
                          onTap: () => _setHaptics(!settings.haptics),
                          trailing: Switch(
                            value: settings.haptics,
                            onChanged: _setHaptics,
                            thumbColor: WidgetStateProperty.resolveWith<Color?>(
                              (states) => states.contains(WidgetState.selected)
                                  ? Colors.white
                                  : null,
                            ),
                            trackColor: WidgetStateProperty.resolveWith<Color?>(
                              (states) => states.contains(WidgetState.selected)
                                  ? PerchColors.pine
                                  : null,
                            ),
                            trackOutlineColor:
                                WidgetStateProperty.resolveWith<Color?>(
                                  (states) =>
                                      states.contains(WidgetState.selected)
                                      ? PerchColors.pine
                                      : PerchColors.lineStrong,
                                ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 22),
                    const _SectionLabel('YOUR HOMES'),
                    _SettingsCard(
                      children: [
                        _SettingsTile(
                          key: const ValueKey<String>('settings_sample'),
                          icon: Icons.auto_awesome_outlined,
                          iconColor: PerchColors.terracottaDeep,
                          iconBackground: PerchColors.terracottaSoft,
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
                              : const Icon(
                                  Icons.add_circle_outline_rounded,
                                  size: 22,
                                  color: PerchColors.pine,
                                ),
                        ),
                        const _TileDivider(),
                        _SettingsTile(
                          key: const ValueKey<String>('settings_delete_all'),
                          icon: Icons.delete_sweep_outlined,
                          iconColor: PerchColors.danger,
                          iconBackground: PerchColors.dangerSoft,
                          title: 'Delete all homes',
                          titleColor: houseCount == 0
                              ? PerchColors.faint
                              : PerchColors.danger,
                          subtitle: houseCount == 0
                              ? 'Nothing saved yet.'
                              : 'Removes $houseCount '
                                    '${pluralize(houseCount, 'home')} and their '
                                    'photos from this device.',
                          onTap: houseCount == 0 || _clearingAll
                              ? null
                              : () => _deleteAllHomes(houseCount),
                          trailing: _clearingAll
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.2,
                                    color: PerchColors.danger,
                                  ),
                                )
                              : Icon(
                                  Icons.chevron_right_rounded,
                                  size: 22,
                                  color: houseCount == 0
                                      ? PerchColors.line
                                      : PerchColors.faint,
                                ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 22),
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
                              : const Icon(
                                  Icons.chevron_right_rounded,
                                  size: 22,
                                  color: PerchColors.faint,
                                ),
                        ),
                        const _TileDivider(),
                        _SettingsTile(
                          key: const ValueKey<String>('settings_restore'),
                          icon: Icons.restore_rounded,
                          title: 'Restore from backup',
                          subtitle: 'Import a Perch .zip (with photos) or .json.',
                          onTap: _restoringBackup ? null : _restoreBackup,
                          trailing: _restoringBackup
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.2,
                                  ),
                                )
                              : const Icon(
                                  Icons.chevron_right_rounded,
                                  size: 22,
                                  color: PerchColors.faint,
                                ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 22),
                    const _SectionLabel('ABOUT'),
                    _SettingsCard(
                      children: [
                        _SettingsTile(
                          key: const ValueKey<String>('settings_creator'),
                          icon: Icons.person_outline_rounded,
                          title: 'Made by $kCreatorName',
                          subtitle: 'hariharen.space',
                          onTap: _openCreator,
                          trailing: const Icon(
                            Icons.open_in_new_rounded,
                            size: 19,
                            color: PerchColors.pine,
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
                            style: const TextStyle(
                              fontFamily: 'Manrope',
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              height: 1.4,
                              color: PerchColors.muted,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Crafted in India · © 2026 $kCreatorName',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: 'Manrope',
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        height: 1.4,
                        color: PerchColors.faint,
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
    return Tooltip(
      message: tooltip,
      child: Semantics(
        button: true,
        label: tooltip,
        child: Material(
          color: PerchColors.surface,
          shape: const CircleBorder(side: BorderSide(color: PerchColors.line)),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            customBorder: const CircleBorder(),
            child: SizedBox(
              width: 42,
              height: 42,
              child: Icon(icon, size: 21, color: PerchColors.ink),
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
    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 0, 6, 9),
      child: Text(
        text,
        style: const TextStyle(
          fontFamily: 'Manrope',
          fontSize: 11.5,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.9,
          height: 1.2,
          color: PerchColors.muted,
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
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x0D14261E),
            blurRadius: 18,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: Material(
        color: PerchColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: const BorderSide(color: PerchColors.line),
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
    return const Divider(
      height: 1,
      thickness: 1,
      indent: 68,
      endIndent: 16,
      color: PerchColors.line,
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
    this.iconColor = PerchColors.pine,
    this.iconBackground = PerchColors.pineSoft,
    this.titleColor = PerchColors.ink,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;
  final Color iconColor;
  final Color iconBackground;
  final Color titleColor;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      splashColor: PerchColors.pine.withValues(alpha: 0.06),
      highlightColor: PerchColors.pine.withValues(alpha: 0.03),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: iconBackground,
                borderRadius: BorderRadius.circular(13),
              ),
              alignment: Alignment.center,
              child: Icon(icon, size: 20, color: iconColor),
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
                      color: titleColor,
                    ),
                  ),
                  if (subtitle != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitle!,
                      style: const TextStyle(
                        fontFamily: 'Manrope',
                        fontSize: 12.5,
                        fontWeight: FontWeight.w500,
                        height: 1.4,
                        color: PerchColors.muted,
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
    return SafeArea(
      top: false,
      child: Container(
        decoration: const BoxDecoration(
          color: PerchColors.surface,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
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
                  color: PerchColors.lineStrong,
                  borderRadius: BorderRadius.circular(100),
                ),
              ),
            ),
            const SizedBox(height: 18),
            const Text(
              'Default currency',
              style: TextStyle(
                fontFamily: 'Fraunces',
                fontSize: 24,
                fontWeight: FontWeight.w600,
                height: 1.1,
                letterSpacing: -0.4,
                color: PerchColors.ink,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'Applied to new homes and the sample home. Each saved home keeps '
              'its own currency.',
              style: TextStyle(
                fontFamily: 'Manrope',
                fontSize: 13,
                fontWeight: FontWeight.w500,
                height: 1.45,
                color: PerchColors.muted,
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
    return Material(
      color: selected ? PerchColors.pineSoft : PerchColors.cream,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: selected ? PerchColors.pine : PerchColors.line,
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
                  color: PerchColors.surface,
                  shape: BoxShape.circle,
                  border: Border.all(color: PerchColors.line),
                ),
                alignment: Alignment.center,
                child: Text(
                  symbol,
                  style: const TextStyle(
                    fontFamily: 'Fraunces',
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    height: 1.1,
                    color: PerchColors.pine,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  name,
                  style: const TextStyle(
                    fontFamily: 'Manrope',
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                    height: 1.3,
                    color: PerchColors.ink,
                  ),
                ),
              ),
              if (selected)
                const Icon(
                  Icons.check_circle_rounded,
                  size: 21,
                  color: PerchColors.pine,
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
    final exported = backup.exportedAt != null
        ? 'Exported ${formatDate(backup.exportedAt!)}'
        : 'Legacy JSON backup';
    return SafeArea(
      top: false,
      child: Container(
        decoration: const BoxDecoration(
          color: PerchColors.surface,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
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
                  color: PerchColors.lineStrong,
                  borderRadius: BorderRadius.circular(100),
                ),
              ),
            ),
            const SizedBox(height: 18),
            const Text(
              'Restore backup?',
              style: TextStyle(
                fontFamily: 'Fraunces',
                fontSize: 24,
                fontWeight: FontWeight.w600,
                height: 1.1,
                letterSpacing: -0.4,
                color: PerchColors.ink,
              ),
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(13),
              decoration: BoxDecoration(
                color: PerchColors.cream,
                borderRadius: BorderRadius.circular(15),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${backup.houses.length} ${pluralize(backup.houses.length, 'home')} · '
                    '${backup.photoCount} ${pluralize(backup.photoCount, 'photo')}',
                    style: const TextStyle(
                      fontFamily: 'Manrope',
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: PerchColors.ink,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    duplicateCount > 0
                        ? '$exported · $duplicateCount already on this device'
                        : exported,
                    style: const TextStyle(
                      fontFamily: 'Manrope',
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: PerchColors.muted,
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
                  foregroundColor: PerchColors.danger,
                  side: BorderSide(
                    color: PerchColors.danger.withValues(alpha: 0.35),
                  ),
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
