import 'package:flutter/material.dart';

import '../models/house.dart';
import '../theme/perch_theme.dart';
import '../theme/status_style.dart';

/// A compact status chip with a colored dot. When [onPhoto] is true it uses
/// an opaque warm-white backing so it stays readable on any photo.
class StatusPill extends StatelessWidget {
  const StatusPill({
    super.key,
    required this.status,
    this.onPhoto = false,
    this.showIcon = false,
  });

  final HouseStatus status;
  final bool onPhoto;
  final bool showIcon;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final statusColor = status.colorFor(p.isDark);
    final statusSoft = status.softColorFor(p.isDark);
    final foreground = onPhoto ? p.ink : statusColor;
    final bg = onPhoto ? p.overlaySurface : statusSoft;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      padding: EdgeInsets.fromLTRB(showIcon ? 8 : 10, 6, 11, 6),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(100),
        border: onPhoto
            ? Border.all(
                color: p.isDark
                    ? Colors.white.withValues(alpha: 0.16)
                    : Colors.white.withValues(alpha: 0.55),
              )
            : Border.all(color: statusColor.withValues(alpha: 0.18)),
        boxShadow: onPhoto
            ? const <BoxShadow>[
                BoxShadow(
                  color: Color(0x280A140F),
                  blurRadius: 10,
                  offset: Offset(0, 3),
                ),
              ]
            : null,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (showIcon)
            Icon(status.icon, size: 14, color: statusColor)
          else
            Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(
                color: statusColor,
                shape: BoxShape.circle,
              ),
            ),
          const SizedBox(width: 6),
          Text(
            status.label,
            style: TextStyle(
              fontFamily: 'Manrope',
              fontSize: 12,
              fontWeight: FontWeight.w700,
              height: 1.15,
              letterSpacing: 0.05,
              color: foreground,
            ),
          ),
        ],
      ),
    );
  }
}
