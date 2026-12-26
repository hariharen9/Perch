import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../data/house_store.dart';
import '../data/perch_settings.dart';
import '../models/house.dart';
import '../theme/perch_theme.dart';
import '../theme/status_style.dart';
import '../utils/formatters.dart';
import '../utils/geo.dart';
import '../utils/haptics.dart';
import '../utils/house_actions.dart';
import '../widgets/house_photo.dart';
import '../widgets/motion.dart';
import '../widgets/perch_snack_bar.dart';
import '../widgets/status_pill.dart';
import 'house_detail_screen.dart';

/// Soft dark-mode color matrix so OpenStreetMap tiles blend naturally into
/// Perch's warm forest-night palette.
const ColorFilter _kDarkMapFilter = ColorFilter.matrix(<double>[
  -0.78, 0, 0, 0, 215,
  0, -0.74, 0, 0, 218,
  0, 0, -0.76, 0, 212,
  0, 0, 0, 1, 0,
]);

const LatLng _kDefaultCenter = LatLng(12.9716, 77.5946); // Bengaluru

class MapScreen extends StatefulWidget {
  const MapScreen({super.key, this.focusHouseId});

  /// Optionally focus and select a specific home on open.
  final String? focusHouseId;

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  final MapController _mapController = MapController();

  String? _selectedHouseId;
  bool _autoPinning = false;
  bool _fittedOnce = false;

  // Tap-to-place state for dropping a house pin or a new commute pin.
  House? _placingHouse;
  ({String label, CommutePinKind kind})? _placingCommutePin;

  bool get _isPlacing => _placingHouse != null || _placingCommutePin != null;

  @override
  void initState() {
    super.initState();
    _selectedHouseId = widget.focusHouseId;
  }

  @override
  void dispose() {
    _mapController.dispose();
    super.dispose();
  }

  void _fitPoints(List<LatLng> points) {
    if (points.isEmpty) return;
    if (points.length == 1) {
      _mapController.move(points.first, 14.0);
      return;
    }
    final bounds = LatLngBounds.fromPoints(points);
    _mapController.fitCamera(
      CameraFit.bounds(
        bounds: bounds,
        padding: const EdgeInsets.fromLTRB(52, 130, 52, 230),
        maxZoom: 15.0,
      ),
    );
  }

  Future<void> _onMapTap(TapPosition tapPosition, LatLng latLng) async {
    final placingHome = _placingHouse;
    final placingAnchor = _placingCommutePin;
    if (placingHome != null) {
      PerchHaptics.medium();
      setState(() {
        _placingHouse = null;
        _selectedHouseId = placingHome.id;
      });
      try {
        await HouseStoreScope.read(context).updateCoordinates(
          placingHome.id,
          latitude: latLng.latitude,
          longitude: latLng.longitude,
        );
        if (!mounted) return;
        showPerchSnackBar(
          context,
          'Pinned ${placingHome.displayTitle} on the map.',
          icon: Icons.location_on_rounded,
          iconColor: const Color(0xFF9CD3B7),
        );
      } catch (_) {
        if (!mounted) return;
        showPerchSnackBar(
          context,
          'Couldn\'t save that pin. Please try again.',
          icon: Icons.error_outline_rounded,
          iconColor: const Color(0xFFF3B18E),
        );
      }
      return;
    }

    if (placingAnchor != null) {
      PerchHaptics.medium();
      final pin = CommutePin(
        id: CommutePin.newId(),
        label: placingAnchor.label,
        kind: placingAnchor.kind,
        latitude: latLng.latitude,
        longitude: latLng.longitude,
      );
      setState(() => _placingCommutePin = null);
      try {
        await SettingsScope.read(context).addCommutePin(pin);
        if (!mounted) return;
        showPerchSnackBar(
          context,
          '${pin.displayLabel} added for commute estimates.',
          icon: pin.kind.icon,
          iconColor: const Color(0xFF9CD3B7),
        );
      } catch (_) {
        if (!mounted) return;
        showPerchSnackBar(
          context,
          'Couldn\'t save that place. Please try again.',
          icon: Icons.error_outline_rounded,
          iconColor: const Color(0xFFF3B18E),
        );
      }
      return;
    }

    if (_selectedHouseId != null) {
      setState(() => _selectedHouseId = null);
    }
  }

  Future<void> _autoPinMissing(List<House> houses) async {
    if (_autoPinning) return;
    final missing = houses
        .where((h) => !h.hasCoordinates && (h.address.trim().isNotEmpty || h.mapsUrl.trim().isNotEmpty))
        .toList();
    if (missing.isEmpty) {
      showPerchSnackBar(
        context,
        'All homes with addresses are already pinned.',
        icon: Icons.check_circle_outline_rounded,
      );
      return;
    }

    setState(() => _autoPinning = true);
    final store = HouseStoreScope.read(context);
    var pinned = 0;
    try {
      for (final house in missing) {
        final fromLink = parseCoordsFromMapsUrl(house.mapsUrl);
        if (fromLink != null) {
          await store.updateCoordinates(
            house.id,
            latitude: fromLink.lat,
            longitude: fromLink.lng,
          );
          pinned++;
          continue;
        }
        if (house.address.trim().isEmpty) continue;
        final matches = await GeocodingService.search(house.address, limit: 1);
        if (matches.isNotEmpty) {
          await store.updateCoordinates(
            house.id,
            latitude: matches.first.latitude,
            longitude: matches.first.longitude,
          );
          pinned++;
        }
      }
      if (!mounted) return;
      showPerchSnackBar(
        context,
        pinned > 0
            ? 'Pinned $pinned ${pluralize(pinned, 'home')} from address.'
            : 'Couldn\'t match addresses automatically. Tap a home to pin manually.',
        icon: pinned > 0
            ? Icons.location_on_rounded
            : Icons.info_outline_rounded,
      );
      if (pinned > 0) {
        final points = store.houses
            .where((h) => h.hasCoordinates)
            .map((h) => LatLng(h.latitude!, h.longitude!))
            .toList();
        if (points.isNotEmpty) _fitPoints(points);
      }
    } finally {
      if (mounted) setState(() => _autoPinning = false);
    }
  }

  Future<void> _openCommuteSheet() async {
    PerchHaptics.selectionClick();
    final action = await showModalBottomSheet<_CommuteSheetResult>(
      context: context,
      isScrollControlled: true,
      barrierColor: const Color(0x80101814),
      builder: (_) => const _CommutePinsSheet(),
    );
    if (action == null || !mounted) return;
    if (action.dropOnMap != null) {
      setState(() {
        _placingHouse = null;
        _placingCommutePin = action.dropOnMap;
        _selectedHouseId = null;
      });
    } else if (action.addedPin != null) {
      final p = action.addedPin!;
      _mapController.move(LatLng(p.latitude, p.longitude), 13.5);
    }
  }

  Future<void> _openUnpinnedSheet(List<House> unpinned) async {
    PerchHaptics.selectionClick();
    final chosen = await showModalBottomSheet<House>(
      context: context,
      isScrollControlled: true,
      barrierColor: const Color(0x80101814),
      builder: (_) => _UnpinnedHousesSheet(houses: unpinned),
    );
    if (chosen == null || !mounted) return;
    setState(() {
      _placingCommutePin = null;
      _placingHouse = chosen;
      _selectedHouseId = null;
    });
  }

  void _openDetail(House house) {
    Navigator.of(context).push<String>(
      PerchPageRoute<String>(
        builder: (_) => HouseDetailScreen(houseId: house.id),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final houses = HouseStoreScope.of(context).houses;
    final commutePins = SettingsScope.of(context).commutePins;

    final pinnedHouses = houses.where((h) => h.hasCoordinates).toList();
    final unpinnedHouses = houses.where((h) => !h.hasCoordinates).toList();

    House? selectedHouse;
    if (_selectedHouseId != null) {
      for (final h in pinnedHouses) {
        if (h.id == _selectedHouseId) {
          selectedHouse = h;
          break;
        }
      }
    }

    final allPoints = <LatLng>[
      for (final h in pinnedHouses) LatLng(h.latitude!, h.longitude!),
      for (final c in commutePins) LatLng(c.latitude, c.longitude),
    ];

    final initialCenter = selectedHouse != null
        ? LatLng(selectedHouse.latitude!, selectedHouse.longitude!)
        : (allPoints.isNotEmpty ? allPoints.first : _kDefaultCenter);

    final tileLayer = TileLayer(
      urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
      userAgentPackageName: 'app.perch.perch',
    );

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: p.systemBars,
      child: Scaffold(
        backgroundColor: p.cream,
        body: Stack(
          children: [
            FlutterMap(
              mapController: _mapController,
              options: MapOptions(
                initialCenter: initialCenter,
                initialZoom: allPoints.length <= 1 ? 13.0 : 11.8,
                onTap: _onMapTap,
                onMapReady: () {
                  if (!_fittedOnce && allPoints.length >= 2) {
                    _fittedOnce = true;
                    _fitPoints(allPoints);
                  }
                },
              ),
              children: [
                if (p.isDark)
                  ColorFiltered(colorFilter: _kDarkMapFilter, child: tileLayer)
                else
                  tileLayer,
                if (selectedHouse != null && commutePins.isNotEmpty)
                  PolylineLayer(
                    polylines: [
                      for (final c in commutePins)
                        Polyline(
                          points: [
                            LatLng(
                              selectedHouse.latitude!,
                              selectedHouse.longitude!,
                            ),
                            LatLng(c.latitude, c.longitude),
                          ],
                          strokeWidth: 2.5,
                          color: p.pine.withValues(alpha: 0.65),
                          pattern: const StrokePattern.dotted(
                            spacingFactor: 2.0,
                          ),
                        ),
                    ],
                  ),
                MarkerLayer(
                  markers: [
                    // Commute anchor pins
                    for (final pin in commutePins)
                      Marker(
                        point: LatLng(pin.latitude, pin.longitude),
                        width: 112,
                        height: 52,
                        alignment: Alignment.topCenter,
                        child: _CommuteAnchorMarker(pin: pin),
                      ),
                    // Shortlisted home pins
                    for (final house in pinnedHouses)
                      Marker(
                        point: LatLng(house.latitude!, house.longitude!),
                        width: 108,
                        height: 50,
                        alignment: Alignment.topCenter,
                        child: _HouseMapMarker(
                          house: house,
                          selected: selectedHouse?.id == house.id,
                          onTap: () {
                            PerchHaptics.selectionClick();
                            setState(() => _selectedHouseId = house.id);
                            _mapController.move(
                              LatLng(house.latitude!, house.longitude!),
                              _mapController.camera.zoom < 13
                                  ? 13.5
                                  : _mapController.camera.zoom,
                            );
                          },
                        ),
                      ),
                  ],
                ),
              ],
            ),
            // Floating top chrome
            SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 10, 14, 0),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        _MapCircleButton(
                          icon: Icons.arrow_back_rounded,
                          tooltip: 'Back',
                          onTap: () => Navigator.of(context).maybePop(),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              color: p.surface.withValues(alpha: 0.94),
                              borderRadius: BorderRadius.circular(100),
                              border: Border.all(color: p.line),
                              boxShadow: p.cardShadow,
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.map_outlined,
                                  size: 16,
                                  color: p.pine,
                                ),
                                const SizedBox(width: 7),
                                Expanded(
                                  child: Text(
                                    '${pinnedHouses.length}/${houses.length} pinned',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontFamily: 'Manrope',
                                      fontSize: 13,
                                      fontWeight: FontWeight.w800,
                                      color: p.ink,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        _MapPillButton(
                          icon: Icons.commute_rounded,
                          label: commutePins.isEmpty
                              ? 'Pins'
                              : '${commutePins.length}',
                          onTap: _openCommuteSheet,
                        ),
                        if (allPoints.length >= 2) ...[
                          const SizedBox(width: 6),
                          _MapCircleButton(
                            icon: Icons.center_focus_strong_rounded,
                            tooltip: 'Fit all pins',
                            onTap: () {
                              PerchHaptics.selectionClick();
                              _fitPoints(allPoints);
                            },
                          ),
                        ],
                      ],
                    ),
                    if (_isPlacing) ...[
                      const SizedBox(height: 10),
                      FadeSlideIn(
                        offsetY: -8,
                        duration: const Duration(milliseconds: 220),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: p.primaryFill,
                            borderRadius: BorderRadius.circular(16),
                            boxShadow: p.cardShadow,
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.touch_app_outlined,
                                size: 18,
                                color: Colors.white,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  _placingHouse != null
                                      ? 'Tap the map to pin ${_placingHouse!.displayTitle}'
                                      : 'Tap the map to place ${_placingCommutePin!.label}',
                                  maxLines: 2,
                                  style: const TextStyle(
                                    fontFamily: 'Manrope',
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                              TextButton(
                                onPressed: () => setState(() {
                                  _placingHouse = null;
                                  _placingCommutePin = null;
                                }),
                                style: TextButton.styleFrom(
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 4,
                                  ),
                                  minimumSize: Size.zero,
                                  tapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                ),
                                child: const Text('Cancel'),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ] else if (unpinnedHouses.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            _MiniActionChip(
                              icon: _autoPinning
                                  ? null
                                  : Icons.my_location_rounded,
                              busy: _autoPinning,
                              label: _autoPinning
                                  ? 'Pinning…'
                                  : 'Auto-pin (${unpinnedHouses.length})',
                              onTap: _autoPinning
                                  ? null
                                  : () => _autoPinMissing(houses),
                            ),
                            _MiniActionChip(
                              icon: Icons.add_location_alt_outlined,
                              label: 'Place manually',
                              onTap: () => _openUnpinnedSheet(unpinnedHouses),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            // Floating bottom preview card for the selected home
            Positioned(
              left: 14,
              right: 14,
              bottom: 14,
              child: SafeArea(
                top: false,
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 240),
                  switchInCurve: Curves.easeOutCubic,
                  switchOutCurve: Curves.easeInCubic,
                  transitionBuilder: (child, animation) => SlideTransition(
                    position: Tween<Offset>(
                      begin: const Offset(0, 0.25),
                      end: Offset.zero,
                    ).animate(animation),
                    child: FadeTransition(opacity: animation, child: child),
                  ),
                  child: selectedHouse != null
                      ? _MapHousePreviewCard(
                          key: ValueKey<String>(selectedHouse.id),
                          house: selectedHouse,
                          commutePins: commutePins,
                          onOpenDetail: () => _openDetail(selectedHouse!),
                          onOpenMaps: () =>
                              HouseActions.openMaps(context, selectedHouse!),
                          onClose: () =>
                              setState(() => _selectedHouseId = null),
                        )
                      : const SizedBox.shrink(),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HouseMapMarker extends StatelessWidget {
  const _HouseMapMarker({
    required this.house,
    required this.selected,
    required this.onTap,
  });

  final House house;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final statusColor = house.status.colorFor(p.isDark);
    final label = house.price != null
        ? formatPriceShort(house.price, house.currency)
        : house.displayTitle.split(' ').first;

    return GestureDetector(
      onTap: onTap,
      child: AnimatedScale(
        scale: selected ? 1.12 : 1.0,
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOutBack,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
              decoration: BoxDecoration(
                color: selected ? statusColor : p.surface,
                borderRadius: BorderRadius.circular(100),
                border: Border.all(
                  color: statusColor,
                  width: selected ? 2 : 1.6,
                ),
                boxShadow: const <BoxShadow>[
                  BoxShadow(
                    color: Color(0x330A140F),
                    blurRadius: 10,
                    offset: Offset(0, 4),
                  ),
                ],
              ),
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: 'Manrope',
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: selected
                      ? (p.isDark ? const Color(0xFF0E1612) : Colors.white)
                      : p.ink,
                ),
              ),
            ),
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                color: statusColor,
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 1.5),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CommuteAnchorMarker extends StatelessWidget {
  const _CommuteAnchorMarker({required this.pin});

  final CommutePin pin;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
          decoration: BoxDecoration(
            color: p.terracottaDeep,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: Colors.white, width: 1.5),
            boxShadow: const <BoxShadow>[
              BoxShadow(
                color: Color(0x330A140F),
                blurRadius: 10,
                offset: Offset(0, 4),
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(pin.kind.icon, size: 12, color: Colors.white),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  pin.displayLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: 'Manrope',
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _MapHousePreviewCard extends StatelessWidget {
  const _MapHousePreviewCard({
    super.key,
    required this.house,
    required this.commutePins,
    required this.onOpenDetail,
    required this.onOpenMaps,
    required this.onClose,
  });

  final House house;
  final List<CommutePin> commutePins;
  final VoidCallback onOpenDetail;
  final VoidCallback onOpenMaps;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: p.line),
        boxShadow: p.cardShadow,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: SizedBox(
                  width: 68,
                  height: 68,
                  child: HousePhoto(
                    path: house.coverPhoto,
                    cacheWidth: 240,
                    placeholderSeed: house.id.hashCode,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        StatusPill(status: house.status),
                        const Spacer(),
                        InkWell(
                          onTap: onClose,
                          customBorder: const CircleBorder(),
                          child: Padding(
                            padding: const EdgeInsets.all(4),
                            child: Icon(
                              Icons.close_rounded,
                              size: 18,
                              color: p.muted,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      house.displayTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'Fraunces',
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                        color: p.ink,
                      ),
                    ),
                    if (house.price != null)
                      Text(
                        formatPriceMeta(
                          house.price,
                          house.areaSqft,
                          house.currency,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'Manrope',
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: p.pine,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
          if (commutePins.isNotEmpty && house.hasCoordinates) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final pin in commutePins)
                  Builder(
                    builder: (context) {
                      final km = haversineKm(
                        house.latitude!,
                        house.longitude!,
                        pin.latitude,
                        pin.longitude,
                      );
                      return Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: p.cream,
                          borderRadius: BorderRadius.circular(100),
                          border: Border.all(color: p.line),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              pin.kind.icon,
                              size: 13,
                              color: p.terracottaDeep,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              '${pin.displayLabel}: ${formatDistanceKm(km)} · ${estimateCommuteLabel(km)}',
                              style: TextStyle(
                                fontFamily: 'Manrope',
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: p.ink,
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
              ],
            ),
          ],
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: FilledButton(
                  onPressed: onOpenDetail,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(44),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                  ),
                  child: const Text('View details'),
                ),
              ),
              const SizedBox(width: 8),
              OutlinedButton.icon(
                onPressed: onOpenMaps,
                icon: const Icon(Icons.directions_outlined, size: 17),
                label: const Text('Maps'),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 44),
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MapCircleButton extends StatelessWidget {
  const _MapCircleButton({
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
      child: Material(
        color: p.surface.withValues(alpha: 0.94),
        shape: CircleBorder(side: BorderSide(color: p.line)),
        elevation: 2,
        shadowColor: const Color(0x280A140F),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          customBorder: const CircleBorder(),
          child: SizedBox(
            width: 40,
            height: 40,
            child: Icon(icon, size: 19, color: p.ink),
          ),
        ),
      ),
    );
  }
}

class _MapPillButton extends StatelessWidget {
  const _MapPillButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Material(
      color: p.surface.withValues(alpha: 0.94),
      shape: StadiumBorder(side: BorderSide(color: p.line)),
      elevation: 2,
      shadowColor: const Color(0x280A140F),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 17, color: p.terracottaDeep),
              const SizedBox(width: 5),
              Text(
                label,
                style: TextStyle(
                  fontFamily: 'Manrope',
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                  color: p.ink,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MiniActionChip extends StatelessWidget {
  const _MiniActionChip({
    this.icon,
    required this.label,
    required this.onTap,
    this.busy = false,
  });

  final IconData? icon;
  final String label;
  final VoidCallback? onTap;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Material(
      color: p.surface.withValues(alpha: 0.94),
      shape: StadiumBorder(side: BorderSide(color: p.line)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (busy)
                SizedBox(
                  width: 13,
                  height: 13,
                  child: CircularProgressIndicator(
                    strokeWidth: 1.8,
                    color: p.pine,
                  ),
                )
              else if (icon != null)
                Icon(icon, size: 14, color: p.pine),
              const SizedBox(width: 5),
              Text(
                label,
                style: TextStyle(
                  fontFamily: 'Manrope',
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: p.ink,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Commute pins & unpinned sheets
// -----------------------------------------------------------------------------

class _CommuteSheetResult {
  const _CommuteSheetResult({this.dropOnMap, this.addedPin});

  final ({String label, CommutePinKind kind})? dropOnMap;
  final CommutePin? addedPin;
}

class _CommutePinsSheet extends StatefulWidget {
  const _CommutePinsSheet();

  @override
  State<_CommutePinsSheet> createState() => _CommutePinsSheetState();
}

class _CommutePinsSheetState extends State<_CommutePinsSheet> {
  final TextEditingController _labelController = TextEditingController();
  final TextEditingController _searchController = TextEditingController();
  CommutePinKind _kind = CommutePinKind.office;
  bool _searching = false;
  List<GeocodedPlace> _results = const <GeocodedPlace>[];

  @override
  void dispose() {
    _labelController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    final query = _searchController.text.trim();
    if (query.length < 3) return;
    FocusScope.of(context).unfocus();
    setState(() => _searching = true);
    final hits = await GeocodingService.search(query);
    if (!mounted) return;
    setState(() {
      _searching = false;
      _results = hits;
    });
  }

  Future<void> _addFromPlace(GeocodedPlace place) async {
    final label = _labelController.text.trim().isNotEmpty
        ? _labelController.text.trim()
        : _kind.label;
    final pin = CommutePin(
      id: CommutePin.newId(),
      label: label,
      kind: _kind,
      latitude: place.latitude,
      longitude: place.longitude,
    );
    await SettingsScope.read(context).addCommutePin(pin);
    if (!mounted) return;
    Navigator.of(context).pop(_CommuteSheetResult(addedPin: pin));
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final pins = SettingsScope.of(context).commutePins;
    final viewInsets = MediaQuery.viewInsetsOf(context).bottom;

    return Padding(
      padding: EdgeInsets.only(bottom: viewInsets),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.85,
        ),
        child: Container(
          decoration: BoxDecoration(
            color: p.cream,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
            border: p.isDark ? Border(top: BorderSide(color: p.line)) : null,
          ),
          child: SafeArea(
            top: false,
            child: SingleChildScrollView(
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
                  const SizedBox(height: 16),
                  Text(
                    'Commute pins',
                    style: TextStyle(
                      fontFamily: 'Fraunces',
                      fontSize: 24,
                      fontWeight: FontWeight.w600,
                      color: p.ink,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Add your office, school, or parents\' house once to see distance & commute estimates for every home.',
                    style: TextStyle(
                      fontFamily: 'Manrope',
                      fontSize: 12.5,
                      color: p.muted,
                    ),
                  ),
                  if (pins.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    for (final pin in pins)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 7),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: p.surface,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: p.line),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                pin.kind.icon,
                                size: 18,
                                color: p.terracottaDeep,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  pin.displayLabel,
                                  style: TextStyle(
                                    fontFamily: 'Manrope',
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w700,
                                    color: p.ink,
                                  ),
                                ),
                              ),
                              IconButton(
                                onPressed: () => SettingsScope.read(
                                  context,
                                ).removeCommutePin(pin.id),
                                icon: Icon(
                                  Icons.delete_outline_rounded,
                                  size: 19,
                                  color: p.danger,
                                ),
                                tooltip: 'Remove pin',
                                visualDensity: VisualDensity.compact,
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final kind in CommutePinKind.values)
                        Material(
                          color: _kind == kind ? p.primaryFill : p.surface,
                          shape: StadiumBorder(
                            side: BorderSide(
                              color: _kind == kind ? p.primaryFill : p.line,
                            ),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: InkWell(
                            onTap: () {
                              PerchHaptics.selectionClick();
                              setState(() => _kind = kind);
                            },
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 7,
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    kind.icon,
                                    size: 14,
                                    color: _kind == kind
                                        ? p.primaryText
                                        : p.muted,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    kind.label,
                                    style: TextStyle(
                                      fontFamily: 'Manrope',
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: _kind == kind
                                          ? p.primaryText
                                          : p.ink,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _labelController,
                    textCapitalization: TextCapitalization.words,
                    decoration: InputDecoration(
                      labelText: 'Label (optional)',
                      hintText: _kind.label,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _searchController,
                          textInputAction: TextInputAction.search,
                          onSubmitted: (_) => _search(),
                          decoration: const InputDecoration(
                            labelText: 'Search address / area',
                            hintText: 'e.g. Manyata Tech Park, Bengaluru',
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton(
                        onPressed: _searching ? null : _search,
                        icon: _searching
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.search_rounded),
                        style: IconButton.styleFrom(
                          backgroundColor: p.primaryFill,
                          foregroundColor: p.primaryText,
                          fixedSize: const Size(52, 52),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(15),
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (_results.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    for (final place in _results)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Material(
                          color: p.surface,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(13),
                            side: BorderSide(color: p.line),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: InkWell(
                            onTap: () => _addFromPlace(place),
                            child: Padding(
                              padding: const EdgeInsets.all(11),
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.location_on_outlined,
                                    size: 17,
                                    color: p.pine,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      place.displayName,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontFamily: 'Manrope',
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w600,
                                        color: p.ink,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: () {
                      final label = _labelController.text.trim().isNotEmpty
                          ? _labelController.text.trim()
                          : _kind.label;
                      Navigator.of(context).pop(
                        _CommuteSheetResult(
                          dropOnMap: (label: label, kind: _kind),
                        ),
                      );
                    },
                    icon: const Icon(Icons.touch_app_outlined, size: 18),
                    label: const Text('Or tap on map to drop pin'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _UnpinnedHousesSheet extends StatelessWidget {
  const _UnpinnedHousesSheet({required this.houses});

  final List<House> houses;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      decoration: BoxDecoration(
        color: p.cream,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        border: p.isDark ? Border(top: BorderSide(color: p.line)) : null,
      ),
      child: SafeArea(
        top: false,
        child: Padding(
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
              const SizedBox(height: 16),
              Text(
                'Pin a home on the map',
                style: TextStyle(
                  fontFamily: 'Fraunces',
                  fontSize: 23,
                  fontWeight: FontWeight.w600,
                  color: p.ink,
                ),
              ),
              const SizedBox(height: 12),
              for (final h in houses)
                Padding(
                  padding: const EdgeInsets.only(bottom: 7),
                  child: Material(
                    color: p.surface,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                      side: BorderSide(color: p.line),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: () => Navigator.of(context).pop(h),
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Row(
                          children: [
                            Icon(
                              Icons.add_location_alt_outlined,
                              size: 19,
                              color: p.pine,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    h.displayTitle,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontFamily: 'Manrope',
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w700,
                                      color: p.ink,
                                    ),
                                  ),
                                  if (h.address.trim().isNotEmpty)
                                    Text(
                                      h.address.trim(),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontFamily: 'Manrope',
                                        fontSize: 11.5,
                                        color: p.muted,
                                      ),
                                    ),
                                ],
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
        ),
      ),
    );
  }
}
