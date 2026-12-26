import 'package:flutter/material.dart';

import '../services/reminder_service.dart';
import '../theme/perch_theme.dart';
import '../utils/formatters.dart';
import '../utils/haptics.dart';

class TourScheduleResult {
  const TourScheduleResult({
    required this.tourDateTime,
    required this.reminderMinutesBefore,
  });

  /// `null` means the user explicitly cleared the scheduled visit.
  final DateTime? tourDateTime;
  final int? reminderMinutesBefore;
}

Future<TourScheduleResult?> showTourScheduleSheet(
  BuildContext context, {
  required String houseTitle,
  DateTime? initialDateTime,
  int? initialReminderMinutes,
}) {
  return showModalBottomSheet<TourScheduleResult>(
    context: context,
    isScrollControlled: true,
    barrierColor: const Color(0x80101814),
    builder: (_) => _TourScheduleSheet(
      houseTitle: houseTitle,
      initialDateTime: initialDateTime,
      initialReminderMinutes: initialReminderMinutes,
    ),
  );
}

class _TourScheduleSheet extends StatefulWidget {
  const _TourScheduleSheet({
    required this.houseTitle,
    this.initialDateTime,
    this.initialReminderMinutes,
  });

  final String houseTitle;
  final DateTime? initialDateTime;
  final int? initialReminderMinutes;

  @override
  State<_TourScheduleSheet> createState() => _TourScheduleSheetState();
}

class _TourScheduleSheetState extends State<_TourScheduleSheet> {
  late DateTime _selectedDateTime;
  late int? _reminderMinutes;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    final defaultDate = DateTime(now.year, now.month, now.day + 1, 10, 30);
    _selectedDateTime = widget.initialDateTime ?? defaultDate;
    _reminderMinutes =
        widget.initialDateTime != null
            ? widget.initialReminderMinutes
            : 60;
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final firstDate = DateTime(now.year - 1, now.month, now.day);
    final lastDate = DateTime(now.year + 2, 12, 31);
    final initial = _selectedDateTime.isBefore(firstDate)
        ? firstDate
        : (_selectedDateTime.isAfter(lastDate) ? lastDate : _selectedDateTime);
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: firstDate,
      lastDate: lastDate,
    );
    if (picked == null || !mounted) return;
    PerchHaptics.selectionClick();
    setState(() {
      _selectedDateTime = DateTime(
        picked.year,
        picked.month,
        picked.day,
        _selectedDateTime.hour,
        _selectedDateTime.minute,
      );
    });
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_selectedDateTime),
    );
    if (picked == null || !mounted) return;
    PerchHaptics.selectionClick();
    setState(() {
      _selectedDateTime = DateTime(
        _selectedDateTime.year,
        _selectedDateTime.month,
        _selectedDateTime.day,
        picked.hour,
        picked.minute,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final isPast = !_selectedDateTime.isAfter(DateTime.now());
    return Container(
      decoration: const BoxDecoration(
        color: PerchColors.cream,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 18),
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
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Schedule visit',
                          style: TextStyle(
                            fontFamily: 'Fraunces',
                            fontSize: 24,
                            fontWeight: FontWeight.w600,
                            height: 1.1,
                            letterSpacing: -0.4,
                            color: PerchColors.ink,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          widget.houseTitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontFamily: 'Manrope',
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: PerchColors.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    tooltip: 'Close',
                    icon: const Icon(Icons.close_rounded, size: 22),
                    style: IconButton.styleFrom(
                      backgroundColor: PerchColors.creamDeep,
                      fixedSize: const Size(38, 38),
                      minimumSize: const Size(38, 38),
                      maximumSize: const Size(38, 38),
                      padding: EdgeInsets.zero,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    flex: 3,
                    child: _PickerTile(
                      icon: Icons.calendar_today_outlined,
                      label: 'Date',
                      value: formatDate(_selectedDateTime),
                      onTap: _pickDate,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: _PickerTile(
                      icon: Icons.schedule_rounded,
                      label: 'Time',
                      value: TimeOfDay.fromDateTime(
                        _selectedDateTime,
                      ).format(context),
                      onTap: _pickTime,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 9,
                ),
                decoration: BoxDecoration(
                  color: isPast
                      ? PerchColors.terracottaSoft
                      : PerchColors.pineSoft,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    Icon(
                      isPast
                          ? Icons.history_rounded
                          : Icons.event_available_rounded,
                      size: 16,
                      color: isPast
                          ? PerchColors.terracottaDeep
                          : PerchColors.pine,
                    ),
                    const SizedBox(width: 7),
                    Expanded(
                      child: Text(
                        '${formatTourDateTime(_selectedDateTime)} · ${formatTourCountdown(_selectedDateTime)}',
                        style: TextStyle(
                          fontFamily: 'Manrope',
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: isPast
                              ? PerchColors.terracottaDeep
                              : PerchColors.pine,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'Reminder notification',
                style: TextStyle(
                  fontFamily: 'Manrope',
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: PerchColors.muted,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 7,
                runSpacing: 7,
                children: [
                  _LeadChip(
                    label: 'None',
                    selected: _reminderMinutes == null,
                    onTap: () {
                      PerchHaptics.selectionClick();
                      setState(() => _reminderMinutes = null);
                    },
                  ),
                  for (final minutes in kReminderLeadMinutes)
                    _LeadChip(
                      label: reminderLeadLabel(minutes),
                      selected: _reminderMinutes == minutes,
                      onTap: () {
                        PerchHaptics.selectionClick();
                        setState(() => _reminderMinutes = minutes);
                      },
                    ),
                ],
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  if (widget.initialDateTime != null) ...[
                    OutlinedButton(
                      onPressed: () => Navigator.of(context).pop(
                        const TourScheduleResult(
                          tourDateTime: null,
                          reminderMinutesBefore: null,
                        ),
                      ),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: PerchColors.danger,
                        side: BorderSide(
                          color: PerchColors.danger.withValues(alpha: 0.35),
                        ),
                        minimumSize: const Size(0, 52),
                        padding: const EdgeInsets.symmetric(horizontal: 18),
                      ),
                      child: const Text('Clear'),
                    ),
                    const SizedBox(width: 10),
                  ],
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () => Navigator.of(context).pop(
                        TourScheduleResult(
                          tourDateTime: _selectedDateTime,
                          reminderMinutesBefore: _reminderMinutes,
                        ),
                      ),
                      icon: const Icon(Icons.notifications_active_outlined, size: 19),
                      label: const Text('Save visit'),
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(52),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PickerTile extends StatelessWidget {
  const _PickerTile({
    required this.icon,
    required this.label,
    required this.value,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: PerchColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(15),
        side: const BorderSide(color: PerchColors.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
          child: Row(
            children: [
              Icon(icon, size: 18, color: PerchColors.pine),
              const SizedBox(width: 9),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: const TextStyle(
                        fontFamily: 'Manrope',
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        color: PerchColors.muted,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      value,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: 'Manrope',
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: PerchColors.ink,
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

class _LeadChip extends StatelessWidget {
  const _LeadChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? PerchColors.pine : PerchColors.surface,
      shape: StadiumBorder(
        side: BorderSide(
          color: selected ? PerchColors.pine : PerchColors.line,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          child: Text(
            label,
            style: TextStyle(
              fontFamily: 'Manrope',
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: selected ? const Color(0xFFFFFBF4) : PerchColors.ink,
            ),
          ),
        ),
      ),
    );
  }
}
