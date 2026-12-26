import 'package:flutter/material.dart';

import '../models/house.dart';
import '../theme/perch_theme.dart';

/// Confirmation used before deleting a home or discarding unsaved edits.
Future<bool> showPerchConfirmDialog({
  required BuildContext context,
  required IconData icon,
  required Color iconColor,
  required Color iconBackground,
  required String title,
  required String message,
  required String cancelLabel,
  required String confirmLabel,
  bool destructive = false,
}) async {
  final result = await showDialog<bool>(
    context: context,
    barrierColor: const Color(0x88080D0A),
    builder: (dialogContext) {
      final theme = Theme.of(dialogContext);
      final p = dialogContext.palette;
      return Dialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 24),
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 22, 22, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: iconBackground,
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: Icon(icon, size: 23, color: iconColor),
              ),
              const SizedBox(height: 16),
              Text(
                title,
                style: theme.dialogTheme.titleTextStyle?.copyWith(fontSize: 25),
              ),
              const SizedBox(height: 8),
              Text(message, style: theme.dialogTheme.contentTextStyle),
              const SizedBox(height: 22),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.of(dialogContext).pop(false),
                      style: OutlinedButton.styleFrom(
                        backgroundColor: p.cream,
                        minimumSize: const Size.fromHeight(48),
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        textStyle: const TextStyle(
                          fontFamily: 'Manrope',
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      child: Text(
                        cancelLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton(
                      onPressed: () => Navigator.of(dialogContext).pop(true),
                      style: FilledButton.styleFrom(
                        backgroundColor: destructive
                            ? PerchColors.danger
                            : p.primaryFill,
                        foregroundColor: Colors.white,
                        minimumSize: const Size.fromHeight(48),
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        textStyle: const TextStyle(
                          fontFamily: 'Manrope',
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      child: Text(
                        confirmLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    },
  );
  return result ?? false;
}

Future<bool> confirmDeleteHouse(BuildContext context, House house) {
  final p = context.palette;
  return showPerchConfirmDialog(
    context: context,
    icon: Icons.delete_outline_rounded,
    iconColor: p.danger,
    iconBackground: p.dangerSoft,
    title: 'Delete this home?',
    message:
        'This removes ${house.displayTitle}, its photos, notes, and contact details from this device. It can\'t be undone.',
    cancelLabel: 'Keep it',
    confirmLabel: 'Delete',
    destructive: true,
  );
}

Future<bool> confirmDiscardDraft(BuildContext context) {
  final p = context.palette;
  return showPerchConfirmDialog(
    context: context,
    icon: Icons.edit_off_rounded,
    iconColor: p.terracottaDeep,
    iconBackground: p.terracottaSoft,
    title: 'Discard this draft?',
    message: 'Your changes aren\'t saved yet. You can always come back and add them later.',
    cancelLabel: 'Keep editing',
    confirmLabel: 'Discard',
  );
}
