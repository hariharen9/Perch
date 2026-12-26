import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/house_store.dart';
import '../data/perch_settings.dart';
import '../models/house.dart';
import '../services/reminder_service.dart';
import '../theme/perch_theme.dart';
import '../theme/status_style.dart';
import '../utils/formatters.dart';
import '../utils/geo.dart';
import '../utils/house_actions.dart';
import '../utils/links.dart';
import '../widgets/dialogs.dart';
import '../widgets/house_photo.dart';
import '../widgets/motion.dart';
import '../widgets/perch_snack_bar.dart';
import '../widgets/status_pill.dart';
import '../widgets/status_tracker.dart';
import '../widgets/tour_schedule_sheet.dart';
import 'house_form_screen.dart';
import 'map_screen.dart';
import 'photo_viewer_screen.dart';

class HouseDetailScreen extends StatefulWidget {
  const HouseDetailScreen({super.key, required this.houseId});

  final String houseId;

  @override
  State<HouseDetailScreen> createState() => _HouseDetailScreenState();
}

class _HouseDetailScreenState extends State<HouseDetailScreen> {
  static const double _expandedHeight = 356;
  static const double _toolbarHeight = 64;

  final ScrollController _scrollController = ScrollController();

  bool _isCollapsed = false;
  bool _statusBusy = false;
  bool _editing = false;
  int _photoIndex = 0;
  int _galleryEpoch = 0;
  double _collapseAt = _expandedHeight - _toolbarHeight - 40;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollController
      ..removeListener(_onScroll)
      ..dispose();
    super.dispose();
  }

  void _onScroll() {
    final collapsed = _scrollController.offset > _collapseAt;
    if (collapsed != _isCollapsed && mounted) {
      setState(() => _isCollapsed = collapsed);
    }
  }

  Future<void> _changeStatus(House house, HouseStatus status) async {
    if (_statusBusy || house.status == status) return;
    HapticFeedback.selectionClick();
    setState(() => _statusBusy = true);
    final store = HouseStoreScope.read(context);
    try {
      await store.updateStatus(house.id, status);
      if (!mounted) return;
      showPerchSnackBar(
        context,
        status == HouseStatus.passed
            ? 'Marked as passed. Tap any stage to reopen.'
            : 'Moved to ${status.label}.',
        icon: status.icon,
        iconColor: const Color(0xFF9CD3B7),
      );
    } catch (_) {
      if (!mounted) return;
      showPerchSnackBar(
        context,
        'Couldn\'t update the status. Please try again.',
        icon: Icons.error_outline_rounded,
        iconColor: const Color(0xFFF3B18E),
      );
    } finally {
      if (mounted) setState(() => _statusBusy = false);
    }
  }

  Future<void> _pickStatusFromSheet(House house) async {
    FocusScope.of(context).unfocus();
    final picked = await showModalBottomSheet<HouseStatus>(
      context: context,
      isScrollControlled: true,
      barrierColor: const Color(0x80101814),
      builder: (_) => _StatusSheet(selected: house.status),
    );
    if (picked != null && mounted) {
      final latest = HouseStoreScope.read(context).houseById(house.id) ?? house;
      await _changeStatus(latest, picked);
    }
  }

  Future<void> _scheduleVisit(House house) async {
    FocusScope.of(context).unfocus();
    final result = await showTourScheduleSheet(
      context,
      houseTitle: house.displayTitle,
      initialDateTime: house.tourDateTime,
      initialReminderMinutes: house.tourReminderMinutesBefore,
    );
    if (result == null || !mounted) return;
    final store = HouseStoreScope.read(context);
    if (result.tourDateTime != null && result.reminderMinutesBefore != null) {
      await store.reminders.requestPermission();
    }
    try {
      await store.updateTour(
        house.id,
        tourDateTime: result.tourDateTime,
        reminderMinutesBefore: result.reminderMinutesBefore,
        markTourBooked: true,
      );
      if (!mounted) return;
      showPerchSnackBar(
        context,
        result.tourDateTime == null
            ? 'Visit schedule cleared.'
            : 'Visit set for ${formatTourDateTime(result.tourDateTime!)}.',
        icon: Icons.event_available_rounded,
        iconColor: const Color(0xFF9CD3B7),
      );
    } catch (_) {
      if (!mounted) return;
      showPerchSnackBar(
        context,
        'Couldn\'t save the visit time. Please try again.',
        icon: Icons.error_outline_rounded,
        iconColor: const Color(0xFFF3B18E),
      );
    }
  }

  Future<void> _editHouse(House house) async {
    if (_editing) return;
    _editing = true;
    FocusScope.of(context).unfocus();
    final result = await Navigator.of(context).push<HouseFormResult>(
      PerchPageRoute<HouseFormResult>(
        builder: (_) => HouseFormScreen(house: house),
      ),
    );
    _editing = false;
    if (!mounted || result == null) return;
    setState(() {
      _galleryEpoch++;
      _photoIndex = 0;
    });
    showPerchSnackBar(
      context,
      'Changes saved.',
      icon: Icons.check_circle_outline_rounded,
      iconColor: const Color(0xFF9CD3B7),
    );
  }

  Future<void> _deleteHouse(House house) async {
    final confirmed = await confirmDeleteHouse(context, house);
    if (!confirmed || !mounted) return;
    final store = HouseStoreScope.read(context);
    try {
      await store.deleteHouse(house.id);
      if (!mounted) return;
      // Hand the title back so the list can name the home in its confirmation.
      Navigator.of(context).pop(house.displayTitle);
    } catch (_) {
      if (!mounted) return;
      showPerchSnackBar(
        context,
        'Couldn\'t delete this home. Please try again.',
        icon: Icons.error_outline_rounded,
        iconColor: const Color(0xFFF3B18E),
      );
    }
  }

  void _openPhotoViewer(House house, int index) {
    FocusScope.of(context).unfocus();
    Navigator.of(context).push<void>(
      PageRouteBuilder<void>(
        pageBuilder: (_, _, _) => PhotoViewerScreen(
          photos: List<String>.of(house.photos),
          initialIndex: index,
        ),
        transitionDuration: const Duration(milliseconds: 220),
        reverseTransitionDuration: const Duration(milliseconds: 180),
        transitionsBuilder: (_, animation, _, child) {
          return FadeTransition(opacity: animation, child: child);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = HouseStoreScope.of(context);
    final house = store.houseById(widget.houseId);
    if (house == null) {
      return Scaffold(
        backgroundColor: context.palette.cream,
        body: SizedBox.expand(),
      );
    }

    final topInset = MediaQuery.paddingOf(context).top;
    _collapseAt = _expandedHeight - _toolbarHeight - topInset - 10;

    final photoCount = house.photos.length;
    final photoIndex = photoCount == 0
        ? 0
        : _photoIndex.clamp(0, photoCount - 1);
    final mapsUrl = resolveMapsUrl(house.mapsUrl, house.address);
    final listingUrl = house.listingUrl.trim();
    final hasQuickLinks = mapsUrl.isNotEmpty || listingUrl.isNotEmpty;

    final isDark = context.isDarkMode;
    final lightStatusNav = SystemUiOverlayStyle.light.copyWith(
      statusBarColor: Colors.transparent,
      systemNavigationBarColor: context.palette.cream,
      systemNavigationBarDividerColor: context.palette.cream,
      systemNavigationBarIconBrightness: isDark
          ? Brightness.light
          : Brightness.dark,
      systemNavigationBarContrastEnforced: false,
    );

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: lightStatusNav,
      child: Scaffold(
        backgroundColor: context.palette.cream,
        body: CustomScrollView(
          controller: _scrollController,
          physics: const BouncingScrollPhysics(
            parent: AlwaysScrollableScrollPhysics(),
          ),
          slivers: [
            SliverAppBar(
              pinned: true,
              stretch: true,
              expandedHeight: _expandedHeight,
              toolbarHeight: _toolbarHeight,
              backgroundColor: isDark
                  ? const Color(0xFF142B22)
                  : context.palette.pine,
              surfaceTintColor: Colors.transparent,
              shadowColor: Colors.transparent,
              elevation: 0,
              scrolledUnderElevation: 0,
              leadingWidth: 64,
              leading: Center(
                child: _OverlayButton(
                  icon: Icons.arrow_back_rounded,
                  tooltip: 'Back',
                  onTap: () => Navigator.of(context).maybePop(),
                ),
              ),
              automaticallyImplyLeading: false,
              title: AnimatedOpacity(
                opacity: _isCollapsed ? 1 : 0,
                duration: const Duration(milliseconds: 170),
                curve: Curves.easeOut,
                child: Text(
                  house.displayTitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: 'Manrope',
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.1,
                    color: Color(0xFFFFFCF6),
                    shadows: <Shadow>[
                      Shadow(
                        color: Color(0x66000000),
                        blurRadius: 8,
                        offset: Offset(0, 1),
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                _OverlayButton(
                  key: const ValueKey<String>('detail_edit'),
                  icon: Icons.edit_outlined,
                  tooltip: 'Edit home',
                  onTap: () => _editHouse(house),
                ),
                const SizedBox(width: 8),
                _OverlayButton(
                  key: const ValueKey<String>('detail_delete'),
                  icon: Icons.delete_outline_rounded,
                  tooltip: 'Delete home',
                  onTap: () => _deleteHouse(house),
                ),
                const SizedBox(width: 16),
              ],
              flexibleSpace: FlexibleSpaceBar(
                collapseMode: CollapseMode.parallax,
                stretchModes: const <StretchMode>[StretchMode.zoomBackground],
                background: _Gallery(
                  house: house,
                  photoIndex: photoIndex,
                  epoch: _galleryEpoch,
                  onPageChanged: (index) {
                    if (index != _photoIndex && mounted) {
                      setState(() => _photoIndex = index);
                    }
                  },
                  onOpenPhoto: (index) => _openPhotoViewer(house, index),
                ),
              ),
              bottom: PreferredSize(
                preferredSize: Size.fromHeight(24),
                child: SizedBox(
                  height: 24,
                  width: double.infinity,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: context.palette.cream,
                      borderRadius: BorderRadius.vertical(
                        top: Radius.circular(28),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: Container(
                color: context.palette.cream,
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
                child: FadeSlideIn(
                  offsetY: 16,
                  duration: const Duration(milliseconds: 380),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          StatusPill(status: house.status, showIcon: true),
                          const Spacer(),
                          Text(
                            'Updated ${relativeDay(house.updatedAt)}',
                            style: TextStyle(
                              fontFamily: 'Manrope',
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              height: 1.2,
                              color: context.palette.faint,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 15),
                      if (house.price != null) ...[
                        Text(
                          formatPrice(house.price, house.currency),
                          style: TextStyle(
                            fontFamily: 'Fraunces',
                            fontSize: 33,
                            fontWeight: FontWeight.w700,
                            height: 1.05,
                            letterSpacing: -0.6,
                            color: context.palette.pine,
                          ),
                        ),
                        if (formatPriceMeta(
                          house.price,
                          house.areaSqft,
                          house.currency,
                        ).isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              if (house.price! >= 1000)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 9,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: context.palette.pineSoft,
                                    borderRadius: BorderRadius.circular(100),
                                  ),
                                  child: Text(
                                    formatPriceShort(
                                      house.price,
                                      house.currency,
                                    ),
                                    style: TextStyle(
                                      fontFamily: 'Manrope',
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w800,
                                      height: 1.15,
                                      color: context.palette.pine,
                                    ),
                                  ),
                                ),
                              if (formatPricePerSqft(
                                house.price,
                                house.areaSqft,
                                house.currency,
                              ).isNotEmpty)
                                Text(
                                  formatPricePerSqft(
                                    house.price,
                                    house.areaSqft,
                                    house.currency,
                                  ),
                                  style: TextStyle(
                                    fontFamily: 'Manrope',
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    height: 1.2,
                                    color: context.palette.muted,
                                  ),
                                ),
                            ],
                          ),
                        ],
                        const SizedBox(height: 9),
                      ],
                      Text(
                        house.displayTitle,
                        style: TextStyle(
                          fontFamily: 'Fraunces',
                          fontSize: house.price != null ? 29 : 32,
                          fontWeight: FontWeight.w600,
                          height: 1.08,
                          letterSpacing: -0.6,
                          color: context.palette.ink,
                        ),
                      ),
                      if (house.address.trim().isNotEmpty) ...[
                        const SizedBox(height: 9),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Padding(
                              padding: EdgeInsets.only(top: 2),
                              child: Icon(
                                Icons.location_on_outlined,
                                size: 17,
                                color: context.palette.faint,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Padding(
                                padding: const EdgeInsets.only(top: 1),
                                child: Text(
                                  house.address.trim(),
                                  style: TextStyle(
                                    fontFamily: 'Manrope',
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w500,
                                    height: 1.45,
                                    color: context.palette.muted,
                                  ),
                                ),
                              ),
                            ),
                            _SmallIconButton(
                              icon: Icons.copy_rounded,
                              tooltip: 'Copy address',
                              onTap: () => HouseActions.copyAddress(
                                context,
                                house.address,
                              ),
                            ),
                          ],
                        ),
                      ],
                      const SizedBox(height: 18),
                      if (hasQuickLinks) ...[
                        Row(
                          children: [
                            if (mapsUrl.isNotEmpty)
                              Expanded(
                                child: _ActionButton(
                                  icon: Icons.map_outlined,
                                  label: 'Open in Maps',
                                  primary: true,
                                  onTap: () =>
                                      HouseActions.openMaps(context, house),
                                ),
                              ),
                            if (mapsUrl.isNotEmpty && listingUrl.isNotEmpty)
                              const SizedBox(width: 10),
                            if (listingUrl.isNotEmpty)
                              Expanded(
                                child: _ActionButton(
                                  icon: Icons.open_in_new_rounded,
                                  label: 'View listing',
                                  primary: false,
                                  onTap: () =>
                                      HouseActions.openListing(context, house),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 14),
                      ],
                      _ProgressCard(
                        house: house,
                        enabled: !_statusBusy,
                        onChangeStatus: (status) =>
                            _changeStatus(house, status),
                        onOpenStatusSheet: () => _pickStatusFromSheet(house),
                      ),
                      if (house.status == HouseStatus.tourBooked ||
                          house.tourDateTime != null) ...[
                        const SizedBox(height: 12),
                        _VisitCard(
                          house: house,
                          onTap: () => _scheduleVisit(house),
                        ),
                      ],
                      if (house.hasSpecs) ...[
                        const SizedBox(height: 14),
                        _SpecsCard(house: house),
                      ],
                      const SizedBox(height: 14),
                      _CommuteCard(
                        house: house,
                        onOpenMap: () {
                          Navigator.of(context).push<void>(
                            PerchPageRoute<void>(
                              builder: (_) => MapScreen(focusHouseId: house.id),
                            ),
                          );
                        },
                      ),
                      const SizedBox(height: 24),
                      _ChecklistCard(
                        house: house,
                        onEdit: () => _editHouse(house),
                      ),
                      if (house.hasContact) ...[
                        const SizedBox(height: 24),
                        const _SectionTitle('Your contact'),
                        const SizedBox(height: 10),
                        _ContactCard(house: house),
                      ],
                      if (house.notes.trim().isNotEmpty) ...[
                        const SizedBox(height: 24),
                        const _SectionTitle('Your notes'),
                        const SizedBox(height: 10),
                        _NotesCard(notes: house.notes.trim()),
                      ],
                      const SizedBox(height: 24),
                    _MetaFooter(house: house),
                    const SizedBox(height: 26),
                  ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Gallery & overlaid controls
// -----------------------------------------------------------------------------

class _Gallery extends StatelessWidget {
  const _Gallery({
    required this.house,
    required this.photoIndex,
    required this.epoch,
    required this.onPageChanged,
    required this.onOpenPhoto,
  });

  final House house;
  final int photoIndex;
  final int epoch;
  final ValueChanged<int> onPageChanged;
  final ValueChanged<int> onOpenPhoto;

  @override
  Widget build(BuildContext context) {
    final photos = house.photos;
    final seed = house.id.hashCode ^ house.displayTitle.hashCode;
    final dpr = MediaQuery.devicePixelRatioOf(context);

    Widget body;
    if (photos.isEmpty) {
      body = HousePlaceholder(seed: seed, dark: true, showLabel: true);
    } else {
      body = PageView.builder(
        key: ValueKey<String>('gallery-$epoch-${photos.join('|').hashCode}'),
        itemCount: photos.length,
        onPageChanged: onPageChanged,
        itemBuilder: (context, index) {
          final photo = HousePhoto(
            path: photos[index],
            cacheWidth: (MediaQuery.sizeOf(context).width * dpr)
                .clamp(600, 1800)
                .round(),
            placeholderSeed: seed,
            darkPlaceholder: true,
            semanticLabel:
                'Photo ${index + 1} of ${photos.length} of ${house.displayTitle}',
          );
          final tappable = GestureDetector(
            onTap: () => onOpenPhoto(index),
            child: photo,
          );
          final shouldWrapHero = index == 0 && photoIndex == 0;
          if (shouldWrapHero) {
            return Hero(tag: 'house-photo-${house.id}', child: tappable);
          }
          return tappable;
        },
      );
    }

    return Stack(
      fit: StackFit.expand,
      children: [
        body,
        // Top scrim keeps the toolbar and collapsed title legible on any photo.
        IgnorePointer(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: const Alignment(0, 0.48),
                colors: <Color>[
                  Colors.black.withValues(alpha: 0.52),
                  Colors.black.withValues(alpha: 0.20),
                  Colors.transparent,
                ],
                stops: const <double>[0.0, 0.55, 1.0],
              ),
            ),
          ),
        ),
        // Bottom scrim supports the dots and blends into the content sheet.
        IgnorePointer(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.bottomCenter,
                end: const Alignment(0, 0.68),
                colors: <Color>[
                  Colors.black.withValues(alpha: 0.42),
                  Colors.transparent,
                ],
              ),
            ),
          ),
        ),
        if (photos.length > 1) ...[
          Positioned(
            left: 0,
            right: 0,
            bottom: 42,
            child: IgnorePointer(
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0x59101814),
                    borderRadius: BorderRadius.circular(100),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (var i = 0; i < photos.length; i++)
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 220),
                          curve: Curves.easeOut,
                          width: i == photoIndex ? 17 : 6,
                          height: 6,
                          margin: const EdgeInsets.symmetric(horizontal: 2),
                          decoration: BoxDecoration(
                            color: i == photoIndex
                                ? Colors.white
                                : Colors.white.withValues(alpha: 0.55),
                            borderRadius: BorderRadius.circular(100),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            right: 16,
            bottom: 43,
            child: IgnorePointer(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                decoration: BoxDecoration(
                  color: const Color(0x66101814),
                  borderRadius: BorderRadius.circular(100),
                ),
                child: Text(
                  '${photoIndex + 1} / ${photos.length}',
                  style: const TextStyle(
                    fontFamily: 'Manrope',
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    height: 1.2,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _OverlayButton extends StatelessWidget {
  const _OverlayButton({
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
      child: Material(
        color: const Color(0x59101814),
        shape: CircleBorder(
          side: BorderSide(color: Colors.white.withValues(alpha: 0.2)),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          customBorder: const CircleBorder(),
          child: SizedBox(
            width: 42,
            height: 42,
            child: Icon(icon, size: 21, color: const Color(0xFFFFFCF6)),
          ),
        ),
      ),
    );
  }
}

class _SmallIconButton extends StatelessWidget {
  const _SmallIconButton({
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
      child: Material(
        color: context.palette.creamDeep,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            width: 34,
            height: 34,
            child: Icon(icon, size: 16, color: context.palette.muted),
          ),
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Detail cards
// -----------------------------------------------------------------------------

class _ProgressCard extends StatelessWidget {
  const _ProgressCard({
    required this.house,
    required this.enabled,
    required this.onChangeStatus,
    required this.onOpenStatusSheet,
  });

  final House house;
  final bool enabled;
  final ValueChanged<HouseStatus> onChangeStatus;
  final VoidCallback onOpenStatusSheet;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      decoration: BoxDecoration(
        color: context.palette.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: context.palette.line),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x0A14261E),
            blurRadius: 18,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              Text(
                'Your progress',
                style: TextStyle(
                  fontFamily: 'Manrope',
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  height: 1.2,
                  letterSpacing: 0.05,
                  color: context.palette.ink,
                ),
              ),
              const Spacer(),
              Material(
                color: Colors.transparent,
                borderRadius: BorderRadius.circular(100),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  key: const ValueKey<String>('open_status_sheet'),
                  onTap: onOpenStatusSheet,
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Change',
                          style: TextStyle(
                            fontFamily: 'Manrope',
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            height: 1.2,
                            color: context.palette.pine,
                          ),
                        ),
                        SizedBox(width: 1),
                        Icon(
                          Icons.expand_more_rounded,
                          size: 17,
                          color: context.palette.pine,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          StatusTracker(
            status: house.status,
            enabled: enabled,
            onChanged: onChangeStatus,
          ),
        ],
      ),
    );
  }
}

class _VisitCard extends StatelessWidget {
  const _VisitCard({required this.house, required this.onTap});

  final House house;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final visitAt = house.tourDateTime;
    final hasVisit = visitAt != null;
    final isPast = hasVisit && !visitAt.isAfter(DateTime.now());
    final bg = hasVisit
        ? (isPast ? context.palette.creamDeep : context.palette.terracottaSoft)
        : context.palette.surface;
    final accent = hasVisit
        ? (isPast ? context.palette.muted : context.palette.terracottaDeep)
        : context.palette.pine;

    return Material(
      color: bg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(
          color: hasVisit
              ? accent.withValues(alpha: 0.22)
              : context.palette.line,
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
                  color: Colors.white.withValues(alpha: hasVisit ? 0.78 : 1),
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: Icon(
                  hasVisit
                      ? Icons.event_available_rounded
                      : Icons.calendar_today_outlined,
                  size: 18,
                  color: accent,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      hasVisit
                          ? formatTourDateTime(visitAt)
                          : 'Schedule visit & reminder',
                      style: TextStyle(
                        fontFamily: 'Manrope',
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        color: context.palette.ink,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      hasVisit
                          ? '${formatTourCountdown(visitAt)} · ${reminderLeadLabel(house.tourReminderMinutesBefore)}'
                          : 'Get a gentle notification before your tour.',
                      style: TextStyle(
                        fontFamily: 'Manrope',
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: hasVisit ? accent : context.palette.muted,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                hasVisit ? Icons.edit_calendar_outlined : Icons.chevron_right_rounded,
                size: 19,
                color: accent,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ActionButton extends StatelessWidget {
  const _ActionButton({
    required this.icon,
    required this.label,
    required this.primary,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool primary;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return PressableScale(
      pressedScale: 0.96,
      child: Material(
        color: primary ? p.primaryFill : p.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: primary ? BorderSide.none : BorderSide(color: p.lineStrong),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          splashColor: primary
              ? Colors.white.withValues(alpha: 0.12)
              : p.pine.withValues(alpha: 0.08),
          child: SizedBox(
            height: 52,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    icon,
                    size: 19,
                    color: primary ? p.primaryText : p.pine,
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'Manrope',
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        height: 1.2,
                        color: primary ? p.primaryText : p.pine,
                      ),
                    ),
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

class _SpecsCard extends StatelessWidget {
  const _SpecsCard({required this.house});

  final House house;

  @override
  Widget build(BuildContext context) {
    final cells = <Widget>[
      if (house.beds != null)
        _SpecCell(
          icon: Icons.king_bed_outlined,
          value: formatSpecNumber(house.beds!),
          label: house.beds == 1 ? 'Bed' : 'Beds',
        ),
      if (house.baths != null)
        _SpecCell(
          icon: Icons.bathtub_outlined,
          value: formatSpecNumber(house.baths!),
          label: house.baths == 1 ? 'Bath' : 'Baths',
        ),
      if (house.areaSqft != null)
        _SpecCell(
          icon: Icons.square_foot_rounded,
          value: groupDigits(house.areaSqft.toString()),
          label: 'Sq ft',
        ),
    ];
    if (cells.isEmpty) return const SizedBox.shrink();

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 13),
      decoration: BoxDecoration(
        color: context.palette.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: context.palette.line),
      ),
      child: Row(
        children: [
          for (var i = 0; i < cells.length; i++) ...[
            if (i > 0) Container(width: 1, height: 34, color: context.palette.line),
            Expanded(child: cells[i]),
          ],
        ],
      ),
    );
  }
}

class _SpecCell extends StatelessWidget {
  const _SpecCell({
    required this.icon,
    required this.value,
    required this.label,
  });

  final IconData icon;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            color: context.palette.cream,
            shape: BoxShape.circle,
          ),
          alignment: Alignment.center,
          child: Icon(icon, size: 16, color: context.palette.pine),
        ),
        const SizedBox(width: 7),
        Flexible(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: 'Fraunces',
                  fontSize: 19,
                  fontWeight: FontWeight.w600,
                  height: 1.05,
                  letterSpacing: -0.2,
                  color: context.palette.ink,
                ),
              ),
              const SizedBox(height: 1),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: 'Manrope',
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  height: 1.2,
                  color: context.palette.muted,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _CommuteCard extends StatelessWidget {
  const _CommuteCard({required this.house, required this.onOpenMap});

  final House house;
  final VoidCallback onOpenMap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final pins = SettingsScope.of(context).commutePins;
    final hasCoords = house.hasCoordinates;

    return Material(
      color: p.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: p.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onOpenMap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: p.pineSoft,
                      borderRadius: BorderRadius.circular(11),
                    ),
                    alignment: Alignment.center,
                    child: Icon(Icons.commute_rounded, size: 18, color: p.pine),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          hasCoords && pins.isNotEmpty
                              ? 'Commute estimates'
                              : 'Map & commute view',
                          style: TextStyle(
                            fontFamily: 'Manrope',
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                            color: p.ink,
                          ),
                        ),
                        Text(
                          !hasCoords
                              ? 'Pin this home on the map to see distances.'
                              : (pins.isEmpty
                                    ? 'Add office, school, or parents\' house pins.'
                                    : 'Tap to explore on map with route lines.'),
                          style: TextStyle(
                            fontFamily: 'Manrope',
                            fontSize: 11.5,
                            color: p.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(Icons.chevron_right_rounded, size: 20, color: p.faint),
                ],
              ),
              if (hasCoords && pins.isNotEmpty) ...[
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final pin in pins)
                      Builder(
                        builder: (_) {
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
                                const SizedBox(width: 5),
                                Text(
                                  '${pin.displayLabel}: ${formatDistanceKm(km)} · ${estimateCommuteLabel(km)}',
                                  style: TextStyle(
                                    fontFamily: 'Manrope',
                                    fontSize: 11.5,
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
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.title);

  final String title;

  @override
  Widget build(BuildContext context) {
    return Text(
      title,
      style: TextStyle(
        fontFamily: 'Fraunces',
        fontSize: 21,
        fontWeight: FontWeight.w600,
        height: 1.12,
        letterSpacing: -0.3,
        color: context.palette.ink,
      ),
    );
  }
}

class _ChecklistCard extends StatelessWidget {
  const _ChecklistCard({required this.house, required this.onEdit});

  final House house;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final c = house.checklist;
    if (!c.hasAny) {
      return Material(
        color: context.palette.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: context.palette.line),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onEdit,
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(
              children: [
                Icon(
                  Icons.fact_check_outlined,
                  size: 20,
                  color: context.palette.pine,
                ),
                SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Add property checklist',
                        style: TextStyle(
                          fontFamily: 'Manrope',
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: context.palette.ink,
                        ),
                      ),
                      Text(
                        'Vastu, water, power backup, parking, carpet area & maintenance',
                        style: TextStyle(
                          fontFamily: 'Manrope',
                          fontSize: 11.5,
                          fontWeight: FontWeight.w500,
                          color: context.palette.muted,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  Icons.chevron_right_rounded,
                  size: 20,
                  color: context.palette.faint,
                ),
              ],
            ),
          ),
        ),
      );
    }

    final chips = <Widget>[
      if (c.vastu.trim().isNotEmpty)
        _ChecklistChip(
          label: '${c.vastu.trim()} facing',
          icon: Icons.explore_outlined,
          state: null,
        ),
      if (c.waterSupply != null)
        _ChecklistChip(
          label: '24×7 water',
          icon: Icons.water_drop_outlined,
          state: c.waterSupply,
        ),
      if (c.powerBackup != null)
        _ChecklistChip(
          label: 'Power backup',
          icon: Icons.bolt_outlined,
          state: c.powerBackup,
        ),
      if (c.coveredParking != null)
        _ChecklistChip(
          label: 'Covered parking',
          icon: Icons.local_parking_rounded,
          state: c.coveredParking,
        ),
      if (c.lift != null)
        _ChecklistChip(
          label: 'Lift',
          icon: Icons.elevator_outlined,
          state: c.lift,
        ),
      if (c.gatedSociety != null)
        _ChecklistChip(
          label: 'Gated society',
          icon: Icons.security_outlined,
          state: c.gatedSociety,
        ),
    ];

    final ratio = c.carpetRatioPercent;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const _SectionTitle('Property checklist'),
            const Spacer(),
            if (c.answeredCount > 0)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: context.palette.pineSoft,
                  borderRadius: BorderRadius.circular(100),
                ),
                child: Text(
                  '${c.yesCount}/${c.answeredCount} yes',
                  style: TextStyle(
                    fontFamily: 'Manrope',
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    color: context.palette.pine,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: context.palette.surface,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: context.palette.line),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (chips.isNotEmpty)
                Wrap(spacing: 7, runSpacing: 7, children: chips),
              if (c.hasAreas) ...[
                if (chips.isNotEmpty) const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: context.palette.cream,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          if (c.carpetAreaSqft != null)
                            Expanded(
                              child: _AreaStat(
                                label: 'Carpet area',
                                value: formatArea(c.carpetAreaSqft),
                              ),
                            ),
                          if (c.superBuiltUpAreaSqft != null)
                            Expanded(
                              child: _AreaStat(
                                label: 'Super built-up',
                                value: formatArea(c.superBuiltUpAreaSqft),
                                alignEnd: c.carpetAreaSqft != null,
                              ),
                            ),
                        ],
                      ),
                      if (ratio != null) ...[
                        const SizedBox(height: 9),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(100),
                          child: LinearProgressIndicator(
                            value: (ratio / 100).clamp(0.0, 1.0),
                            minHeight: 6,
                            backgroundColor: context.palette.line,
                            valueColor: AlwaysStoppedAnimation<Color>(
                              context.palette.pine,
                            ),
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          '$ratio% carpet efficiency',
                          style: TextStyle(
                            fontFamily: 'Manrope',
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: context.palette.pine,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
              if (c.monthlyMaintenance != null) ...[
                if (chips.isNotEmpty || c.hasAreas) const SizedBox(height: 12),
                Row(
                  children: [
                    Icon(
                      Icons.receipt_long_outlined,
                      size: 16,
                      color: context.palette.muted,
                    ),
                    const SizedBox(width: 7),
                    Text(
                      'Maintenance',
                      style: TextStyle(
                        fontFamily: 'Manrope',
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: context.palette.muted,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      '${formatPrice(c.monthlyMaintenance, house.currency)}/mo',
                      style: TextStyle(
                        fontFamily: 'Manrope',
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        color: context.palette.ink,
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _ChecklistChip extends StatelessWidget {
  const _ChecklistChip({
    required this.label,
    required this.icon,
    required this.state,
  });

  final String label;
  final IconData icon;
  final bool? state;

  @override
  Widget build(BuildContext context) {
    final bg = switch (state) {
      true => context.palette.pineSoft,
      false => context.palette.dangerSoft,
      null => context.palette.terracottaSoft,
    };
    final fg = switch (state) {
      true => context.palette.pine,
      false => context.palette.danger,
      null => context.palette.terracottaDeep,
    };
    final glyph = switch (state) {
      true => Icons.check_rounded,
      false => Icons.close_rounded,
      null => icon,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(100),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(glyph, size: 14, color: fg),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              fontFamily: 'Manrope',
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: fg,
            ),
          ),
        ],
      ),
    );
  }
}

class _AreaStat extends StatelessWidget {
  const _AreaStat({
    required this.label,
    required this.value,
    this.alignEnd = false,
  });

  final String label;
  final String value;
  final bool alignEnd;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: alignEnd
          ? CrossAxisAlignment.end
          : CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontFamily: 'Manrope',
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: context.palette.muted,
          ),
        ),
        const SizedBox(height: 1),
        Text(
          value,
          style: TextStyle(
            fontFamily: 'Manrope',
            fontSize: 13.5,
            fontWeight: FontWeight.w800,
            color: context.palette.ink,
          ),
        ),
      ],
    );
  }
}

class _ContactCard extends StatelessWidget {
  const _ContactCard({required this.house});

  final House house;

  @override
  Widget build(BuildContext context) {
    final name = house.contactName.trim();
    final role = house.contactRole.trim();
    final phone = house.contactPhone.trim();
    final email = house.contactEmail.trim();
    final canCall = hasEnoughPhoneDigits(phone);
    final canEmail = isValidEmail(email);
    final initials = initialsFor(name);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.palette.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: context.palette.line),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x0A14261E),
            blurRadius: 18,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: context.palette.pineSoft,
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: initials.isNotEmpty
                    ? Text(
                        initials,
                        style: TextStyle(
                          fontFamily: 'Fraunces',
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          height: 1.1,
                          color: context.palette.pine,
                        ),
                      )
                    : Icon(
                        Icons.person_outline_rounded,
                        size: 23,
                        color: context.palette.pine,
                      ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name.isNotEmpty ? name : 'Your contact',
                      style: TextStyle(
                        fontFamily: 'Manrope',
                        fontSize: 15.5,
                        fontWeight: FontWeight.w800,
                        height: 1.25,
                        color: context.palette.ink,
                      ),
                    ),
                    if (role.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        role,
                        style: TextStyle(
                          fontFamily: 'Manrope',
                          fontSize: 12.5,
                          fontWeight: FontWeight.w500,
                          height: 1.35,
                          color: context.palette.muted,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          if (phone.isNotEmpty || email.isNotEmpty) ...[
            const SizedBox(height: 14),
            if (phone.isNotEmpty)
              _ContactInfoRow(icon: Icons.phone_outlined, text: phone),
            if (phone.isNotEmpty && email.isNotEmpty) const SizedBox(height: 8),
            if (email.isNotEmpty)
              _ContactInfoRow(icon: Icons.mail_outline_rounded, text: email),
          ],
          if (canCall || canEmail) ...[
            const SizedBox(height: 14),
            Row(
              children: [
                if (canCall)
                  Expanded(
                    child: _ContactAction(
                      icon: Icons.phone_outlined,
                      label: 'Call',
                      primary: true,
                      onTap: () => HouseActions.call(context, house),
                    ),
                  ),
                if (canCall) ...[
                  const SizedBox(width: 8),
                  Expanded(
                    child: _ContactAction(
                      icon: Icons.chat_outlined,
                      label: 'WhatsApp',
                      primary: false,
                      tint: context.palette.whatsappFg,
                      background: context.palette.whatsappBg,
                      onTap: () => HouseActions.whatsapp(context, house),
                    ),
                  ),
                ],
                if (canCall && canEmail) const SizedBox(width: 8),
                if (canEmail)
                  Expanded(
                    child: _ContactAction(
                      icon: Icons.mail_outline_rounded,
                      label: 'Email',
                      primary: !canCall,
                      onTap: () => HouseActions.email(context, house),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _ContactInfoRow extends StatelessWidget {
  const _ContactInfoRow({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Icon(icon, size: 16, color: context.palette.faint),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: TextStyle(
              fontFamily: 'Manrope',
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              height: 1.4,
              color: context.palette.ink,
            ),
          ),
        ),
      ],
    );
  }
}

class _ContactAction extends StatelessWidget {
  const _ContactAction({
    required this.icon,
    required this.label,
    required this.primary,
    required this.onTap,
    this.tint,
    this.background,
  });

  final IconData icon;
  final String label;
  final bool primary;
  final VoidCallback onTap;
  final Color? tint;
  final Color? background;

  @override
  Widget build(BuildContext context) {
    final fg = tint ?? context.palette.pine;
    final bg =
        background ?? (primary ? context.palette.pineSoft : context.palette.surface);
    return Material(
      color: bg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: background != null
              ? background!
              : (primary ? context.palette.pineSoft : context.palette.lineStrong),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          height: 46,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 17, color: fg),
                const SizedBox(width: 5),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'Manrope',
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      height: 1.2,
                      color: fg,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _NotesCard extends StatelessWidget {
  const _NotesCard({required this.notes});

  final String notes;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: context.palette.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: context.palette.line),
      ),
      child: Stack(
        children: [
          Positioned(
            left: 0,
            top: 16,
            bottom: 16,
            child: Container(
              width: 3,
              decoration: BoxDecoration(
                color: context.palette.terracotta.withValues(alpha: 0.72),
                borderRadius: const BorderRadius.horizontal(
                  right: Radius.circular(10),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(19, 16, 16, 16),
            child: Text(
              notes,
              style: TextStyle(
                fontFamily: 'Manrope',
                fontSize: 14.5,
                fontWeight: FontWeight.w500,
                height: 1.58,
                color: context.palette.ink,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MetaFooter extends StatelessWidget {
  const _MetaFooter({required this.house});

  final House house;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: EdgeInsets.only(top: 1),
              child: Icon(
                Icons.schedule_rounded,
                size: 14,
                color: context.palette.faint,
              ),
            ),
            const SizedBox(width: 5),
            Flexible(
              child: Text(
                'Added ${formatDate(house.createdAt)} · Updated ${relativeDay(house.updatedAt)}',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Manrope',
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  height: 1.4,
                  color: context.palette.faint,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 7),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.lock_outline_rounded,
              size: 13,
              color: context.palette.faint,
            ),
            SizedBox(width: 4),
            Text(
              'Kept privately on this device',
              style: TextStyle(
                fontFamily: 'Manrope',
                fontSize: 11.5,
                fontWeight: FontWeight.w500,
                height: 1.3,
                color: context.palette.faint,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// Status bottom sheet
// -----------------------------------------------------------------------------

class _StatusSheet extends StatelessWidget {
  const _StatusSheet({required this.selected});

  final HouseStatus selected;

  @override
  Widget build(BuildContext context) {
    final maxHeight = MediaQuery.sizeOf(context).height * 0.88;
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxHeight),
      child: Container(
        decoration: BoxDecoration(
          color: context.palette.cream,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Container(
                        width: 42,
                        height: 4,
                        decoration: BoxDecoration(
                          color: context.palette.lineStrong,
                          borderRadius: BorderRadius.circular(100),
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Where do things stand?',
                            style: TextStyle(
                              fontFamily: 'Fraunces',
                              fontSize: 24,
                              fontWeight: FontWeight.w600,
                              height: 1.1,
                              letterSpacing: -0.4,
                              color: context.palette.ink,
                            ),
                          ),
                        ),
                        IconButton(
                          onPressed: () => Navigator.of(context).pop(),
                          tooltip: 'Close',
                          icon: const Icon(Icons.close_rounded, size: 22),
                          style: IconButton.styleFrom(
                            backgroundColor: context.palette.creamDeep,
                            fixedSize: const Size(38, 38),
                            minimumSize: const Size(38, 38),
                            maximumSize: const Size(38, 38),
                            padding: EdgeInsets.zero,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Move this home along as you learn more. You can always change it back.',
                      style: TextStyle(
                        fontFamily: 'Manrope',
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        height: 1.45,
                        color: context.palette.muted,
                      ),
                    ),
                    const SizedBox(height: 14),
                  ],
                ),
              ),
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                  child: Column(
                    children: [
                      for (final status in HouseStatus.values)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: _StatusSheetOption(
                            key: ValueKey<String>(
                              'status_option_${status.name}',
                            ),
                            status: status,
                            selected: status == selected,
                            onTap: () {
                              if (status == selected) {
                                Navigator.of(context).pop();
                              } else {
                                HapticFeedback.selectionClick();
                                Navigator.of(context).pop(status);
                              }
                            },
                          ),
                        ),
                    ],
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

class _StatusSheetOption extends StatelessWidget {
  const _StatusSheetOption({
    super.key,
    required this.status,
    required this.selected,
    required this.onTap,
  });

  final HouseStatus status;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final statusColor = status.colorFor(p.isDark);
    final statusSoft = status.softColorFor(p.isDark);
    return Material(
      color: selected ? statusSoft : p.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: selected ? statusColor.withValues(alpha: 0.42) : p.line,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: selected ? statusColor : statusSoft,
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: Icon(
                  status.icon,
                  size: 19,
                  color: selected
                      ? (p.isDark ? const Color(0xFF0E1612) : Colors.white)
                      : statusColor,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      status.label,
                      style: TextStyle(
                        fontFamily: 'Manrope',
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        height: 1.25,
                        color: p.ink,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      status.blurb,
                      style: TextStyle(
                        fontFamily: 'Manrope',
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        height: 1.3,
                        color: p.muted,
                      ),
                    ),
                  ],
                ),
              ),
              if (selected)
                Container(
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    color: statusColor,
                    shape: BoxShape.circle,
                  ),
                  alignment: Alignment.center,
                  child: Icon(
                    Icons.check_rounded,
                    size: 15,
                    color: p.isDark ? const Color(0xFF0E1612) : Colors.white,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
