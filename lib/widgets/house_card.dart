import 'package:flutter/material.dart';

import '../models/house.dart';
import '../theme/perch_theme.dart';
import '../theme/status_style.dart';
import '../utils/formatters.dart';
import '../utils/house_actions.dart';
import '../utils/links.dart';
import 'house_photo.dart';
import 'motion.dart';
import 'status_pill.dart';

enum HouseCardAction { edit, delete }

/// The main list card: one glance tells you which home, what it costs,
/// where it stands, and gives you one-tap maps / listing / call shortcuts.
class HouseCard extends StatefulWidget {
  const HouseCard({
    super.key,
    required this.house,
    required this.onTap,
    required this.onEdit,
    required this.onDelete,
  });

  final House house;
  final VoidCallback onTap;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  State<HouseCard> createState() => _HouseCardState();
}

class _HouseCardState extends State<HouseCard> {
  final PageController _pageController = PageController();
  int _photoIndex = 0;

  @override
  void didUpdateWidget(covariant HouseCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    final count = widget.house.photos.length;
    if (count == 0) {
      _photoIndex = 0;
    } else if (_photoIndex >= count) {
      _photoIndex = count - 1;
      if (_pageController.hasClients) {
        _pageController.jumpToPage(_photoIndex);
      }
    }
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final house = widget.house;
    final onTap = widget.onTap;
    final onEdit = widget.onEdit;
    final onDelete = widget.onDelete;

    final dpr = MediaQuery.devicePixelRatioOf(context);
    final cardWidth = MediaQuery.sizeOf(context).width - 60;
    final decodeWidth = (cardWidth * dpr).clamp(400, 1500).round();
    final seed = house.id.hashCode ^ house.displayTitle.hashCode;
    final mapsAvailable = resolveMapsUrl(
      house.mapsUrl,
      house.address,
    ).isNotEmpty;
    final listingAvailable = house.listingUrl.trim().isNotEmpty;
    final callAvailable = hasEnoughPhoneDigits(house.contactPhone);
    final hasQuickActions = mapsAvailable || listingAvailable || callAvailable;
    final photos = house.photos;
    final activeIndex = photos.isEmpty
        ? 0
        : _photoIndex.clamp(0, photos.length - 1);

    final specs = <Widget>[
      if (house.beds != null)
        _SpecChip(icon: Icons.king_bed_outlined, label: bedsLabel(house.beds)),
      if (house.baths != null)
        _SpecChip(icon: Icons.bathtub_outlined, label: bathsLabel(house.baths)),
      if (house.areaSqft != null)
        _SpecChip(
          icon: Icons.square_foot_rounded,
          label: formatArea(house.areaSqft),
        ),
    ];

    Widget buildPhoto(String path, {String? semanticLabel}) => HousePhoto(
      path: path,
      cacheWidth: decodeWidth,
      placeholderSeed: seed,
      semanticLabel: semanticLabel,
    );

    Widget gallery;
    if (photos.isEmpty) {
      gallery = buildPhoto('');
    } else if (photos.length == 1) {
      gallery = Hero(
        tag: 'house-photo-${house.id}',
        child: ClipRRect(
          borderRadius: BorderRadius.circular(18),
          child: buildPhoto(
            photos.first,
            semanticLabel: 'Photo of ${house.displayTitle}',
          ),
        ),
      );
    } else {
      gallery = PageView.builder(
        key: ValueKey<String>(
          'card-gallery-${house.id}-${photos.join('|').hashCode}',
        ),
        controller: _pageController,
        itemCount: photos.length,
        onPageChanged: (index) {
          if (index != _photoIndex && mounted) {
            setState(() => _photoIndex = index);
          }
        },
        itemBuilder: (context, index) {
          final img = buildPhoto(
            photos[index],
            semanticLabel:
                'Photo ${index + 1} of ${photos.length} of ${house.displayTitle}',
          );
          if (index == 0 && activeIndex == 0) {
            return Hero(tag: 'house-photo-${house.id}', child: img);
          }
          return img;
        },
      );
    }

    final p = context.palette;
    return Semantics(
      label:
          '${house.displayTitle}, ${house.status.label}${house.price != null ? ', ${formatPrice(house.price, house.currency)}' : ''}',
      hint: 'Opens home details',
      child: PressableScale(
        pressedScale: 0.98,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(26),
            boxShadow: p.cardShadow,
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(26),
            child: Material(
              color: p.surface,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(26),
                side: BorderSide(
                  color: p.isDark ? p.line : Colors.transparent,
                ),
              ),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: onTap,
                splashColor: p.pine.withValues(alpha: 0.08),
                highlightColor: p.pine.withValues(alpha: 0.04),
                child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(10, 10, 10, 0),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(18),
                      child: AspectRatio(
                        aspectRatio: 16 / 10,
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            gallery,
                            // Gentle top scrim keeps the photo's controls legible.
                            Positioned(
                              top: 0,
                              left: 0,
                              right: 0,
                              height: 88,
                              child: IgnorePointer(
                                child: DecoratedBox(
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      begin: Alignment.topCenter,
                                      end: Alignment.bottomCenter,
                                      colors: [
                                        Colors.black.withValues(alpha: 0.30),
                                        Colors.transparent,
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            if (photos.length > 1)
                              Positioned(
                                bottom: 0,
                                left: 0,
                                right: 0,
                                height: 52,
                                child: IgnorePointer(
                                  child: DecoratedBox(
                                    decoration: BoxDecoration(
                                      gradient: LinearGradient(
                                        begin: Alignment.bottomCenter,
                                        end: Alignment.topCenter,
                                        colors: [
                                          Colors.black.withValues(alpha: 0.34),
                                          Colors.transparent,
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            Positioned(
                              top: 12,
                              left: 12,
                              child: StatusPill(
                                status: house.status,
                                onPhoto: true,
                              ),
                            ),
                            Positioned(
                              top: 10,
                              right: 10,
                              child: _CardMenu(
                                onEdit: onEdit,
                                onDelete: onDelete,
                              ),
                            ),
                            if (photos.length > 1) ...[
                              Positioned(
                                left: 0,
                                right: 0,
                                bottom: 12,
                                child: IgnorePointer(
                                  child: Center(
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 7,
                                        vertical: 5,
                                      ),
                                      decoration: BoxDecoration(
                                        color: const Color(0x59101814),
                                        borderRadius: BorderRadius.circular(
                                          100,
                                        ),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          for (var i = 0; i < photos.length; i++)
                                            AnimatedContainer(
                                              duration: const Duration(
                                                milliseconds: 200,
                                              ),
                                              curve: Curves.easeOut,
                                              width: i == activeIndex ? 14 : 5,
                                              height: 5,
                                              margin:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 2,
                                                  ),
                                              decoration: BoxDecoration(
                                                color: i == activeIndex
                                                    ? Colors.white
                                                    : Colors.white.withValues(
                                                        alpha: 0.55,
                                                      ),
                                                borderRadius:
                                                    BorderRadius.circular(100),
                                              ),
                                            ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              Positioned(
                                right: 12,
                                bottom: 11,
                                child: IgnorePointer(
                                  child: _PhotoCountBadge(
                                    current: activeIndex + 1,
                                    count: photos.length,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 16, 18, 0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Text(
                                house.displayTitle,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontFamily: 'Fraunces',
                                  fontSize: 23,
                                  fontWeight: FontWeight.w600,
                                  height: 1.1,
                                  letterSpacing: -0.35,
                                  color: p.ink,
                                ),
                              ),
                            ),
                            if (house.price != null) ...[
                              const SizedBox(width: 10),
                              Padding(
                                padding: const EdgeInsets.only(top: 1),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      formatPrice(house.price, house.currency),
                                      style: TextStyle(
                                        fontFamily: 'Fraunces',
                                        fontSize: 20,
                                        fontWeight: FontWeight.w700,
                                        height: 1.15,
                                        letterSpacing: -0.2,
                                        color: p.pine,
                                      ),
                                    ),
                                    if (formatPriceMeta(
                                      house.price,
                                      house.areaSqft,
                                      house.currency,
                                    ).isNotEmpty) ...[
                                      const SizedBox(height: 2),
                                      Text(
                                        formatPriceMeta(
                                          house.price,
                                          house.areaSqft,
                                          house.currency,
                                        ),
                                        style: TextStyle(
                                          fontFamily: 'Manrope',
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                          height: 1.2,
                                          color: p.muted,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ],
                          ],
                        ),
                        if (house.address.trim().isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Icon(
                                Icons.location_on_outlined,
                                size: 16,
                                color: p.faint,
                              ),
                              const SizedBox(width: 5),
                              Expanded(
                                child: Text(
                                  house.address.trim(),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontFamily: 'Manrope',
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w500,
                                    height: 1.35,
                                    color: p.muted,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                        if (house.tourDateTime != null &&
                            house.tourDateTime!.isAfter(DateTime.now()) &&
                            house.status != HouseStatus.visited &&
                            house.status != HouseStatus.passed) ...[
                          const SizedBox(height: 10),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: p.terracottaSoft,
                              borderRadius: BorderRadius.circular(100),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                BreathingDot(
                                  color: p.terracottaDeep,
                                  size: 6,
                                ),
                                const SizedBox(width: 5),
                                Flexible(
                                  child: Text(
                                    'Visit: ${formatTourDateTime(house.tourDateTime!)}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontFamily: 'Manrope',
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                      color: p.terracottaDeep,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                        if (specs.isNotEmpty) ...[
                          const SizedBox(height: 12),
                          Wrap(spacing: 7, runSpacing: 7, children: specs),
                        ],
                        const SizedBox(height: 14),
                      ],
                    ),
                  ),
                  Divider(
                    height: 1,
                    thickness: 1,
                    color: p.line,
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 9, 12, 9),
                    child: Row(
                      children: [
                        Text(
                          'View details',
                          style: TextStyle(
                            fontFamily: 'Manrope',
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: p.pine,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Icon(
                          Icons.arrow_forward_rounded,
                          size: 16,
                          color: p.pine,
                        ),
                        const Spacer(),
                        if (hasQuickActions) ...[
                          if (mapsAvailable)
                            _QuickAction(
                              icon: Icons.map_outlined,
                              tooltip: 'Open in Maps',
                              onTap: () =>
                                  HouseActions.openMaps(context, house),
                            ),
                          if (listingAvailable)
                            _QuickAction(
                              icon: Icons.open_in_new_rounded,
                              tooltip: 'Open listing',
                              onTap: () =>
                                  HouseActions.openListing(context, house),
                            ),
                          if (callAvailable) ...[
                            _QuickAction(
                              icon: Icons.chat_outlined,
                              tooltip:
                                  'WhatsApp ${house.contactName.trim().isEmpty ? 'contact' : house.contactName.trim()}',
                              foregroundColor: p.whatsappFg,
                              backgroundColor: p.whatsappBg,
                              onTap: () =>
                                  HouseActions.whatsapp(context, house),
                            ),
                            _QuickAction(
                              icon: Icons.phone_outlined,
                              tooltip:
                                  'Call ${house.contactName.trim().isEmpty ? 'contact' : house.contactName.trim()}',
                              onTap: () => HouseActions.call(context, house),
                            ),
                          ],
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        ),
      ),
    );
  }
}

class _SpecChip extends StatelessWidget {
  const _SpecChip({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
      decoration: BoxDecoration(
        color: p.cream,
        borderRadius: BorderRadius.circular(9),
        border: p.isDark ? Border.all(color: p.line) : null,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: p.pine),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              fontFamily: 'Manrope',
              fontSize: 12,
              fontWeight: FontWeight.w600,
              height: 1.15,
              color: p.ink,
            ),
          ),
        ],
      ),
    );
  }
}

class _QuickAction extends StatelessWidget {
  const _QuickAction({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.foregroundColor,
    this.backgroundColor,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final Color? foregroundColor;
  final Color? backgroundColor;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.only(left: 6),
      child: IconButton(
        onPressed: onTap,
        tooltip: tooltip,
        icon: Icon(icon, size: 18),
        style: IconButton.styleFrom(
          backgroundColor: backgroundColor ?? p.cream,
          foregroundColor: foregroundColor ?? p.pine,
          fixedSize: const Size(38, 38),
          minimumSize: const Size(38, 38),
          maximumSize: const Size(38, 38),
          padding: EdgeInsets.zero,
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
    );
  }
}

class _PhotoCountBadge extends StatelessWidget {
  const _PhotoCountBadge({required this.current, required this.count});

  final int current;
  final int count;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0x8A101814),
        borderRadius: BorderRadius.circular(100),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.photo_library_outlined,
            size: 12,
            color: Colors.white,
          ),
          const SizedBox(width: 4),
          Text(
            '$current/$count',
            style: const TextStyle(
              fontFamily: 'Manrope',
              fontSize: 11,
              fontWeight: FontWeight.w700,
              height: 1.15,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }
}

class _CardMenu extends StatelessWidget {
  const _CardMenu({required this.onEdit, required this.onDelete});

  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Material(
      color: p.overlaySurface,
      shape: const CircleBorder(),
      clipBehavior: Clip.antiAlias,
      child: PopupMenuButton<HouseCardAction>(
        tooltip: 'More options',
        padding: EdgeInsets.zero,
        onSelected: (action) {
          switch (action) {
            case HouseCardAction.edit:
              onEdit();
            case HouseCardAction.delete:
              onDelete();
          }
        },
        itemBuilder: (context) => <PopupMenuEntry<HouseCardAction>>[
          PopupMenuItem<HouseCardAction>(
            value: HouseCardAction.edit,
            height: 46,
            child: Row(
              children: [
                Icon(Icons.edit_outlined, size: 19, color: p.ink),
                const SizedBox(width: 10),
                const Text('Edit home'),
              ],
            ),
          ),
          PopupMenuItem<HouseCardAction>(
            value: HouseCardAction.delete,
            height: 46,
            child: Row(
              children: [
                Icon(
                  Icons.delete_outline_rounded,
                  size: 19,
                  color: p.danger,
                ),
                const SizedBox(width: 10),
                Text(
                  'Delete home',
                  style: TextStyle(color: p.danger),
                ),
              ],
            ),
          ),
        ],
        child: SizedBox(
          width: 42,
          height: 42,
          child: Icon(
            Icons.more_horiz_rounded,
            size: 23,
            color: p.ink,
          ),
        ),
      ),
    );
  }
}
