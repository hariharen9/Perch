import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/house_store.dart';
import '../data/perch_settings.dart';
import '../data/sample_house.dart';
import '../domain/house_query.dart';
import '../models/house.dart';
import '../theme/perch_theme.dart';
import '../theme/status_style.dart';
import '../utils/formatters.dart';
import '../utils/haptics.dart';
import '../widgets/brand.dart';
import '../widgets/dialogs.dart';
import '../widgets/house_card.dart';
import '../widgets/house_photo.dart';
import '../widgets/motion.dart';
import '../widgets/perch_snack_bar.dart';
import 'compare_screen.dart';
import 'house_detail_screen.dart';
import 'house_form_screen.dart';
import 'map_screen.dart';
import 'settings_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocus = FocusNode();
  final ScrollController _scrollController = ScrollController();

  String _query = '';
  HouseStatus? _statusFilter;
  HouseSort _sort = HouseSort.newest;
  bool _addingSample = false;
  bool _fabVisible = true;
  double _lastScrollOffset = 0;

  bool get _hasActiveFilters =>
      _query.trim().isNotEmpty || _statusFilter != null;

  @override
  void initState() {
    super.initState();
    _searchFocus.addListener(_onSearchFocusChanged);
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollController
      ..removeListener(_onScroll)
      ..dispose();
    _searchFocus
      ..removeListener(_onSearchFocusChanged)
      ..dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _onScroll() {
    final offset = _scrollController.offset;
    final delta = offset - _lastScrollOffset;
    _lastScrollOffset = offset;
    if (offset < 48) {
      if (!_fabVisible && mounted) setState(() => _fabVisible = true);
      return;
    }
    if (delta > 8 && _fabVisible && mounted) {
      setState(() => _fabVisible = false);
    } else if (delta < -8 && !_fabVisible && mounted) {
      setState(() => _fabVisible = true);
    }
  }

  void _onSearchFocusChanged() {
    if (mounted) setState(() {});
  }

  void _clearFilters({bool unfocus = true}) {
    _searchController.clear();
    if (unfocus) FocusScope.of(context).unfocus();
    setState(() {
      _query = '';
      _statusFilter = null;
    });
  }

  Future<void> _openAdd() async {
    FocusScope.of(context).unfocus();
    final result = await Navigator.of(context).push<HouseFormResult>(
      PerchPageRoute<HouseFormResult>(
        builder: (_) => const HouseFormScreen(),
      ),
    );
    if (!mounted || result == null) return;
    // Make sure a previously active search or filter can't hide the new home.
    _clearFilters(unfocus: false);
    showPerchSnackBar(
      context,
      '${result.house.displayTitle} added to your homes.',
      icon: Icons.cottage_rounded,
      iconColor: const Color(0xFF9CD3B7),
    );
  }

  Future<void> _openEdit(House house) async {
    FocusScope.of(context).unfocus();
    final result = await Navigator.of(context).push<HouseFormResult>(
      PerchPageRoute<HouseFormResult>(
        builder: (_) => HouseFormScreen(house: house),
      ),
    );
    if (!mounted || result == null) return;
    showPerchSnackBar(
      context,
      'Changes to ${result.house.displayTitle} saved.',
      icon: Icons.check_circle_outline_rounded,
      iconColor: const Color(0xFF9CD3B7),
    );
  }

  Future<void> _openDetail(House house) async {
    FocusScope.of(context).unfocus();
    final deletedTitle = await Navigator.of(context).push<String>(
      PerchPageRoute<String>(
        builder: (_) => HouseDetailScreen(houseId: house.id),
      ),
    );
    if (!mounted || deletedTitle == null) return;
    showPerchSnackBar(
      context,
      '$deletedTitle deleted.',
      icon: Icons.delete_outline_rounded,
      iconColor: const Color(0xFFF3B18E),
    );
  }

  Future<void> _deleteFromCard(House house) async {
    final confirmed = await confirmDeleteHouse(context, house);
    if (!confirmed || !mounted) return;
    try {
      await HouseStoreScope.read(context).deleteHouse(house.id);
      if (!mounted) return;
      showPerchSnackBar(
        context,
        '${house.displayTitle} deleted.',
        icon: Icons.delete_outline_rounded,
        iconColor: const Color(0xFFF3B18E),
      );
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

  Future<void> _openSettings() async {
    FocusScope.of(context).unfocus();
    PerchHaptics.selectionClick();
    await Navigator.of(context).push<void>(
      PerchPageRoute<void>(builder: (_) => const SettingsScreen()),
    );
  }

  Future<void> _openCompare() async {
    FocusScope.of(context).unfocus();
    PerchHaptics.selectionClick();
    await Navigator.of(context).push<void>(
      PerchPageRoute<void>(builder: (_) => const CompareScreen()),
    );
  }

  Future<void> _openMap() async {
    FocusScope.of(context).unfocus();
    PerchHaptics.selectionClick();
    await Navigator.of(context).push<void>(
      PerchPageRoute<void>(builder: (_) => const MapScreen()),
    );
  }

  Future<void> _addSampleHome() async {
    if (_addingSample) return;
    setState(() => _addingSample = true);
    final store = HouseStoreScope.read(context);
    final sample = buildSampleHouse(
      currency: SettingsScope.read(context).currency,
    );
    try {
      await store.saveHouse(house: sample, orderedPhotos: sample.photos);
      if (!mounted) return;
      _clearFilters(unfocus: false);
      showPerchSnackBar(
        context,
        'Sample home added — edit or delete it anytime.',
        icon: Icons.auto_awesome_rounded,
        iconColor: const Color(0xFFF3B18E),
      );
    } catch (_) {
      if (!mounted) return;
      showPerchSnackBar(
        context,
        'Couldn\'t add the sample home. Please try again.',
        icon: Icons.error_outline_rounded,
        iconColor: const Color(0xFFF3B18E),
      );
    } finally {
      if (mounted) setState(() => _addingSample = false);
    }
  }

  Future<void> _retryLoad() async {
    final store = HouseStoreScope.read(context);
    await store.load();
    if (!mounted) return;
    if (store.loadError != null) {
      showPerchSnackBar(
        context,
        'Still couldn\'t open your saved homes.',
        icon: Icons.error_outline_rounded,
        iconColor: const Color(0xFFF3B18E),
      );
    }
  }

  Future<void> _showSortSheet() async {
    FocusScope.of(context).unfocus();
    PerchHaptics.selectionClick();
    final chosen = await showModalBottomSheet<HouseSort>(
      context: context,
      barrierColor: const Color(0x66101814),
      builder: (_) => _SortSheet(selected: _sort),
    );
    if (chosen != null && mounted) {
      setState(() => _sort = chosen);
    }
  }

  void _selectStatusFilter(HouseStatus? status) {
    PerchHaptics.selectionClick();
    setState(() {
      if (status == null) {
        _statusFilter = null;
      } else {
        // Tapping the active stage again returns to "All".
        _statusFilter = _statusFilter == status ? null : status;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final store = HouseStoreScope.of(context);
    final houses = store.houses;
    final counts = statusCounts(houses);
    final visible = queryHouses(
      houses,
      query: _query,
      status: _statusFilter,
      sort: _sort,
    );
    final loadFailed = store.loadError != null && houses.isEmpty;
    final showFab = houses.isNotEmpty;

    final p = context.palette;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: p.systemBars,
      child: Scaffold(
        backgroundColor: p.cream,
        floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
        floatingActionButton: showFab
            ? AnimatedSlide(
                duration: const Duration(milliseconds: 280),
                curve: Curves.easeOutCubic,
                offset: _fabVisible ? Offset.zero : const Offset(0, 1.8),
                child: AnimatedOpacity(
                  duration: const Duration(milliseconds: 220),
                  opacity: _fabVisible ? 1 : 0,
                  child: _AddHomeButton(
                    key: const ValueKey<String>('add_home_fab'),
                    onTap: _openAdd,
                  ),
                ),
              )
            : null,
        body: SafeArea(
          bottom: false,
          child: CustomScrollView(
            controller: _scrollController,
            physics: const BouncingScrollPhysics(
              parent: AlwaysScrollableScrollPhysics(),
            ),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            slivers: [
              SliverToBoxAdapter(child: _buildHeader(context, counts, houses)),
              if (loadFailed)
                SliverToBoxAdapter(
                  child: FadeSlideIn(
                    delay: const Duration(milliseconds: 120),
                    child: _LoadErrorState(onRetry: _retryLoad),
                  ),
                )
              else if (houses.isEmpty)
                SliverToBoxAdapter(
                  child: FadeSlideIn(
                    delay: const Duration(milliseconds: 120),
                    child: _EmptyState(
                      onAdd: _openAdd,
                      onSample: _addSampleHome,
                      sampleBusy: _addingSample,
                    ),
                  ),
                )
              else if (visible.isEmpty)
                SliverToBoxAdapter(
                  child: FadeSlideIn(
                    child: _NoResultsState(
                      query: _query.trim(),
                      status: _statusFilter,
                      onClear: _clearFilters,
                    ),
                  ),
                )
              else ...[
                if (_hasActiveFilters)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(22, 0, 14, 10),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Showing ${visible.length} of ${houses.length} ${pluralize(houses.length, 'home')}',
                              style: TextStyle(
                                fontFamily: 'Manrope',
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: p.muted,
                              ),
                            ),
                          ),
                          TextButton(
                            onPressed: _clearFilters,
                            style: TextButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 6,
                              ),
                              minimumSize: const Size(0, 34),
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              textStyle: const TextStyle(
                                fontFamily: 'Manrope',
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            child: const Text('Clear filters'),
                          ),
                        ],
                      ),
                    ),
                  ),
                SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  sliver: SliverList(
                    delegate: SliverChildBuilderDelegate(
                      (context, index) {
                        if (index.isOdd) return const SizedBox(height: 16);
                        final cardIndex = index ~/ 2;
                        final house = visible[cardIndex];
                        return ScrollRevealItem(
                          key: ValueKey<String>('reveal-${house.id}'),
                          index: cardIndex,
                          child: HouseCard(
                            key: ValueKey<String>(house.id),
                            house: house,
                            onTap: () => _openDetail(house),
                            onEdit: () => _openEdit(house),
                            onDelete: () => _deleteFromCard(house),
                          ),
                        );
                      },
                      childCount: visible.length * 2 - 1,
                      addAutomaticKeepAlives: false,
                    ),
                  ),
                ),
              ],
              const SliverToBoxAdapter(child: SizedBox(height: 124)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(
    BuildContext context,
    Map<HouseStatus, int> counts,
    List<House> houses,
  ) {
    final p = context.palette;
    final searchFocused = _searchFocus.hasFocus;
    final hasHouses = houses.isNotEmpty;
    final visibleChips = HouseStatus.values
        .where((status) => (counts[status] ?? 0) > 0 || status == _statusFilter)
        .toList(growable: false);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FadeSlideIn(
          offsetY: 10,
          duration: const Duration(milliseconds: 360),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
            child: Row(
              children: [
                const PerchWordmark(),
                const Spacer(),
                if (houses.isNotEmpty) ...[
                  _HeaderIconButton(
                    key: const ValueKey<String>('open_map'),
                    icon: Icons.map_outlined,
                    tooltip: 'Map & commute view',
                    onTap: _openMap,
                  ),
                  const SizedBox(width: 8),
                ],
                if (houses.length >= 2) ...[
                  _HeaderIconButton(
                    key: const ValueKey<String>('open_compare'),
                    icon: Icons.compare_arrows_rounded,
                    tooltip: 'Compare homes',
                    onTap: _openCompare,
                  ),
                  const SizedBox(width: 8),
                ] else if (houses.isEmpty) ...[
                  const _OnDeviceChip(),
                  const SizedBox(width: 8),
                ],
                _HeaderIconButton(
                  key: const ValueKey<String>('open_settings'),
                  icon: Icons.tune_rounded,
                  tooltip: 'Settings',
                  onTap: _openSettings,
                ),
              ],
            ),
          ),
        ),
        FadeSlideIn(
          delay: const Duration(milliseconds: 60),
          offsetY: 14,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 28, 20, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Find your next\nperch.',
                  style: TextStyle(
                    fontFamily: 'Fraunces',
                    fontSize: 41,
                    fontWeight: FontWeight.w600,
                    height: 1.0,
                    letterSpacing: -1.2,
                    color: p.ink,
                  ),
                ),
                const SizedBox(height: 10),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 220),
                  switchInCurve: Curves.easeOut,
                  switchOutCurve: Curves.easeIn,
                  layoutBuilder: (currentChild, previousChildren) => Stack(
                    alignment: Alignment.centerLeft,
                    children: <Widget>[...previousChildren, ?currentChild],
                  ),
                  child: Text(
                    _summaryFor(houses, counts),
                    key: ValueKey<String>(_summaryFor(houses, counts)),
                    style: TextStyle(
                      fontFamily: 'Manrope',
                      fontSize: 14.5,
                      fontWeight: FontWeight.w500,
                      height: 1.45,
                      color: p.muted,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 22),
        FadeSlideIn(
          delay: const Duration(milliseconds: 110),
          offsetY: 14,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              children: [
                Expanded(
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    height: 54,
                    padding: const EdgeInsets.only(left: 14),
                    decoration: BoxDecoration(
                      color: p.surface,
                      borderRadius: BorderRadius.circular(17),
                      border: Border.all(
                        color: searchFocused ? p.pine : p.line,
                        width: searchFocused ? 1.5 : 1,
                      ),
                      boxShadow: searchFocused
                          ? <BoxShadow>[
                              BoxShadow(
                                color: p.pine.withValues(alpha: 0.14),
                                blurRadius: 18,
                                offset: const Offset(0, 6),
                              ),
                            ]
                          : <BoxShadow>[
                              BoxShadow(
                                color: p.isDark
                                    ? const Color(0x33050A07)
                                    : const Color(0x0A14261E),
                                blurRadius: 14,
                                offset: const Offset(0, 5),
                              ),
                            ],
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.search_rounded,
                          size: 22,
                          color: searchFocused ? p.pine : p.muted,
                        ),
                        const SizedBox(width: 9),
                        Expanded(
                          child: TextField(
                            controller: _searchController,
                            focusNode: _searchFocus,
                            onChanged: (value) =>
                                setState(() => _query = value),
                            textInputAction: TextInputAction.search,
                            onSubmitted: (_) => _searchFocus.unfocus(),
                            style: TextStyle(
                              fontFamily: 'Manrope',
                              fontSize: 14.5,
                              fontWeight: FontWeight.w600,
                              color: p.ink,
                              height: 1.3,
                            ),
                            decoration: InputDecoration(
                              filled: false,
                              isDense: true,
                              border: InputBorder.none,
                              enabledBorder: InputBorder.none,
                              focusedBorder: InputBorder.none,
                              contentPadding: const EdgeInsets.symmetric(
                                vertical: 17,
                              ),
                              hintText: 'Search homes, areas, contacts',
                              hintStyle: TextStyle(
                                fontFamily: 'Manrope',
                                fontSize: 14.5,
                                fontWeight: FontWeight.w500,
                                color: p.faint,
                                height: 1.3,
                              ),
                            ),
                          ),
                        ),
                        if (_query.isNotEmpty)
                          IconButton(
                            onPressed: () {
                              _searchController.clear();
                              setState(() => _query = '');
                            },
                            tooltip: 'Clear search',
                            icon: const Icon(Icons.cancel_rounded, size: 19),
                            color: p.faint,
                            style: IconButton.styleFrom(
                              fixedSize: const Size(42, 42),
                              minimumSize: const Size(42, 42),
                              maximumSize: const Size(42, 42),
                              padding: EdgeInsets.zero,
                            ),
                          )
                        else
                          const SizedBox(width: 6),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Tooltip(
                  message: 'Sort homes',
                  child: Semantics(
                    button: true,
                    label: 'Sort homes. Current: ${_sort.label}',
                    child: Material(
                      color: p.surface,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(17),
                        side: BorderSide(color: p.line),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: _showSortSheet,
                        child: SizedBox(
                          width: 54,
                          height: 54,
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              Icon(
                                Icons.swap_vert_rounded,
                                size: 24,
                                color: p.ink,
                              ),
                              if (_sort != HouseSort.newest)
                                Positioned(
                                  top: 12,
                                  right: 12,
                                  child: Container(
                                    width: 8,
                                    height: 8,
                                    decoration: BoxDecoration(
                                      color: p.terracotta,
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: p.surface,
                                        width: 1.5,
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        if (hasHouses) ...[
          const SizedBox(height: 14),
          FadeSlideIn(
            delay: const Duration(milliseconds: 150),
            offsetY: 10,
            child: SizedBox(
              height: 38,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 20),
                children: [
                  _FilterChip(
                    key: const ValueKey<String>('filter_all'),
                    label: 'All',
                    count: houses.length,
                    selected: _statusFilter == null,
                    onTap: () => _selectStatusFilter(null),
                  ),
                  for (final status in visibleChips) ...[
                    const SizedBox(width: 7),
                    _FilterChip(
                      key: ValueKey<String>('filter_${status.name}'),
                      label: status.label,
                      count: counts[status] ?? 0,
                      selected: _statusFilter == status,
                      dotColor: status.colorFor(p.isDark),
                      onTap: () => _selectStatusFilter(status),
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
        ] else
          const SizedBox(height: 10),
      ],
    );
  }

  String _summaryFor(List<House> houses, Map<HouseStatus, int> counts) {
    if (houses.isEmpty) return 'A calmer way to house hunt.';
    final n = houses.length;
    final homes = '$n ${pluralize(n, 'home')}';
    final tours = counts[HouseStatus.tourBooked] ?? 0;
    if (tours > 0) return '$homes · $tours ${pluralize(tours, 'tour')} booked';
    final offers = counts[HouseStatus.offerMade] ?? 0;
    if (offers > 0) {
      return '$homes · $offers ${pluralize(offers, 'offer')} on the table';
    }
    final visited = counts[HouseStatus.visited] ?? 0;
    if (visited > 0) return '$homes · $visited visited';
    final contacted = counts[HouseStatus.contacted] ?? 0;
    if (contacted > 0) return '$homes · $contacted contacted';
    final passed = counts[HouseStatus.passed] ?? 0;
    if (passed == n) return '$homes passed - the right one is still out there.';
    if ((counts[HouseStatus.saved] ?? 0) == n) {
      return '$homes on your shortlist.';
    }
    return '$homes in play.';
  }
}

class _HeaderIconButton extends StatelessWidget {
  const _HeaderIconButton({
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
                width: 38,
                height: 38,
                child: Icon(icon, size: 19, color: p.ink),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _OnDeviceChip extends StatelessWidget {
  const _OnDeviceChip();

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: p.surface.withValues(alpha: 0.8),
        borderRadius: BorderRadius.circular(100),
        border: Border.all(color: p.line),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.lock_outline_rounded, size: 13, color: p.muted),
          const SizedBox(width: 4),
          Text(
            'On-device',
            style: TextStyle(
              fontFamily: 'Manrope',
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              height: 1.2,
              color: p.muted,
            ),
          ),
        ],
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    super.key,
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
    this.dotColor,
  });

  final String label;
  final int count;
  final bool selected;
  final VoidCallback onTap;
  final Color? dotColor;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final foreground = selected ? p.primaryText : p.ink;
    return Semantics(
      button: true,
      selected: selected,
      label: '$label, $count ${pluralize(count, 'home')}',
      child: PressableScale(
        pressedScale: 0.95,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          decoration: ShapeDecoration(
            color: selected ? p.primaryFill : p.surface,
            shape: StadiumBorder(
              side: BorderSide(color: selected ? p.primaryFill : p.line),
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(13, 8, 6, 8),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (dotColor != null) ...[
                      Container(
                        width: 7,
                        height: 7,
                        decoration: BoxDecoration(
                          color: selected ? p.primaryText : dotColor,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 6),
                    ],
                    Text(
                      label,
                      style: TextStyle(
                        fontFamily: 'Manrope',
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        height: 1.2,
                        color: foreground,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      constraints: const BoxConstraints(minWidth: 21),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 3,
                      ),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: selected
                            ? Colors.white.withValues(alpha: 0.16)
                            : p.creamDeep,
                        borderRadius: BorderRadius.circular(100),
                      ),
                      child: Text(
                        '$count',
                        style: TextStyle(
                          fontFamily: 'Manrope',
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          height: 1.1,
                          color: selected ? p.primaryText : p.muted,
                        ),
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

class _AddHomeButton extends StatelessWidget {
  const _AddHomeButton({super.key, required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Semantics(
      button: true,
      label: 'Add a home',
      child: PressableScale(
        pressedScale: 0.94,
        child: Material(
          color: p.primaryFill,
          elevation: 6,
          shadowColor: (p.isDark ? Colors.black : PerchColors.pine).withValues(
            alpha: 0.45,
          ),
          borderRadius: BorderRadius.circular(19),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            splashColor: Colors.white.withValues(alpha: 0.14),
            highlightColor: Colors.white.withValues(alpha: 0.06),
            child: const SizedBox(
              height: 54,
              child: Padding(
                padding: EdgeInsets.fromLTRB(20, 0, 24, 0),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.add_rounded, size: 22, color: Color(0xFFFFFBF4)),
                    SizedBox(width: 7),
                    Text(
                      'Add home',
                      style: TextStyle(
                        fontFamily: 'Manrope',
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.1,
                        color: Color(0xFFFFFBF4),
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

class _EmptyState extends StatelessWidget {
  const _EmptyState({
    required this.onAdd,
    required this.onSample,
    required this.sampleBusy,
  });

  final VoidCallback onAdd;
  final VoidCallback onSample;
  final bool sampleBusy;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 10, 24, 24),
      child: Column(
        children: [
          const _HeroCollage(),
          const SizedBox(height: 20),
          Text(
            'Your next place\nstarts here.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Fraunces',
              fontSize: 31,
              fontWeight: FontWeight.w600,
              height: 1.08,
              letterSpacing: -0.7,
              color: p.ink,
            ),
          ),
          const SizedBox(height: 10),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 324),
            child: Text(
              'Keep every home you love in one calm place — photos, links, contacts, and where you stand.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Manrope',
                fontSize: 14,
                fontWeight: FontWeight.w500,
                height: 1.5,
                color: p.muted,
              ),
            ),
          ),
          const SizedBox(height: 22),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 320),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: onAdd,
                icon: const Icon(Icons.add_rounded, size: 21),
                label: const Text('Add your first home'),
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(54),
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: sampleBusy ? null : onSample,
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              foregroundColor: p.pine,
              textStyle: const TextStyle(
                fontFamily: 'Manrope',
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
              ),
            ),
            child: sampleBusy
                ? const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                      SizedBox(width: 8),
                      Text('Adding a sample…'),
                    ],
                  )
                : Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.auto_awesome_outlined,
                        size: 16,
                        color: p.terracotta,
                      ),
                      const SizedBox(width: 6),
                      const Flexible(child: Text('Explore with a sample home')),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

class _HeroCollage extends StatelessWidget {
  const _HeroCollage();

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return SizedBox(
      height: 232,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: 202,
            height: 202,
            decoration: BoxDecoration(
              color: p.pineSoft,
              shape: BoxShape.circle,
            ),
          ),
          Transform.translate(
            offset: const Offset(-4, 2),
            child: Transform.rotate(
              angle: -0.065,
              child: Container(
                width: 206,
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  color: p.surface,
                  borderRadius: BorderRadius.circular(23),
                  boxShadow: p.cardShadow,
                  border: p.isDark ? Border.all(color: p.line) : null,
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(17),
                  child: const AspectRatio(
                    aspectRatio: 4 / 3,
                    child: HousePhoto(
                      path: 'asset:assets/sample-cover.jpg',
                      alignment: Alignment.center,
                      cacheWidth: 640,
                      semanticLabel: 'A warmly lit modern home at dusk',
                    ),
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            right: 0,
            top: 34,
            child: Transform.rotate(
              angle: 0.055,
              child: Container(
                padding: const EdgeInsets.fromLTRB(9, 8, 12, 8),
                decoration: BoxDecoration(
                  color: p.surfaceElevated,
                  borderRadius: BorderRadius.circular(15),
                  border: p.isDark ? Border.all(color: p.line) : null,
                  boxShadow: const <BoxShadow>[
                    BoxShadow(
                      color: Color(0x280A140F),
                      blurRadius: 16,
                      offset: Offset(0, 6),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 30,
                      height: 30,
                      decoration: BoxDecoration(
                        color: p.terracottaSoft,
                        shape: BoxShape.circle,
                      ),
                      alignment: Alignment.center,
                      child: Icon(
                        Icons.event_available_rounded,
                        size: 16,
                        color: p.terracottaDeep,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Tour booked',
                          style: TextStyle(
                            fontFamily: 'Manrope',
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            height: 1.2,
                            color: p.ink,
                          ),
                        ),
                        const SizedBox(height: 1),
                        Text(
                          'Sat · 10:30 AM',
                          style: TextStyle(
                            fontFamily: 'Manrope',
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                            height: 1.2,
                            color: p.muted,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            left: 0,
            bottom: 22,
            child: Transform.rotate(
              angle: -0.035,
              child: Container(
                padding: const EdgeInsets.fromLTRB(9, 8, 12, 8),
                decoration: BoxDecoration(
                  color: p.surfaceElevated,
                  borderRadius: BorderRadius.circular(15),
                  border: p.isDark ? Border.all(color: p.line) : null,
                  boxShadow: const <BoxShadow>[
                    BoxShadow(
                      color: Color(0x280A140F),
                      blurRadius: 16,
                      offset: Offset(0, 6),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const PerchMark(size: 27),
                    const SizedBox(width: 7),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'On your shortlist',
                          style: TextStyle(
                            fontFamily: 'Manrope',
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            height: 1.2,
                            color: p.ink,
                          ),
                        ),
                        const SizedBox(height: 1),
                        Text(
                          'Photos, links & notes',
                          style: TextStyle(
                            fontFamily: 'Manrope',
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                            height: 1.2,
                            color: p.muted,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _NoResultsState extends StatelessWidget {
  const _NoResultsState({
    required this.query,
    required this.status,
    required this.onClear,
  });

  final String query;
  final HouseStatus? status;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final String message;
    final shortQuery = query.length > 28 ? '${query.substring(0, 28)}…' : query;
    if (query.isNotEmpty && status != null) {
      message =
          'Nothing matches “$shortQuery” under ${status!.label}. Try another search or show all homes.';
    } else if (query.isNotEmpty) {
      message =
          'No homes match “$shortQuery”. Try fewer words, or search for an area or contact.';
    } else {
      message = 'No homes are marked ${status!.label} right now.';
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(28, 16, 28, 30),
      child: Column(
        children: [
          Container(
            width: 82,
            height: 82,
            decoration: BoxDecoration(
              color: p.creamDeep,
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: Icon(
              Icons.travel_explore_rounded,
              size: 35,
              color: p.muted,
            ),
          ),
          const SizedBox(height: 18),
          Text(
            'Nothing here just yet',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Fraunces',
              fontSize: 25,
              fontWeight: FontWeight.w600,
              height: 1.12,
              letterSpacing: -0.4,
              color: p.ink,
            ),
          ),
          const SizedBox(height: 8),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 310),
            child: Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Manrope',
                fontSize: 14,
                fontWeight: FontWeight.w500,
                height: 1.5,
                color: p.muted,
              ),
            ),
          ),
          const SizedBox(height: 18),
          OutlinedButton.icon(
            onPressed: onClear,
            icon: const Icon(Icons.filter_alt_off_rounded, size: 18),
            label: const Text('Show all homes'),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(0, 48),
              padding: const EdgeInsets.symmetric(horizontal: 20),
              textStyle: const TextStyle(
                fontFamily: 'Manrope',
                fontSize: 14,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LoadErrorState extends StatelessWidget {
  const _LoadErrorState({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.fromLTRB(28, 18, 28, 30),
      child: Column(
        children: [
          Container(
            width: 82,
            height: 82,
            decoration: BoxDecoration(
              color: p.terracottaSoft,
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: Icon(
              Icons.folder_off_outlined,
              size: 35,
              color: p.terracottaDeep,
            ),
          ),
          const SizedBox(height: 18),
          Text(
            'We couldn\'t open your homes',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Fraunces',
              fontSize: 25,
              fontWeight: FontWeight.w600,
              height: 1.12,
              letterSpacing: -0.4,
              color: p.ink,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Your saved file may be busy for a moment. Nothing has been lost — give it another try.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Manrope',
              fontSize: 14,
              fontWeight: FontWeight.w500,
              height: 1.5,
              color: p.muted,
            ),
          ),
          const SizedBox(height: 18),
          FilledButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh_rounded, size: 19),
            label: const Text('Try again'),
            style: FilledButton.styleFrom(minimumSize: const Size(0, 48)),
          ),
        ],
      ),
    );
  }
}

class _SortSheet extends StatelessWidget {
  const _SortSheet({required this.selected});

  final HouseSort selected;

  IconData _iconFor(HouseSort sort) => switch (sort) {
    HouseSort.newest => Icons.auto_awesome_rounded,
    HouseSort.recentlyUpdated => Icons.update_rounded,
    HouseSort.priceLowHigh => Icons.trending_up_rounded,
    HouseSort.priceHighLow => Icons.trending_down_rounded,
  };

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
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(
                  color: p.lineStrong,
                  borderRadius: BorderRadius.circular(100),
                ),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Sort homes',
                      style: TextStyle(
                        fontFamily: 'Fraunces',
                        fontSize: 25,
                        fontWeight: FontWeight.w600,
                        height: 1.1,
                        letterSpacing: -0.4,
                        color: p.ink,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    tooltip: 'Close',
                    icon: const Icon(Icons.close_rounded, size: 22),
                    style: IconButton.styleFrom(
                      backgroundColor: p.creamDeep,
                      foregroundColor: p.ink,
                      fixedSize: const Size(38, 38),
                      minimumSize: const Size(38, 38),
                      maximumSize: const Size(38, 38),
                      padding: EdgeInsets.zero,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              for (final sort in HouseSort.values)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Material(
                    color: sort == selected ? p.pineSoft : p.surface,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                      side: BorderSide(
                        color: sort == selected
                            ? p.pine.withValues(alpha: 0.35)
                            : p.line,
                      ),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: () {
                        PerchHaptics.selectionClick();
                        Navigator.of(context).pop(sort);
                      },
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 13,
                          vertical: 12,
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(
                                color: sort == selected
                                    ? p.primaryFill
                                    : p.cream,
                                shape: BoxShape.circle,
                              ),
                              alignment: Alignment.center,
                              child: Icon(
                                _iconFor(sort),
                                size: 18,
                                color: sort == selected
                                    ? p.primaryText
                                    : p.pine,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                sort.label,
                                style: TextStyle(
                                  fontFamily: 'Manrope',
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w700,
                                  color: p.ink,
                                ),
                              ),
                            ),
                            if (sort == selected)
                              Container(
                                width: 24,
                                height: 24,
                                decoration: BoxDecoration(
                                  color: p.primaryFill,
                                  shape: BoxShape.circle,
                                ),
                                alignment: Alignment.center,
                                child: Icon(
                                  Icons.check_rounded,
                                  size: 15,
                                  color: p.primaryText,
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
