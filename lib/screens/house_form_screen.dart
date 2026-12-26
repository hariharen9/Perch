import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../data/house_store.dart';
import '../data/perch_settings.dart';
import '../models/house.dart';
import '../services/reminder_service.dart';
import '../services/share_capture_service.dart';
import '../theme/perch_theme.dart';
import '../theme/status_style.dart';
import '../utils/formatters.dart';
import '../utils/geo.dart';
import '../utils/haptics.dart';
import '../utils/input_formatters.dart';
import '../utils/links.dart';
import '../utils/share_listing_parser.dart';
import '../widgets/house_photo.dart';
import '../widgets/perch_snack_bar.dart';
import '../widgets/dialogs.dart';
import '../widgets/tour_schedule_sheet.dart';

/// What the form returns to whichever screen opened it.
class HouseFormResult {
  const HouseFormResult({required this.house, required this.isNew});

  final House house;
  final bool isNew;
}

const int _kMaxPhotos = 12;

TextStyle _inputStyle(BuildContext context) => TextStyle(
  fontFamily: 'Manrope',
  fontSize: 15,
  fontWeight: FontWeight.w600,
  height: 1.3,
  color: context.palette.ink,
);

class HouseFormScreen extends StatefulWidget {
  const HouseFormScreen({super.key, this.house, this.prefill});

  final House? house;

  /// Optional draft extracted from an Android share intent.
  final HousePrefill? prefill;

  @override
  State<HouseFormScreen> createState() => _HouseFormScreenState();
}

class _HouseFormScreenState extends State<HouseFormScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final GlobalKey _homeSectionKey = GlobalKey();
  final ImagePicker _picker = ImagePicker();

  late final TextEditingController _titleController;
  late final TextEditingController _addressController;
  late final TextEditingController _priceController;
  late final TextEditingController _bedsController;
  late final TextEditingController _bathsController;
  late final TextEditingController _areaController;
  late final TextEditingController _listingController;
  late final TextEditingController _mapsController;
  late final TextEditingController _contactNameController;
  late final TextEditingController _contactRoleController;
  late final TextEditingController _phoneController;
  late final TextEditingController _emailController;
  late final TextEditingController _notesController;
  late final TextEditingController _carpetController;
  late final TextEditingController _superBuiltUpController;
  late final TextEditingController _maintenanceController;

  late String _currency;
  late HouseStatus _status;
  late String _vastu;
  bool? _waterSupply;
  bool? _powerBackup;
  bool? _coveredParking;
  bool? _lift;
  bool? _gatedSociety;
  DateTime? _tourDateTime;
  int? _tourReminderMinutes;

  /// Ordered gallery: existing stored paths plus newly picked local paths.
  final List<String> _photos = <String>[];
  final Set<String> _pendingPhotos = <String>{};
  final List<String> _photosToDelete = <String>[];

  bool _dirty = false;
  bool _saving = false;
  bool _allowPop = false;
  bool _showIdentityError = false;
  bool _discardDialogOpen = false;
  bool _enrichingShare = false;
  HousePrefill? _activePrefill;
  AutovalidateMode _autovalidate = AutovalidateMode.disabled;

  bool get _isEditing => widget.house != null;

  List<TextEditingController> get _controllers => <TextEditingController>[
    _titleController,
    _addressController,
    _priceController,
    _bedsController,
    _bathsController,
    _areaController,
    _listingController,
    _mapsController,
    _contactNameController,
    _contactRoleController,
    _phoneController,
    _emailController,
    _notesController,
    _carpetController,
    _superBuiltUpController,
    _maintenanceController,
  ];

  @override
  void initState() {
    super.initState();
    final existing = widget.house;
    final prefill = existing == null ? widget.prefill : null;
    _activePrefill = prefill;
    final preferredCurrency = SettingsScope.read(context).currency;
    final rawCurrency = existing?.currency ?? prefill?.currency;
    _currency = rawCurrency != null && kSupportedCurrencies.contains(rawCurrency)
        ? rawCurrency
        : preferredCurrency;

    final startPrice = existing?.price ?? prefill?.price;
    final startBeds = existing?.beds ?? prefill?.beds;
    final startBaths = existing?.baths ?? prefill?.baths;
    final startArea = existing?.areaSqft ?? prefill?.areaSqft;
    final checklist =
        existing?.checklist ?? prefill?.checklist ?? const HouseChecklist();

    _titleController = TextEditingController(
      text: existing?.title ?? prefill?.title ?? '',
    );
    _addressController = TextEditingController(
      text: existing?.address ?? prefill?.address ?? '',
    );
    _priceController = TextEditingController(
      text: startPrice != null
          ? groupDigits(startPrice.toString(), indian: _currency == '₹')
          : '',
    );
    _bedsController = TextEditingController(
      text: startBeds != null ? formatSpecNumber(startBeds) : '',
    );
    _bathsController = TextEditingController(
      text: startBaths != null ? formatSpecNumber(startBaths) : '',
    );
    _areaController = TextEditingController(
      text: startArea != null ? groupDigits(startArea.toString()) : '',
    );
    _listingController = TextEditingController(
      text: existing?.listingUrl ?? prefill?.listingUrl ?? '',
    );
    _mapsController = TextEditingController(
      text: existing?.mapsUrl ?? prefill?.mapsUrl ?? '',
    );
    _contactNameController = TextEditingController(
      text: existing?.contactName ?? prefill?.contactName ?? '',
    );
    _contactRoleController = TextEditingController(
      text: existing?.contactRole ?? '',
    );
    _phoneController = TextEditingController(
      text: existing?.contactPhone ?? prefill?.contactPhone ?? '',
    );
    _emailController = TextEditingController(
      text: existing?.contactEmail ?? prefill?.contactEmail ?? '',
    );
    _notesController = TextEditingController(
      text: existing?.notes ?? prefill?.notes ?? '',
    );
    _carpetController = TextEditingController(
      text: checklist.carpetAreaSqft != null
          ? groupDigits(checklist.carpetAreaSqft.toString())
          : '',
    );
    _superBuiltUpController = TextEditingController(
      text: checklist.superBuiltUpAreaSqft != null
          ? groupDigits(checklist.superBuiltUpAreaSqft.toString())
          : '',
    );
    _maintenanceController = TextEditingController(
      text: checklist.monthlyMaintenance != null
          ? groupDigits(
              checklist.monthlyMaintenance.toString(),
              indian: _currency == '₹',
            )
          : '',
    );
    _vastu = checklist.vastu;
    _waterSupply = checklist.waterSupply;
    _powerBackup = checklist.powerBackup;
    _coveredParking = checklist.coveredParking;
    _lift = checklist.lift;
    _gatedSociety = checklist.gatedSociety;
    _tourDateTime = existing?.tourDateTime;
    _tourReminderMinutes = existing?.tourReminderMinutesBefore;

    _status = existing?.status ?? HouseStatus.saved;
    if (existing != null) {
      _photos.addAll(existing.photos);
    } else if (prefill != null && prefill.photoPaths.isNotEmpty) {
      for (final path in prefill.photoPaths.take(_kMaxPhotos)) {
        _photos.add(path);
        _pendingPhotos.add(path);
      }
      _dirty = true;
    }
    if (prefill != null && prefill.extractedFields.isNotEmpty) {
      _dirty = true;
    }

    for (final controller in _controllers) {
      controller.addListener(_onFieldChanged);
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _recoverLostPhotos();
      if (prefill != null && prefill.listingUrl.trim().isNotEmpty) {
        _enrichSharedListing(prefill);
      }
    });
  }

  Future<void> _enrichSharedListing(HousePrefill initial) async {
    if (!mounted) return;
    setState(() => _enrichingShare = true);
    final enriched = await ShareCaptureService.enrichFromUrl(initial);
    if (!mounted) return;

    void fillIfEmpty(TextEditingController c, String value) {
      if (c.text.trim().isEmpty && value.trim().isNotEmpty) {
        c.text = value.trim();
      }
    }

    setState(() {
      _enrichingShare = false;
      _activePrefill = enriched;
      fillIfEmpty(_titleController, enriched.title);
      fillIfEmpty(_addressController, enriched.address);
      if (_priceController.text.trim().isEmpty && enriched.price != null) {
        if (enriched.currency != null &&
            kSupportedCurrencies.contains(enriched.currency)) {
          _currency = enriched.currency!;
        }
        _priceController.text = groupDigits(
          enriched.price.toString(),
          indian: _currency == '₹',
        );
      }
      if (_bedsController.text.trim().isEmpty && enriched.beds != null) {
        _bedsController.text = formatSpecNumber(enriched.beds!);
      }
      if (_bathsController.text.trim().isEmpty && enriched.baths != null) {
        _bathsController.text = formatSpecNumber(enriched.baths!);
      }
      if (_areaController.text.trim().isEmpty && enriched.areaSqft != null) {
        _areaController.text = groupDigits(enriched.areaSqft.toString());
      }
      fillIfEmpty(_contactNameController, enriched.contactName);
      fillIfEmpty(_phoneController, enriched.contactPhone);
      fillIfEmpty(_emailController, enriched.contactEmail);
      if (_vastu.isEmpty && enriched.checklist.vastu.isNotEmpty) {
        _vastu = enriched.checklist.vastu;
      }
      _waterSupply ??= enriched.checklist.waterSupply;
      _powerBackup ??= enriched.checklist.powerBackup;
      _coveredParking ??= enriched.checklist.coveredParking;
      _lift ??= enriched.checklist.lift;
      _gatedSociety ??= enriched.checklist.gatedSociety;

      for (final path in enriched.photoPaths) {
        if (_photos.length >= _kMaxPhotos) break;
        if (!_photos.contains(path)) {
          _photos.add(path);
          _pendingPhotos.add(path);
        }
      }
      if (enriched.extractedFields.isNotEmpty) _dirty = true;
    });
  }

  @override
  void dispose() {
    for (final controller in _controllers) {
      controller
        ..removeListener(_onFieldChanged)
        ..dispose();
    }
    super.dispose();
  }

  void _onFieldChanged() {
    final shouldClearIdentityError =
        _showIdentityError &&
        (_titleController.text.trim().isNotEmpty ||
            _addressController.text.trim().isNotEmpty);
    if (!_dirty || shouldClearIdentityError) {
      if (!mounted) return;
      setState(() {
        _dirty = true;
        if (shouldClearIdentityError) _showIdentityError = false;
      });
    }
  }

  Future<void> _recoverLostPhotos() async {
    try {
      final response = await _picker.retrieveLostData();
      if (response.isEmpty) return;
      final files = <XFile>[
        ...?response.files,
        if (response.file != null) response.file!,
      ];
      if (files.isNotEmpty && mounted) _addPickedFiles(files);
    } catch (_) {
      // Lost-data recovery is Android-only and best-effort.
    }
  }

  // ---------------------------------------------------------------------------
  // Photos
  // ---------------------------------------------------------------------------

  Future<void> _showAddPhotoSheet() async {
    FocusScope.of(context).unfocus();
    if (_photos.length >= _kMaxPhotos) {
      showPerchSnackBar(
        context,
        'You can add up to $_kMaxPhotos photos per home.',
        icon: Icons.info_outline_rounded,
        iconColor: const Color(0xFFF3B18E),
      );
      return;
    }
    final source = await showModalBottomSheet<_PhotoSource>(
      context: context,
      barrierColor: const Color(0x66101814),
      builder: (_) => const _PhotoSourceSheet(),
    );
    if (source == null || !mounted) return;
    await _pickPhotos(source);
  }

  Future<void> _pickPhotos(_PhotoSource source) async {
    try {
      if (source == _PhotoSource.gallery) {
        final remaining = _kMaxPhotos - _photos.length;
        final files = await _picker.pickMultiImage(
          maxWidth: 1800,
          maxHeight: 1800,
          imageQuality: 82,
          limit: remaining,
        );
        if (!mounted) return;
        _addPickedFiles(files);
      } else {
        final file = await _picker.pickImage(
          source: ImageSource.camera,
          maxWidth: 1800,
          maxHeight: 1800,
          imageQuality: 84,
          preferredCameraDevice: CameraDevice.rear,
        );
        if (!mounted || file == null) return;
        _addPickedFiles(<XFile>[file]);
      }
    } on PlatformException catch (error) {
      if (!mounted) return;
      final denied =
          error.code.contains('access_denied') ||
          error.code.contains('photo_access_denied') ||
          error.code.contains('camera_access_denied');
      showPerchSnackBar(
        context,
        denied
            ? 'Photo access is off. Allow it in Settings to add photos.'
            : 'Couldn\'t open your photos. Please try again.',
        icon: Icons.photo_outlined,
        iconColor: const Color(0xFFF3B18E),
      );
    } catch (_) {
      if (!mounted) return;
      showPerchSnackBar(
        context,
        'Couldn\'t open your photos. Please try again.',
        icon: Icons.photo_outlined,
        iconColor: const Color(0xFFF3B18E),
      );
    }
  }

  void _addPickedFiles(List<XFile> files) {
    if (files.isEmpty) return;
    final remaining = _kMaxPhotos - _photos.length;
    if (remaining <= 0) {
      showPerchSnackBar(
        context,
        'You can add up to $_kMaxPhotos photos per home.',
        icon: Icons.info_outline_rounded,
        iconColor: const Color(0xFFF3B18E),
      );
      return;
    }

    final fresh = <String>[];
    for (final file in files) {
      final path = file.path;
      if (path.trim().isEmpty) continue;
      if (_photos.contains(path) || fresh.contains(path)) continue;
      fresh.add(path);
    }
    final accepted = fresh.take(remaining).toList(growable: false);
    if (accepted.isEmpty) return;

    setState(() {
      for (final path in accepted) {
        _photos.add(path);
        _pendingPhotos.add(path);
      }
      _dirty = true;
    });

    if (fresh.length > accepted.length) {
      showPerchSnackBar(
        context,
        'Kept the first ${accepted.length} — up to $_kMaxPhotos photos per home.',
        icon: Icons.info_outline_rounded,
        iconColor: const Color(0xFFF3B18E),
      );
    }
  }

  void _makeCover(int index) {
    if (index <= 0 || index >= _photos.length) return;
    PerchHaptics.selectionClick();
    setState(() {
      final path = _photos.removeAt(index);
      _photos.insert(0, path);
      _dirty = true;
    });
  }

  void _removePhoto(int index) {
    if (index < 0 || index >= _photos.length) return;
    PerchHaptics.light();
    setState(() {
      final path = _photos.removeAt(index);
      final wasPending = _pendingPhotos.remove(path);
      if (!wasPending && !path.startsWith('asset:')) {
        _photosToDelete.add(path);
      }
      _dirty = true;
    });
  }

  Widget _buildPhotoStrip() {
    return SizedBox(
      height: 104,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.only(top: 4, bottom: 4),
        itemCount: _photos.length + (_photos.length < _kMaxPhotos ? 1 : 0),
        separatorBuilder: (_, _) => const SizedBox(width: 10),
        itemBuilder: (context, index) {
          if (index == _photos.length) {
            return _AddPhotoTile(
              key: const ValueKey<String>('add_photo_tile'),
              expanded: _photos.isEmpty,
              onTap: _showAddPhotoSheet,
            );
          }
          final path = _photos[index];
          return _FormPhotoTile(
            key: ValueKey<String>('form_photo_$index'),
            path: path,
            index: index,
            isCover: index == 0,
            onMakeCover: index == 0 ? null : () => _makeCover(index),
            onRemove: () => _removePhoto(index),
          );
        },
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Links & validation
  // ---------------------------------------------------------------------------

  Future<void> _pasteInto(
    TextEditingController controller, {
    required bool preferUrl,
  }) async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final raw = data?.text?.trim() ?? '';
    if (!mounted) return;
    if (raw.isEmpty) {
      showPerchSnackBar(
        context,
        'Your clipboard is empty.',
        icon: Icons.content_paste_off_outlined,
        iconColor: const Color(0xFFF3B18E),
      );
      return;
    }
    final value = preferUrl ? (extractFirstUrl(raw) ?? raw) : raw;
    PerchHaptics.selectionClick();
    controller.value = TextEditingValue(
      text: value,
      selection: TextSelection.collapsed(offset: value.length),
    );
  }

  String? _validateListing(String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return null;
    final candidate = extractFirstUrl(text) ?? text;
    if (!looksLikeWebLinkInput(candidate)) {
      return 'Enter a full link, like 99acres.com/123';
    }
    return null;
  }

  String? _validatePhone(String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return null;
    if (!hasEnoughPhoneDigits(text)) return 'Check this phone number';
    return null;
  }

  /// Re-groups the price as the user switches currency, so rupees read
  /// 1,25,00,000 while dollars read 125,000.
  void _reformatPriceFor(String symbol) {
    final digits = _priceController.text.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isEmpty) return;
    final formatted = groupDigits(digits, indian: symbol == '₹');
    _priceController.value = TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }

  String? _validateEmail(String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return null;
    if (!isValidEmail(text)) return 'Check this email address';
    return null;
  }

  int? _parsePrice() {
    final digits = _priceController.text.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isEmpty) return null;
    final value = int.tryParse(digits);
    return value != null && value > 0 ? value : null;
  }

  num? _parsePositiveNumber(TextEditingController controller) {
    final text = controller.text.trim();
    if (text.isEmpty) return null;
    final value = num.tryParse(text);
    return value != null && value > 0 ? value : null;
  }

  int? _parseDigits(TextEditingController controller) {
    final digits = controller.text.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isEmpty) return null;
    final value = int.tryParse(digits);
    return value != null && value > 0 ? value : null;
  }

  bool? _cycleTriState(bool? current) {
    if (current == null) return true;
    if (current == true) return false;
    return null;
  }

  int? _parseArea() => _parseDigits(_areaController);

  // ---------------------------------------------------------------------------
  // Save & leave
  // ---------------------------------------------------------------------------

  Future<bool> _confirmDiscard() async {
    if (_discardDialogOpen) return false;
    _discardDialogOpen = true;
    FocusManager.instance.primaryFocus?.unfocus();
    final leave = await confirmDiscardDraft(context);
    _discardDialogOpen = false;
    return leave;
  }

  Future<void> _handlePopAttempt(bool didPop, Object? result) async {
    if (didPop) return;
    final leave = await _confirmDiscard();
    if (!leave || !mounted) return;
    setState(() => _allowPop = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Navigator.of(context).pop();
    });
  }

  Future<void> _save() async {
    if (_saving) return;
    FocusManager.instance.primaryFocus?.unfocus();

    final noIdentity =
        _titleController.text.trim().isEmpty &&
        _addressController.text.trim().isEmpty;
    final formValid = _formKey.currentState?.validate() ?? false;

    if (noIdentity || !formValid) {
      setState(() {
        _showIdentityError = noIdentity;
        _autovalidate = AutovalidateMode.onUserInteraction;
      });
      PerchHaptics.light();
      showPerchSnackBar(
        context,
        noIdentity
            ? 'Give this home a name or an address so you can spot it later.'
            : 'Almost there — check the highlighted details.',
        icon: Icons.info_outline_rounded,
        iconColor: const Color(0xFFF3B18E),
      );
      if (noIdentity) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          final sectionContext = _homeSectionKey.currentContext;
          if (sectionContext != null && mounted) {
            Scrollable.ensureVisible(
              sectionContext,
              duration: const Duration(milliseconds: 280),
              curve: Curves.easeOutCubic,
              alignment: 0.04,
            );
          }
        });
      }
      return;
    }

    setState(() => _saving = true);

    final existing = widget.house;
    final now = DateTime.now();
    final listingInput = _listingController.text.trim();
    final listingUrl = listingInput.isEmpty
        ? ''
        : normalizeWebUrl(extractFirstUrl(listingInput) ?? listingInput);
    final mapsUrl = normalizeMapsInput(_mapsController.text);
    final coordsFromLink = parseCoordsFromMapsUrl(_mapsController.text);
    final nextLat = coordsFromLink?.lat ?? existing?.latitude;
    final nextLng = coordsFromLink?.lng ?? existing?.longitude;

    final draft = House(
      id: existing?.id ?? House.newId(),
      title: _titleController.text.trim(),
      address: _addressController.text.trim(),
      price: _parsePrice(),
      currency: _currency,
      beds: _parsePositiveNumber(_bedsController),
      baths: _parsePositiveNumber(_bathsController),
      areaSqft: _parseArea(),
      listingUrl: listingUrl,
      mapsUrl: mapsUrl,
      contactName: _contactNameController.text.trim(),
      contactRole: _contactRoleController.text.trim(),
      contactPhone: _phoneController.text.trim(),
      contactEmail: _emailController.text.trim(),
      notes: _notesController.text.trim(),
      status: _status,
      photos: const <String>[],
      checklist: HouseChecklist(
        vastu: _vastu,
        waterSupply: _waterSupply,
        powerBackup: _powerBackup,
        coveredParking: _coveredParking,
        lift: _lift,
        gatedSociety: _gatedSociety,
        carpetAreaSqft: _parseDigits(_carpetController),
        superBuiltUpAreaSqft: _parseDigits(_superBuiltUpController),
        monthlyMaintenance: _parseDigits(_maintenanceController),
      ),
      tourDateTime: _tourDateTime,
      tourReminderMinutesBefore: _tourDateTime == null
          ? null
          : _tourReminderMinutes,
      latitude: nextLat,
      longitude: nextLng,
      createdAt: existing?.createdAt ?? now,
      updatedAt: now,
    );

    try {
      final saved = await HouseStoreScope.read(context).saveHouse(
        house: draft,
        orderedPhotos: List<String>.of(_photos),
        pendingPhotoPaths: Set<String>.of(_pendingPhotos),
        photosToDelete: List<String>.of(_photosToDelete),
      );
      if (!mounted) return;
      PerchHaptics.medium();
      setState(() {
        _saving = false;
        _dirty = false;
        _allowPop = true;
      });
      Navigator.of(context)
          .pop(HouseFormResult(house: saved, isNew: existing == null));
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      PerchHaptics.light();
      showPerchSnackBar(
        context,
        'Couldn\'t save this home. Check your storage and try again.',
        icon: Icons.error_outline_rounded,
        iconColor: const Color(0xFFF3B18E),
      );
    }
  }

  // ---------------------------------------------------------------------------
  // Build
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final title = _isEditing ? 'Edit home' : 'Add a home';

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: context.palette.systemBars,
      child: PopScope<Object?>(
        canPop: !_dirty || _allowPop,
        onPopInvokedWithResult: _handlePopAttempt,
        child: Scaffold(
          backgroundColor: context.palette.cream,
          appBar: AppBar(
            backgroundColor: context.palette.cream,
            leadingWidth: 60,
            leading: Padding(
              padding: const EdgeInsets.only(left: 12),
              child: Center(
                child: Tooltip(
                  message: 'Close form',
                  child: Semantics(
                    button: true,
                    label: _isEditing
                        ? 'Close edit form'
                        : 'Close add home form',
                    child: Material(
                      color: context.palette.surface,
                      shape: CircleBorder(
                        side: BorderSide(color: context.palette.line),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: () => Navigator.of(context).maybePop(),
                        customBorder: const CircleBorder(),
                        child: SizedBox(
                          width: 42,
                          height: 42,
                          child: Icon(
                            Icons.close_rounded,
                            size: 22,
                            color: context.palette.ink,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            title: Text(title),
            actions: const <Widget>[SizedBox(width: 58)],
          ),
          body: Form(
            key: _formKey,
            autovalidateMode: _autovalidate,
            child: SingleChildScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 38),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    _isEditing
                        ? 'Keep this home up to date.'
                        : 'Let\'s remember this one.',
                    style: TextStyle(
                      fontFamily: 'Fraunces',
                      fontSize: 30,
                      fontWeight: FontWeight.w600,
                      height: 1.08,
                      letterSpacing: -0.7,
                      color: context.palette.ink,
                    ),
                  ),
                  const SizedBox(height: 7),
                  Text(
                    _isEditing
                        ? 'Update what changed — everything stays private on this device.'
                        : 'Start with a photo and a name. Add the rest whenever you like.',
                    style: TextStyle(
                      fontFamily: 'Manrope',
                      fontSize: 13.5,
                      fontWeight: FontWeight.w500,
                      height: 1.45,
                      color: context.palette.muted,
                    ),
                  ),
                  const SizedBox(height: 26),
                  if (_activePrefill != null) ...[
                    _SmartCaptureBanner(
                      prefill: _activePrefill!,
                      enriching: _enrichingShare,
                    ),
                    const SizedBox(height: 18),
                  ],
                  _FormSection(
                    title: 'Photos',
                    icon: Icons.photo_camera_outlined,
                    trailing: '${_photos.length}/$_kMaxPhotos',
                    subtitle: _photos.isEmpty
                        ? 'A cover photo makes your list easy to scan.'
                        : 'Tap a photo to make it the cover.',
                    child: _buildPhotoStrip(),
                  ),
                  const SizedBox(height: 26),
                  _FormSection(
                    key: _homeSectionKey,
                    title: 'The home',
                    icon: Icons.cottage_outlined,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        TextFormField(
                          key: const ValueKey<String>('field_title'),
                          controller: _titleController,
                          textCapitalization: TextCapitalization.words,
                          textInputAction: TextInputAction.next,
                          style: _inputStyle(context),
                          decoration: InputDecoration(
                            labelText: 'Home name',
                            hintText: 'e.g. Mango Tree Villa',
                            prefixIcon: const Icon(
                              Icons.home_work_outlined,
                              size: 20,
                            ),
                            errorText: _showIdentityError
                                ? 'Add a name or an address so you can recognize this home.'
                                : null,
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          key: const ValueKey<String>('field_address'),
                          controller: _addressController,
                          textCapitalization: TextCapitalization.words,
                          keyboardType: TextInputType.streetAddress,
                          textInputAction: TextInputAction.next,
                          maxLines: 2,
                          minLines: 1,
                          style: _inputStyle(context),
                          decoration: const InputDecoration(
                            labelText: 'Address',
                            hintText: 'Street, area, city',
                            prefixIcon: Icon(
                              Icons.location_on_outlined,
                              size: 20,
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _CurrencyPicker(
                              value: _currency,
                              onChanged: (value) {
                                if (value == _currency) return;
                                PerchHaptics.selectionClick();
                                setState(() {
                                  _currency = value;
                                  _dirty = true;
                                  _reformatPriceFor(value);
                                });
                              },
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: TextFormField(
                                key: const ValueKey<String>('field_price'),
                                controller: _priceController,
                                keyboardType: TextInputType.number,
                                textInputAction: TextInputAction.next,
                                style: _inputStyle(context),
                                inputFormatters: <TextInputFormatter>[
                                  GroupedNumberInputFormatter(
                                    maxDigits: 12,
                                    indian: _currency == '₹',
                                  ),
                                ],
                                decoration: InputDecoration(
                                  labelText: 'Price',
                                  hintText: _currency == '₹'
                                      ? '1,25,00,000'
                                      : '685,000',
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: TextFormField(
                                key: const ValueKey<String>('field_beds'),
                                controller: _bedsController,
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                      decimal: true,
                                    ),
                                textInputAction: TextInputAction.next,
                                style: _inputStyle(context),
                                inputFormatters: const <TextInputFormatter>[
                                  SmallDecimalInputFormatter(),
                                ],
                                decoration: const InputDecoration(
                                  labelText: 'Beds',
                                  hintText: '3',
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: TextFormField(
                                key: const ValueKey<String>('field_baths'),
                                controller: _bathsController,
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                      decimal: true,
                                    ),
                                textInputAction: TextInputAction.next,
                                style: _inputStyle(context),
                                inputFormatters: const <TextInputFormatter>[
                                  SmallDecimalInputFormatter(),
                                ],
                                decoration: const InputDecoration(
                                  labelText: 'Baths',
                                  hintText: '2',
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              flex: 1,
                              child: TextFormField(
                                key: const ValueKey<String>('field_area'),
                                controller: _areaController,
                                keyboardType: TextInputType.number,
                                textInputAction: TextInputAction.next,
                                style: _inputStyle(context),
                                inputFormatters: const <TextInputFormatter>[
                                  GroupedNumberInputFormatter(maxDigits: 7),
                                ],
                                decoration: const InputDecoration(
                                  labelText: 'Sq ft',
                                  hintText: '1,720',
                                ),
                              ),
                            ),
                          ],
                        ),
                        ValueListenableBuilder<TextEditingValue>(
                          valueListenable: _priceController,
                          builder: (context, _, _) {
                            return ValueListenableBuilder<TextEditingValue>(
                              valueListenable: _areaController,
                              builder: (context, _, _) {
                                final meta = formatPriceMeta(
                                  _parsePrice(),
                                  _parseArea(),
                                  _currency,
                                );
                                if (meta.isEmpty) {
                                  return const SizedBox.shrink();
                                }
                                return Padding(
                                  padding: const EdgeInsets.only(top: 10),
                                  child: Row(
                                    children: [
                                      Icon(
                                        Icons.insights_outlined,
                                        size: 15,
                                        color: context.palette.pine,
                                      ),
                                      const SizedBox(width: 6),
                                      Flexible(
                                        child: Text(
                                          meta,
                                          style: TextStyle(
                                            fontFamily: 'Manrope',
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w700,
                                            height: 1.2,
                                            color: context.palette.pine,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              },
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 26),
                  _FormSection(
                    title: 'Links',
                    icon: Icons.link_rounded,
                    subtitle: 'Your listing page and Google Maps. Paste a Maps link, or simply type the place.',
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _LinkFormField(
                          key: const ValueKey<String>('field_listing'),
                          controller: _listingController,
                          label: 'Listing link',
                          hint: '99acres.com/… or any listing URL',
                          icon: Icons.open_in_new_rounded,
                          validator: _validateListing,
                          onPaste: () =>
                              _pasteInto(_listingController, preferUrl: true),
                        ),
                        const SizedBox(height: 12),
                        _LinkFormField(
                          key: const ValueKey<String>('field_maps'),
                          controller: _mapsController,
                          label: 'Maps link or address',
                          hint: 'maps.app.goo.gl/… or Indiranagar, Bengaluru',
                          icon: Icons.map_outlined,
                          onPaste: () =>
                              _pasteInto(_mapsController, preferUrl: false),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 26),
                  _FormSection(
                    title: 'Where you stand',
                    icon: Icons.flag_outlined,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final status in HouseStatus.values)
                              _StatusChoice(
                                status: status,
                                selected: status == _status,
                                onTap: () {
                                  if (_status == status) return;
                                  PerchHaptics.selectionClick();
                                  setState(() {
                                    _status = status;
                                    _dirty = true;
                                  });
                                },
                              ),
                          ],
                        ),
                        const SizedBox(height: 11),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Padding(
                              padding: const EdgeInsets.only(top: 1),
                              child: Icon(
                                _status.icon,
                                size: 15,
                                color: _status.color,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                '${_status.blurb}. You can move stages anytime from the progress tracker.',
                                style: TextStyle(
                                  fontFamily: 'Manrope',
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                  height: 1.4,
                                  color: context.palette.muted,
                                ),
                              ),
                            ),
                          ],
                        ),
                        if (_status == HouseStatus.tourBooked ||
                            _tourDateTime != null) ...[
                          const SizedBox(height: 12),
                          Material(
                            color: _tourDateTime != null
                                ? context.palette.terracottaSoft
                                : context.palette.surface,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                              side: BorderSide(
                                color: _tourDateTime != null
                                    ? context.palette.terracottaDeep.withValues(
                                        alpha: 0.25,
                                      )
                                    : context.palette.line,
                              ),
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: InkWell(
                              onTap: () async {
                                FocusScope.of(context).unfocus();
                                final store = HouseStoreScope.read(context);
                                final title =
                                    _titleController.text.trim().isNotEmpty
                                    ? _titleController.text.trim()
                                    : (_addressController.text.trim().isNotEmpty
                                          ? _addressController.text.trim()
                                          : 'This home');
                                final result = await showTourScheduleSheet(
                                  context,
                                  houseTitle: title,
                                  initialDateTime: _tourDateTime,
                                  initialReminderMinutes: _tourReminderMinutes,
                                );
                                if (result == null || !mounted) return;
                                if (result.tourDateTime != null &&
                                    result.reminderMinutesBefore != null) {
                                  await store.reminders.requestPermission();
                                }
                                if (!mounted) return;
                                setState(() {
                                  _tourDateTime = result.tourDateTime;
                                  _tourReminderMinutes =
                                      result.reminderMinutesBefore;
                                  _dirty = true;
                                });
                              },
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 13,
                                  vertical: 11,
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      _tourDateTime != null
                                          ? Icons.event_available_rounded
                                          : Icons.calendar_today_outlined,
                                      size: 18,
                                      color: _tourDateTime != null
                                          ? context.palette.terracottaDeep
                                          : context.palette.pine,
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Text(
                                        _tourDateTime != null
                                            ? '${formatTourDateTime(_tourDateTime!)} · ${reminderLeadLabel(_tourReminderMinutes)}'
                                            : 'Set visit date & reminder',
                                        style: TextStyle(
                                          fontFamily: 'Manrope',
                                          fontSize: 13,
                                          fontWeight: FontWeight.w700,
                                          color: context.palette.ink,
                                        ),
                                      ),
                                    ),
                                    Icon(
                                      Icons.chevron_right_rounded,
                                      size: 19,
                                      color: context.palette.muted,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 26),
                  _FormSection(
                    title: 'Property checklist',
                    icon: Icons.fact_check_outlined,
                    subtitle: 'Tap essentials to cycle: Not set → Yes → No.',
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            _TriStateChip(
                              label: '24×7 water',
                              icon: Icons.water_drop_outlined,
                              value: _waterSupply,
                              onTap: () {
                                PerchHaptics.selectionClick();
                                setState(() {
                                  _waterSupply = _cycleTriState(_waterSupply);
                                  _dirty = true;
                                });
                              },
                            ),
                            _TriStateChip(
                              label: 'Power backup',
                              icon: Icons.bolt_outlined,
                              value: _powerBackup,
                              onTap: () {
                                PerchHaptics.selectionClick();
                                setState(() {
                                  _powerBackup = _cycleTriState(_powerBackup);
                                  _dirty = true;
                                });
                              },
                            ),
                            _TriStateChip(
                              label: 'Covered parking',
                              icon: Icons.local_parking_rounded,
                              value: _coveredParking,
                              onTap: () {
                                PerchHaptics.selectionClick();
                                setState(() {
                                  _coveredParking = _cycleTriState(
                                    _coveredParking,
                                  );
                                  _dirty = true;
                                });
                              },
                            ),
                            _TriStateChip(
                              label: 'Lift',
                              icon: Icons.elevator_outlined,
                              value: _lift,
                              onTap: () {
                                PerchHaptics.selectionClick();
                                setState(() {
                                  _lift = _cycleTriState(_lift);
                                  _dirty = true;
                                });
                              },
                            ),
                            _TriStateChip(
                              label: 'Gated society',
                              icon: Icons.security_outlined,
                              value: _gatedSociety,
                              onTap: () {
                                PerchHaptics.selectionClick();
                                setState(() {
                                  _gatedSociety = _cycleTriState(_gatedSociety);
                                  _dirty = true;
                                });
                              },
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'Vastu facing',
                          style: TextStyle(
                            fontFamily: 'Manrope',
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: context.palette.muted,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 7,
                          runSpacing: 7,
                          children: [
                            for (final dir in kVastuDirections)
                              _VastuChip(
                                label: dir,
                                selected: _vastu == dir,
                                onTap: () {
                                  PerchHaptics.selectionClick();
                                  setState(() {
                                    _vastu = _vastu == dir ? '' : dir;
                                    _dirty = true;
                                  });
                                },
                              ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: TextFormField(
                                key: const ValueKey<String>(
                                  'field_carpet_area',
                                ),
                                controller: _carpetController,
                                keyboardType: TextInputType.number,
                                textInputAction: TextInputAction.next,
                                style: _inputStyle(context),
                                inputFormatters: const <TextInputFormatter>[
                                  GroupedNumberInputFormatter(maxDigits: 7),
                                ],
                                decoration: const InputDecoration(
                                  labelText: 'Carpet (sq ft)',
                                  hintText: '1,380',
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: TextFormField(
                                key: const ValueKey<String>('field_sbu_area'),
                                controller: _superBuiltUpController,
                                keyboardType: TextInputType.number,
                                textInputAction: TextInputAction.next,
                                style: _inputStyle(context),
                                inputFormatters: const <TextInputFormatter>[
                                  GroupedNumberInputFormatter(maxDigits: 7),
                                ],
                                decoration: const InputDecoration(
                                  labelText: 'Super built-up',
                                  hintText: '1,720',
                                ),
                              ),
                            ),
                          ],
                        ),
                        ValueListenableBuilder<TextEditingValue>(
                          valueListenable: _carpetController,
                          builder: (context, _, _) {
                            return ValueListenableBuilder<TextEditingValue>(
                              valueListenable: _superBuiltUpController,
                              builder: (context, _, _) {
                                final ratio = HouseChecklist(
                                  carpetAreaSqft: _parseDigits(
                                    _carpetController,
                                  ),
                                  superBuiltUpAreaSqft: _parseDigits(
                                    _superBuiltUpController,
                                  ),
                                ).carpetRatioPercent;
                                if (ratio == null) {
                                  return const SizedBox.shrink();
                                }
                                return Padding(
                                  padding: const EdgeInsets.only(top: 8),
                                  child: Text(
                                    '$ratio% carpet efficiency',
                                    style: TextStyle(
                                      fontFamily: 'Manrope',
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: context.palette.pine,
                                    ),
                                  ),
                                );
                              },
                            );
                          },
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          key: const ValueKey<String>('field_maintenance'),
                          controller: _maintenanceController,
                          keyboardType: TextInputType.number,
                          textInputAction: TextInputAction.next,
                          style: _inputStyle(context),
                          inputFormatters: <TextInputFormatter>[
                            GroupedNumberInputFormatter(
                              maxDigits: 8,
                              indian: _currency == '₹',
                            ),
                          ],
                          decoration: InputDecoration(
                            labelText: 'Monthly maintenance',
                            hintText: _currency == '₹' ? '4,500' : '250',
                            prefixIcon: const Icon(
                              Icons.receipt_long_outlined,
                              size: 20,
                            ),
                            suffixText: '/mo',
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 26),
                  _FormSection(
                    title: 'Your contact',
                    icon: Icons.support_agent_outlined,
                    subtitle: 'The agent, seller, or anyone you\'re coordinating with.',
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        TextFormField(
                          key: const ValueKey<String>('field_contact_name'),
                          controller: _contactNameController,
                          textCapitalization: TextCapitalization.words,
                          textInputAction: TextInputAction.next,
                          style: _inputStyle(context),
                          decoration: const InputDecoration(
                            labelText: 'Contact name',
                            hintText: 'e.g. Ananya Iyer',
                            prefixIcon: Icon(
                              Icons.person_outline_rounded,
                              size: 20,
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          key: const ValueKey<String>('field_contact_role'),
                          controller: _contactRoleController,
                          textCapitalization: TextCapitalization.sentences,
                          textInputAction: TextInputAction.next,
                          style: _inputStyle(context),
                          decoration: const InputDecoration(
                            labelText: 'Role or agency',
                            hintText: 'e.g. Listing agent · Prestige Realty',
                            prefixIcon: Icon(Icons.badge_outlined, size: 20),
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          key: const ValueKey<String>('field_phone'),
                          controller: _phoneController,
                          keyboardType: TextInputType.phone,
                          textInputAction: TextInputAction.next,
                          style: _inputStyle(context),
                          validator: _validatePhone,
                          inputFormatters: <TextInputFormatter>[
                            FilteringTextInputFormatter.allow(
                              RegExp(r'[0-9+()\-\s]'),
                            ),
                            LengthLimitingTextInputFormatter(24),
                          ],
                          decoration: const InputDecoration(
                            labelText: 'Phone',
                            hintText: '+91 98450 12345',
                            prefixIcon: Icon(Icons.phone_outlined, size: 20),
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          key: const ValueKey<String>('field_email'),
                          controller: _emailController,
                          keyboardType: TextInputType.emailAddress,
                          autocorrect: false,
                          enableSuggestions: false,
                          textInputAction: TextInputAction.next,
                          style: _inputStyle(context),
                          validator: _validateEmail,
                          decoration: const InputDecoration(
                            labelText: 'Email',
                            hintText: 'name@email.com',
                            prefixIcon: Icon(
                              Icons.mail_outline_rounded,
                              size: 20,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 26),
                  _FormSection(
                    title: 'Notes',
                    icon: Icons.edit_note_rounded,
                    subtitle: 'Questions to ask, things you loved, red flags.',
                    child: TextFormField(
                      key: const ValueKey<String>('field_notes'),
                      controller: _notesController,
                      textCapitalization: TextCapitalization.sentences,
                      keyboardType: TextInputType.multiline,
                      maxLines: 6,
                      minLines: 4,
                      style: _inputStyle(context).copyWith(
                        height: 1.5,
                        fontWeight: FontWeight.w500,
                      ),
                      decoration: const InputDecoration(
                        labelText: 'Your notes',
                        hintText: 'Sunny kitchen, noisy road at rush hour… ask about the roof.',
                        alignLabelWithHint: true,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          bottomNavigationBar: _buildSaveBar(),
        ),
      ),
    );
  }

  Widget _buildSaveBar() {
    return Container(
      decoration: BoxDecoration(
        color: context.palette.cream,
        border: Border(
          top: BorderSide(color: context.palette.line.withValues(alpha: 0.8)),
        ),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x0D14261E),
            blurRadius: 18,
            offset: Offset(0, -6),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.only(bottom: 12),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
          child: SizedBox(
            height: 54,
            child: FilledButton.icon(
              key: const ValueKey<String>('save_home'),
              onPressed: _saving ? null : _save,
              icon: _saving
                  ? const SizedBox(
                      width: 19,
                      height: 19,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.2,
                        color: Color(0xFFFFFBF4),
                      ),
                    )
                  : const Icon(Icons.check_rounded, size: 21),
              label: Text(
                _saving
                    ? 'Saving…'
                    : _isEditing
                    ? 'Save changes'
                    : 'Save home',
              ),
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(54),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Form building blocks
// -----------------------------------------------------------------------------

class _FormSection extends StatelessWidget {
  const _FormSection({
    super.key,
    required this.title,
    required this.icon,
    required this.child,
    this.subtitle,
    this.trailing,
  });

  final String title;
  final IconData icon;
  final Widget child;
  final String? subtitle;
  final String? trailing;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                color: context.palette.pineSoft,
                borderRadius: BorderRadius.circular(10),
              ),
              alignment: Alignment.center,
              child: Icon(icon, size: 16, color: context.palette.pine),
            ),
            const SizedBox(width: 9),
            Expanded(
              child: Text(
                title,
                style: TextStyle(
                  fontFamily: 'Manrope',
                  fontSize: 14.5,
                  fontWeight: FontWeight.w800,
                  height: 1.2,
                  letterSpacing: 0.1,
                  color: context.palette.ink,
                ),
              ),
            ),
            if (trailing != null)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: context.palette.creamDeep,
                  borderRadius: BorderRadius.circular(100),
                ),
                child: Text(
                  trailing!,
                  style: TextStyle(
                    fontFamily: 'Manrope',
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    height: 1.2,
                    color: context.palette.muted,
                  ),
                ),
              ),
          ],
        ),
        if (subtitle != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(39, 4, 0, 0),
            child: Text(
              subtitle!,
              style: TextStyle(
                fontFamily: 'Manrope',
                fontSize: 12.5,
                fontWeight: FontWeight.w500,
                height: 1.42,
                color: context.palette.muted,
              ),
            ),
          ),
        const SizedBox(height: 12),
        child,
      ],
    );
  }
}

class _LinkFormField extends StatelessWidget {
  const _LinkFormField({
    super.key,
    required this.controller,
    required this.label,
    required this.hint,
    required this.icon,
    required this.onPaste,
    this.validator,
  });

  final TextEditingController controller;
  final String label;
  final String hint;
  final IconData icon;
  final VoidCallback onPaste;
  final FormFieldValidator<String>? validator;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      keyboardType: TextInputType.url,
      textInputAction: TextInputAction.next,
      autocorrect: false,
      enableSuggestions: false,
      validator: validator,
      style: _inputStyle(context),
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        prefixIcon: Icon(icon, size: 20),
        suffixIcon: Padding(
          padding: const EdgeInsets.only(right: 4),
          child: IconButton(
            onPressed: onPaste,
            tooltip: 'Paste',
            icon: const Icon(Icons.content_paste_rounded, size: 18),
            style: IconButton.styleFrom(
              backgroundColor: context.palette.cream,
              foregroundColor: context.palette.pine,
              fixedSize: const Size(38, 38),
              minimumSize: const Size(38, 38),
              maximumSize: const Size(38, 38),
              padding: EdgeInsets.zero,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(11),
              ),
            ),
          ),
        ),
        suffixIconConstraints: const BoxConstraints(
          minWidth: 48,
          minHeight: 46,
        ),
      ),
    );
  }
}

class _CurrencyPicker extends StatelessWidget {
  const _CurrencyPicker({required this.value, required this.onChanged});

  final String value;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 56,
      padding: const EdgeInsets.only(left: 13, right: 6),
      decoration: BoxDecoration(
        color: context.palette.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: context.palette.line),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: value,
          isDense: true,
          borderRadius: BorderRadius.circular(16),
          dropdownColor: context.palette.surface,
          icon: Padding(
            padding: EdgeInsets.only(left: 3),
            child: Icon(
              Icons.expand_more_rounded,
              size: 18,
              color: context.palette.muted,
            ),
          ),
          style: TextStyle(
            fontFamily: 'Manrope',
            fontSize: 17,
            fontWeight: FontWeight.w800,
            height: 1.2,
            color: context.palette.ink,
          ),
          items: [
            for (final symbol in kSupportedCurrencies)
              DropdownMenuItem<String>(value: symbol, child: Text(symbol)),
          ],
          onChanged: (selected) {
            if (selected != null) onChanged(selected);
          },
        ),
      ),
    );
  }
}

class _StatusChoice extends StatelessWidget {
  const _StatusChoice({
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
    final selectedFg = p.isDark ? const Color(0xFF0E1612) : Colors.white;
    return Semantics(
      button: true,
      selected: selected,
      label: '${status.label}: ${status.blurb}',
      child: Material(
        color: selected ? statusColor : p.surface,
        elevation: selected ? 1.5 : 0,
        shadowColor: statusColor.withValues(alpha: 0.4),
        shape: StadiumBorder(
          side: BorderSide(color: selected ? statusColor : p.line),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  selected ? Icons.check_rounded : status.icon,
                  size: 15,
                  color: selected ? selectedFg : statusColor,
                ),
                const SizedBox(width: 6),
                Text(
                  status.label,
                  style: TextStyle(
                    fontFamily: 'Manrope',
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    height: 1.2,
                    color: selected ? selectedFg : p.ink,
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

class _FormPhotoTile extends StatelessWidget {
  const _FormPhotoTile({
    super.key,
    required this.path,
    required this.index,
    required this.isCover,
    required this.onMakeCover,
    required this.onRemove,
  });

  final String path;
  final int index;
  final bool isCover;
  final VoidCallback? onMakeCover;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 100,
      height: 100,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Semantics(
            button: !isCover,
            label: isCover
                ? 'Cover photo'
                : 'Photo ${index + 1}. Double tap to make it the cover.',
            child: Tooltip(
              message: isCover ? 'Cover photo' : 'Make cover',
              child: Material(
                color: context.palette.creamDeep,
                borderRadius: BorderRadius.circular(18),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: onMakeCover,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      HousePhoto(
                        path: path,
                        cacheWidth: 300,
                        placeholderSeed: path.hashCode,
                      ),
                      if (isCover)
                        Positioned(
                          left: 6,
                          bottom: 6,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: context.palette.pine.withValues(alpha: 0.94),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.star_rounded,
                                  size: 11,
                                  color: Color(0xFFFFFBF4),
                                ),
                                SizedBox(width: 3),
                                Text(
                                  'Cover',
                                  style: TextStyle(
                                    fontFamily: 'Manrope',
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                    height: 1.15,
                                    color: Color(0xFFFFFBF4),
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
            ),
          ),
          Positioned(
            top: 0,
            right: 0,
            child: Tooltip(
              message: 'Remove photo',
              child: Material(
                color: Colors.transparent,
                shape: const CircleBorder(),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: onRemove,
                  customBorder: const CircleBorder(),
                  child: SizedBox(
                    width: 38,
                    height: 38,
                    child: Center(
                      child: Container(
                        width: 25,
                        height: 25,
                        decoration: BoxDecoration(
                          color: const Color(0xE61D2822),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.92),
                            width: 1.4,
                          ),
                        ),
                        alignment: Alignment.center,
                        child: const Icon(
                          Icons.close_rounded,
                          size: 15,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AddPhotoTile extends StatelessWidget {
  const _AddPhotoTile({super.key, required this.expanded, required this.onTap});

  final bool expanded;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: expanded ? 192 : 100,
      height: 100,
      child: CustomPaint(
        painter: const _DashedRRectPainter(
          color: Color(0xFFCEC5B7),
          radius: 18,
          strokeWidth: 1.5,
        ),
        child: Material(
          color: Colors.white.withValues(alpha: 0.45),
          borderRadius: BorderRadius.circular(18),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: expanded
                ? Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: context.palette.pineSoft,
                          shape: BoxShape.circle,
                        ),
                        alignment: Alignment.center,
                        child: Icon(
                          Icons.add_a_photo_outlined,
                          size: 19,
                          color: context.palette.pine,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Add photos',
                            style: TextStyle(
                              fontFamily: 'Manrope',
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              height: 1.2,
                              color: context.palette.ink,
                            ),
                          ),
                          SizedBox(height: 2),
                          Text(
                            'Gallery or camera',
                            style: TextStyle(
                              fontFamily: 'Manrope',
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                              height: 1.2,
                              color: context.palette.muted,
                            ),
                          ),
                        ],
                      ),
                    ],
                  )
                : Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.add_a_photo_outlined,
                        size: 22,
                        color: context.palette.pine,
                      ),
                      SizedBox(height: 5),
                      Text(
                        'Add',
                        style: TextStyle(
                          fontFamily: 'Manrope',
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          height: 1.2,
                          color: context.palette.pine,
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

class _DashedRRectPainter extends CustomPainter {
  const _DashedRRectPainter({
    required this.color,
    required this.radius,
    required this.strokeWidth,
  });

  final Color color;
  final double radius;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          rect.deflate(strokeWidth / 2),
          Radius.circular(radius),
        ),
      );
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    for (final metric in path.computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        final end = math.min(distance + 5.0, metric.length);
        canvas.drawPath(metric.extractPath(distance, end), paint);
        distance += 9.0;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DashedRRectPainter oldDelegate) =>
      oldDelegate.color != color ||
      oldDelegate.radius != radius ||
      oldDelegate.strokeWidth != strokeWidth;
}

enum _PhotoSource { gallery, camera }

class _PhotoSourceSheet extends StatelessWidget {
  const _PhotoSourceSheet();

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: context.palette.cream,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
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
                      'Add photos',
                      style: TextStyle(
                        fontFamily: 'Fraunces',
                        fontSize: 25,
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
                'Pick a few now — you can change the cover or remove any photo later.',
                style: TextStyle(
                  fontFamily: 'Manrope',
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  height: 1.45,
                  color: context.palette.muted,
                ),
              ),
              const SizedBox(height: 16),
              _SourceOption(
                key: const ValueKey<String>('photo_source_gallery'),
                icon: Icons.photo_library_outlined,
                iconBackground: context.palette.pineSoft,
                iconColor: context.palette.pine,
                title: 'Choose from gallery',
                subtitle: 'Pick one or several photos',
                onTap: () => Navigator.of(context).pop(_PhotoSource.gallery),
              ),
              const SizedBox(height: 10),
              _SourceOption(
                key: const ValueKey<String>('photo_source_camera'),
                icon: Icons.photo_camera_outlined,
                iconBackground: context.palette.terracottaSoft,
                iconColor: context.palette.terracottaDeep,
                title: 'Take a photo',
                subtitle: 'Use your camera',
                onTap: () => Navigator.of(context).pop(_PhotoSource.camera),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SourceOption extends StatelessWidget {
  const _SourceOption({
    super.key,
    required this.icon,
    required this.iconBackground,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final Color iconBackground;
  final Color iconColor;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: context.palette.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: context.palette.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: iconBackground,
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: Icon(icon, size: 21, color: iconColor),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontFamily: 'Manrope',
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        height: 1.25,
                        color: context.palette.ink,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontFamily: 'Manrope',
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        height: 1.3,
                        color: context.palette.muted,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                size: 22,
                color: context.palette.faint,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TriStateChip extends StatelessWidget {
  const _TriStateChip({
    required this.label,
    required this.icon,
    required this.value,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool? value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final bg = switch (value) {
      true => context.palette.pineSoft,
      false => context.palette.dangerSoft,
      null => context.palette.surface,
    };
    final fg = switch (value) {
      true => context.palette.pine,
      false => context.palette.danger,
      null => context.palette.ink,
    };
    final border = switch (value) {
      true => context.palette.pine.withValues(alpha: 0.35),
      false => context.palette.danger.withValues(alpha: 0.35),
      null => context.palette.line,
    };
    final stateIcon = switch (value) {
      true => Icons.check_rounded,
      false => Icons.close_rounded,
      null => icon,
    };
    final stateWord = switch (value) {
      true => 'Yes',
      false => 'No',
      null => 'Not set',
    };

    return Semantics(
      button: true,
      label: '$label: $stateWord. Tap to change.',
      child: Material(
        color: bg,
        shape: StadiumBorder(side: BorderSide(color: border)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(stateIcon, size: 15, color: fg),
                const SizedBox(width: 6),
                Text(
                  label,
                  style: TextStyle(
                    fontFamily: 'Manrope',
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    height: 1.2,
                    color: fg,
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

class _SmartCaptureBanner extends StatelessWidget {
  const _SmartCaptureBanner({required this.prefill, required this.enriching});

  final HousePrefill prefill;
  final bool enriching;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final fields = prefill.extractedFields;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 240),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: p.pineSoft,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: p.pine.withValues(alpha: 0.25)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: p.surface,
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: enriching
                ? SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: p.pine,
                    ),
                  )
                : Icon(Icons.auto_awesome_rounded, size: 17, color: p.pine),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  enriching
                      ? 'Fetching details from ${prefill.sourceLabel}…'
                      : 'Captured from ${prefill.sourceLabel}',
                  style: TextStyle(
                    fontFamily: 'Manrope',
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: p.pine,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  fields.isEmpty
                      ? 'Review and fill in any missing details below.'
                      : 'Auto-filled: ${fields.join(' · ')}. Review before saving.',
                  style: TextStyle(
                    fontFamily: 'Manrope',
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    height: 1.35,
                    color: p.muted,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _VastuChip extends StatelessWidget {
  const _VastuChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      decoration: ShapeDecoration(
        color: selected ? p.primaryFill : p.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(11),
          side: BorderSide(color: selected ? p.primaryFill : p.line),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
            child: Text(
              label,
              style: TextStyle(
                fontFamily: 'Manrope',
                fontSize: 12,
                fontWeight: FontWeight.w700,
                height: 1.2,
                color: selected ? p.primaryText : p.ink,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
