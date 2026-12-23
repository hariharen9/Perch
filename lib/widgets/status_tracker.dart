import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/house.dart';
import '../theme/perch_theme.dart';
import '../theme/status_style.dart';

/// Five connected stages, each tappable to move the home forward or back.
/// "Passed" is shown as a gentle side-note with a quick way to re-enter.
class StatusTracker extends StatelessWidget {
  const StatusTracker({
    super.key,
    required this.status,
    required this.onChanged,
    this.enabled = true,
  });

  final HouseStatus status;
  final ValueChanged<HouseStatus> onChanged;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final currentIndex = kPipelineStatuses.indexOf(status);

    return Column(
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (var i = 0; i < kPipelineStatuses.length; i++)
              Expanded(
                child: _TrackerStep(
                  status: kPipelineStatuses[i],
                  index: i,
                  currentIndex: currentIndex,
                  isFirst: i == 0,
                  isLast: i == kPipelineStatuses.length - 1,
                  onTap: enabled
                      ? () {
                          HapticFeedback.selectionClick();
                          onChanged(kPipelineStatuses[i]);
                        }
                      : null,
                ),
              ),
          ],
        ),
        if (status == HouseStatus.passed)
          Padding(
            padding: const EdgeInsets.only(top: 14),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: const Color(0xFFF5F1EB),
                borderRadius: BorderRadius.circular(13),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.do_not_disturb_alt_rounded,
                    size: 16,
                    color: PerchColors.muted,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Passed for now — tap any stage above to reopen.',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: PerchColors.muted,
                        height: 1.35,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _TrackerStep extends StatelessWidget {
  const _TrackerStep({
    required this.status,
    required this.index,
    required this.currentIndex,
    required this.isFirst,
    required this.isLast,
    required this.onTap,
  });

  final HouseStatus status;
  final int index;
  final int currentIndex;
  final bool isFirst;
  final bool isLast;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final isCurrent = currentIndex == index;
    final isReached = currentIndex >= 0 && index <= currentIndex;
    final leftLineActive = !isFirst && currentIndex >= index;
    final rightLineActive = !isLast && currentIndex > index;

    return Semantics(
      button: onTap != null,
      selected: isCurrent,
      label: '${status.label}: ${status.blurb}',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Column(
          children: [
            SizedBox(
              height: 38,
              child: Row(
                children: [
                  Expanded(
                    child: _Connector(
                      visible: !isFirst,
                      active: leftLineActive,
                    ),
                  ),
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeOut,
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: isCurrent ? status.softColor : Colors.transparent,
                    ),
                    alignment: Alignment.center,
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 220),
                      curve: Curves.easeOut,
                      width: 30,
                      height: 30,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: isReached ? status.color : PerchColors.surface,
                        border: isReached
                            ? null
                            : Border.all(
                                color: PerchColors.lineStrong,
                                width: 1.4,
                              ),
                        boxShadow: isReached
                            ? <BoxShadow>[
                                BoxShadow(
                                  color: status.color.withValues(alpha: 0.24),
                                  blurRadius: 8,
                                  offset: const Offset(0, 3),
                                ),
                              ]
                            : null,
                      ),
                      alignment: Alignment.center,
                      child: Icon(
                        status.icon,
                        size: 15,
                        color: isReached ? Colors.white : PerchColors.faint,
                      ),
                    ),
                  ),
                  Expanded(
                    child: _Connector(
                      visible: !isLast,
                      active: rightLineActive,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 6),
            AnimatedDefaultTextStyle(
              duration: const Duration(milliseconds: 200),
              style: TextStyle(
                fontFamily: 'Manrope',
                fontSize: 10.5,
                height: 1.2,
                fontWeight: isCurrent ? FontWeight.w800 : FontWeight.w600,
                color: isCurrent
                    ? status.color
                    : (isReached ? PerchColors.ink : PerchColors.faint),
              ),
              child: Text(
                status.stepLabel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Connector extends StatelessWidget {
  const _Connector({required this.visible, required this.active});

  final bool visible;
  final bool active;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 240),
      curve: Curves.easeOut,
      height: 3,
      margin: const EdgeInsets.symmetric(horizontal: 3),
      decoration: BoxDecoration(
        color: !visible
            ? Colors.transparent
            : (active ? PerchColors.pine : PerchColors.line),
        borderRadius: BorderRadius.circular(10),
      ),
    );
  }
}
