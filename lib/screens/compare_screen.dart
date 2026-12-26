import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/house_store.dart';
import '../models/house.dart';
import '../theme/perch_theme.dart';
import '../theme/status_style.dart';
import '../utils/formatters.dart';
import '../utils/haptics.dart';
import '../widgets/house_photo.dart';
import '../widgets/motion.dart';
import '../widgets/status_pill.dart';
import 'house_detail_screen.dart';

/// Returns the indices holding the best numeric value (lowest or highest).
/// Returns an empty set if fewer than two non-null values exist or if all
/// non-null values are tied.
Set<int> bestNumericIndices(
  List<num?> values, {
  required bool lowerIsBetter,
}) {
  final valid = <int>[
    for (var i = 0; i < values.length; i++)
      if (values[i] != null) i,
  ];
  if (valid.length < 2) return const <int>{};

  num best = values[valid.first]!;
  for (final i in valid.skip(1)) {
    final v = values[i]!;
    if (lowerIsBetter ? v < best : v > best) {
      best = v;
    }
  }
  final winners = valid.where((i) => values[i] == best).toSet();
  // Don't highlight everyone when it's a tie.
  return winners.length == valid.length ? const <int>{} : winners;
}

class CompareScreen extends StatefulWidget {
  const CompareScreen({super.key, this.initialIds = const <String>[]});

  final List<String> initialIds;

  @override
  State<CompareScreen> createState() => _CompareScreenState();
}

class _CompareScreenState extends State<CompareScreen> {
  final List<String> _selectedIds = <String>[];

  @override
  void initState() {
    super.initState();
    _selectedIds.addAll(widget.initialIds.take(3));
  }

  void _syncDefaults(List<House> all) {
    final validIds = all.map((h) => h.id).toSet();
    _selectedIds.removeWhere((id) => !validIds.contains(id));
    if (_selectedIds.isEmpty && all.isNotEmpty) {
      for (final h in all.take(all.length >= 2 ? 2 : 1)) {
        _selectedIds.add(h.id);
      }
    }
  }

  Future<void> _openPicker(List<House> all) async {
    PerchHaptics.selectionClick();
    final updated = await showModalBottomSheet<List<String>>(
      context: context,
      isScrollControlled: true,
      barrierColor: const Color(0x80101814),
      builder: (_) => _ComparePickerSheet(
        houses: all,
        initialSelected: List<String>.of(_selectedIds),
      ),
    );
    if (updated != null && mounted) {
      setState(() {
        _selectedIds
          ..clear()
          ..addAll(updated.take(3));
      });
    }
  }

  void _openDetail(House house) {
    Navigator.of(context).push<String>(
      PerchPageRoute<String>(
        builder: (_) => HouseDetailScreen(houseId: house.id),
      ),
    );
  }

  bool _sameCurrency(List<House> houses) {
    final currencies = houses.map((h) => h.currency).toSet();
    return currencies.length == 1;
  }

  @override
  Widget build(BuildContext context) {
    final all = HouseStoreScope.of(context).houses;
    _syncDefaults(all);
    final selected = <House>[
      for (final id in _selectedIds)
        ...all.where((h) => h.id == id),
    ];
    final sameCurrency = _sameCurrency(selected);

    final bestPrice = sameCurrency
        ? bestNumericIndices(
            selected.map((h) => h.price).toList(),
            lowerIsBetter: true,
          )
        : const <int>{};
    final bestRate = sameCurrency
        ? bestNumericIndices(
            selected.map((h) => pricePerSqft(h.price, h.areaSqft)).toList(),
            lowerIsBetter: true,
          )
        : const <int>{};
    final bestBeds = bestNumericIndices(
      selected.map((h) => h.beds).toList(),
      lowerIsBetter: false,
    );
    final bestBaths = bestNumericIndices(
      selected.map((h) => h.baths).toList(),
      lowerIsBetter: false,
    );
    final bestArea = bestNumericIndices(
      selected.map((h) => h.areaSqft).toList(),
      lowerIsBetter: false,
    );
    final bestCarpetRatio = bestNumericIndices(
      selected.map((h) => h.checklist.carpetRatioPercent).toList(),
      lowerIsBetter: false,
    );
    final bestMaintenance = sameCurrency
        ? bestNumericIndices(
            selected.map((h) => h.checklist.monthlyMaintenance).toList(),
            lowerIsBetter: true,
          )
        : const <int>{};
    final bestChecklistScore = bestNumericIndices(
      selected
          .map(
            (h) => h.checklist.answeredCount > 0 ? h.checklist.yesCount : null,
          )
          .toList(),
      lowerIsBetter: false,
    );

    final p = context.palette;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: p.systemBars,
      child: Scaffold(
        backgroundColor: p.cream,
        appBar: AppBar(
          backgroundColor: p.cream,
          title: const Text('Compare homes'),
          actions: [
            if (all.length >= 2)
              Padding(
                padding: const EdgeInsets.only(right: 10),
                child: TextButton.icon(
                  onPressed: () => _openPicker(all),
                  icon: const Icon(Icons.tune_rounded, size: 17),
                  label: Text('Pick (${selected.length}/3)'),
                ),
              ),
          ],
        ),
        body: selected.length < 2
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(28),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.compare_arrows_rounded,
                        size: 46,
                        color: p.muted,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Pick at least 2 homes',
                        style: TextStyle(
                          fontFamily: 'Fraunces',
                          fontSize: 24,
                          fontWeight: FontWeight.w600,
                          color: p.ink,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Save two or more homes to compare price, ₹/sq ft, checklist and specs side by side.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontFamily: 'Manrope',
                          fontSize: 13.5,
                          color: p.muted,
                        ),
                      ),
                      if (all.length >= 2) ...[
                        const SizedBox(height: 16),
                        FilledButton(
                          onPressed: () => _openPicker(all),
                          child: const Text('Choose homes'),
                        ),
                      ],
                    ],
                  ),
                ),
              )
            : ListView(
                physics: const BouncingScrollPhysics(
                  parent: AlwaysScrollableScrollPhysics(),
                ),
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 36),
                children: [
                  FadeSlideIn(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (var i = 0; i < selected.length; i++) ...[
                          if (i > 0) const SizedBox(width: 8),
                          Expanded(
                            child: _HeaderHomeCard(
                              house: selected[i],
                              onTap: () => _openDetail(selected[i]),
                              onRemove: selected.length > 2
                                  ? () {
                                      PerchHaptics.selectionClick();
                                      setState(
                                        () =>
                                            _selectedIds.remove(selected[i].id),
                                      );
                                    }
                                  : null,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  FadeSlideIn(
                    delay: const Duration(milliseconds: 60),
                    child: _CompareGroup(
                      title: 'PRICE & VALUE',
                      children: [
                        _CompareRow(
                          label: 'Asking price',
                          values: [
                            for (final h in selected)
                              h.price != null
                                  ? formatPrice(h.price, h.currency)
                                  : '—',
                          ],
                          subValues: [
                            for (final h in selected)
                              h.price != null
                                  ? formatPriceShort(h.price, h.currency)
                                  : null,
                          ],
                          winners: bestPrice,
                        ),
                        _CompareRow(
                          label: 'Rate / sq ft',
                          values: [
                            for (final h in selected)
                              formatPricePerSqft(
                                    h.price,
                                    h.areaSqft,
                                    h.currency,
                                  ).isNotEmpty
                                  ? formatPricePerSqft(
                                      h.price,
                                      h.areaSqft,
                                      h.currency,
                                    )
                                  : '—',
                          ],
                          winners: bestRate,
                        ),
                        _CompareRow(
                          label: 'Maintenance',
                          values: [
                            for (final h in selected)
                              h.checklist.monthlyMaintenance != null
                                  ? '${formatPrice(h.checklist.monthlyMaintenance, h.currency)}/mo'
                                  : '—',
                          ],
                          winners: bestMaintenance,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  FadeSlideIn(
                    delay: const Duration(milliseconds: 110),
                    child: _CompareGroup(
                      title: 'SPACE & LAYOUT',
                      children: [
                        _CompareRow(
                          label: 'Beds',
                          values: [
                            for (final h in selected)
                              h.beds != null ? formatSpecNumber(h.beds!) : '—',
                          ],
                          winners: bestBeds,
                        ),
                        _CompareRow(
                          label: 'Baths',
                          values: [
                            for (final h in selected)
                              h.baths != null
                                  ? formatSpecNumber(h.baths!)
                                  : '—',
                          ],
                          winners: bestBaths,
                        ),
                        _CompareRow(
                          label: 'Total area',
                          values: [
                            for (final h in selected)
                              h.areaSqft != null
                                  ? formatArea(h.areaSqft)
                                  : '—',
                          ],
                          winners: bestArea,
                        ),
                        _CompareRow(
                          label: 'Carpet ratio',
                          values: [
                            for (final h in selected)
                              h.checklist.carpetRatioPercent != null
                                  ? '${h.checklist.carpetRatioPercent}%'
                                  : '—',
                          ],
                          winners: bestCarpetRatio,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  FadeSlideIn(
                    delay: const Duration(milliseconds: 160),
                    child: _CompareGroup(
                      title: 'CHECKLIST',
                      children: [
                        _CompareRow(
                          label: 'Essentials',
                          values: [
                            for (final h in selected)
                              h.checklist.answeredCount > 0
                                  ? '${h.checklist.yesCount}/${h.checklist.answeredCount} yes'
                                  : '—',
                          ],
                          winners: bestChecklistScore,
                        ),
                        _CompareRow(
                          label: 'Vastu',
                          values: [
                            for (final h in selected)
                              h.checklist.vastu.trim().isNotEmpty
                                  ? h.checklist.vastu.trim()
                                  : '—',
                          ],
                        ),
                        _CompareRow(
                          label: '24×7 water',
                          values: [
                            for (final h in selected)
                              _boolLabel(h.checklist.waterSupply),
                          ],
                        ),
                        _CompareRow(
                          label: 'Power backup',
                          values: [
                            for (final h in selected)
                              _boolLabel(h.checklist.powerBackup),
                          ],
                        ),
                        _CompareRow(
                          label: 'Parking',
                          values: [
                            for (final h in selected)
                              _boolLabel(h.checklist.coveredParking),
                          ],
                        ),
                        _CompareRow(
                          label: 'Lift',
                          values: [
                            for (final h in selected)
                              _boolLabel(h.checklist.lift),
                          ],
                        ),
                        _CompareRow(
                          label: 'Gated',
                          values: [
                            for (final h in selected)
                              _boolLabel(h.checklist.gatedSociety),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  FadeSlideIn(
                    delay: const Duration(milliseconds: 210),
                    child: _CompareGroup(
                      title: 'STATUS & VISIT',
                      children: [
                        _CompareRow(
                          label: 'Stage',
                          values: [for (final h in selected) h.status.label],
                        ),
                        _CompareRow(
                          label: 'Visit',
                          values: [
                            for (final h in selected)
                              h.tourDateTime != null
                                  ? formatTourDateTime(h.tourDateTime!)
                                  : '—',
                          ],
                        ),
                        _CompareRow(
                          label: 'Contact',
                          values: [
                            for (final h in selected)
                              h.contactName.trim().isNotEmpty
                                  ? h.contactName.trim()
                                  : '—',
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  String _boolLabel(bool? value) => switch (value) {
    true => 'Yes',
    false => 'No',
    null => '—',
  };
}

class _HeaderHomeCard extends StatelessWidget {
  const _HeaderHomeCard({
    required this.house,
    required this.onTap,
    this.onRemove,
  });

  final House house;
  final VoidCallback onTap;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return PressableScale(
      pressedScale: 0.96,
      child: Material(
        color: p.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: p.line),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Stack(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: AspectRatio(
                        aspectRatio: 4 / 3,
                        child: HousePhoto(
                          path: house.coverPhoto,
                          cacheWidth: 400,
                          placeholderSeed: house.id.hashCode,
                        ),
                      ),
                    ),
                    if (onRemove != null)
                      Positioned(
                        top: 4,
                        right: 4,
                        child: Material(
                          color: const Color(0xCC1D2822),
                          shape: const CircleBorder(),
                          child: InkWell(
                            onTap: onRemove,
                            customBorder: const CircleBorder(),
                            child: const SizedBox(
                              width: 24,
                              height: 24,
                              child: Icon(
                                Icons.close_rounded,
                                size: 14,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  house.displayTitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Fraunces',
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    height: 1.15,
                    color: p.ink,
                  ),
                ),
                const SizedBox(height: 6),
                StatusPill(status: house.status),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CompareGroup extends StatelessWidget {
  const _CompareGroup({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(6, 0, 6, 7),
          child: Text(
            title,
            style: TextStyle(
              fontFamily: 'Manrope',
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.85,
              color: p.muted,
            ),
          ),
        ),
        Container(
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: p.line),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              for (var i = 0; i < children.length; i++) ...[
                if (i > 0)
                  Divider(height: 1, thickness: 1, color: p.line),
                children[i],
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _CompareRow extends StatelessWidget {
  const _CompareRow({
    required this.label,
    required this.values,
    this.subValues,
    this.winners = const <int>{},
  });

  final String label;
  final List<String> values;
  final List<String?>? subValues;
  final Set<int> winners;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontFamily: 'Manrope',
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: p.muted,
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              for (var i = 0; i < values.length; i++) ...[
                if (i > 0) const SizedBox(width: 6),
                Expanded(
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: winners.contains(i) ? p.pineSoft : p.cream,
                      borderRadius: BorderRadius.circular(10),
                      border: winners.contains(i)
                          ? Border.all(color: p.pine.withValues(alpha: 0.28))
                          : null,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                values[i],
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontFamily: 'Manrope',
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w800,
                                  color: winners.contains(i) ? p.pine : p.ink,
                                ),
                              ),
                            ),
                            if (winners.contains(i))
                              Padding(
                                padding: const EdgeInsets.only(left: 3),
                                child: Icon(
                                  Icons.star_rounded,
                                  size: 13,
                                  color: p.pine,
                                ),
                              ),
                          ],
                        ),
                        if (subValues != null &&
                            subValues![i] != null &&
                            subValues![i]!.isNotEmpty)
                          Text(
                            subValues![i]!,
                            style: TextStyle(
                              fontFamily: 'Manrope',
                              fontSize: 10.5,
                              fontWeight: FontWeight.w600,
                              color: p.muted,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _ComparePickerSheet extends StatefulWidget {
  const _ComparePickerSheet({
    required this.houses,
    required this.initialSelected,
  });

  final List<House> houses;
  final List<String> initialSelected;

  @override
  State<_ComparePickerSheet> createState() => _ComparePickerSheetState();
}

class _ComparePickerSheetState extends State<_ComparePickerSheet> {
  late final List<String> _picked = List<String>.of(widget.initialSelected);

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final maxHeight = MediaQuery.sizeOf(context).height * 0.8;
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxHeight),
      child: Container(
        decoration: BoxDecoration(
          color: p.cream,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          border: p.isDark ? Border(top: BorderSide(color: p.line)) : null,
        ),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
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
                    const SizedBox(height: 16),
                    Text(
                      'Select 2–3 homes',
                      style: TextStyle(
                        fontFamily: 'Fraunces',
                        fontSize: 23,
                        fontWeight: FontWeight.w600,
                        color: p.ink,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${_picked.length} of 3 selected',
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
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                  itemCount: widget.houses.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final house = widget.houses[index];
                    final selected = _picked.contains(house.id);
                    final canAdd = _picked.length < 3;
                    return Material(
                      color: selected ? p.pineSoft : p.surface,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(15),
                        side: BorderSide(
                          color: selected ? p.pine : p.line,
                        ),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: () {
                          PerchHaptics.selectionClick();
                          setState(() {
                            if (selected) {
                              _picked.remove(house.id);
                            } else if (canAdd) {
                              _picked.add(house.id);
                            }
                          });
                        },
                        child: Padding(
                          padding: const EdgeInsets.all(10),
                          child: Row(
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(10),
                                child: SizedBox(
                                  width: 48,
                                  height: 48,
                                  child: HousePhoto(
                                    path: house.coverPhoto,
                                    cacheWidth: 160,
                                    placeholderSeed: house.id.hashCode,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      house.displayTitle,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontFamily: 'Manrope',
                                        fontSize: 14,
                                        fontWeight: FontWeight.w700,
                                        color: p.ink,
                                      ),
                                    ),
                                    if (house.price != null)
                                      Text(
                                        formatPriceShort(
                                          house.price,
                                          house.currency,
                                        ),
                                        style: TextStyle(
                                          fontFamily: 'Manrope',
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: p.muted,
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                              Icon(
                                selected
                                    ? Icons.check_circle_rounded
                                    : Icons.circle_outlined,
                                size: 22,
                                color: selected
                                    ? p.pine
                                    : (canAdd ? p.faint : p.lineStrong),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 14),
                child: FilledButton(
                  onPressed: _picked.length >= 2
                      ? () => Navigator.of(context).pop(_picked)
                      : null,
                  child: Text('Compare ${_picked.length} homes'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
