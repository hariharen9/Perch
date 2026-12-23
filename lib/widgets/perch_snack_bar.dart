import 'package:flutter/material.dart';

/// One consistent, compact confirmation style across the app.
void showPerchSnackBar(
  BuildContext context,
  String message, {
  IconData icon = Icons.check_circle_outline_rounded,
  Color? iconColor,
  SnackBarAction? action,
  Duration duration = const Duration(milliseconds: 2600),
}) {
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (messenger == null) return;
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        duration: duration,
        action: action,
        content: Row(
          children: [
            Icon(icon, size: 19, color: iconColor ?? const Color(0xFF9CD3B7)),
            const SizedBox(width: 10),
            Expanded(child: Text(message)),
          ],
        ),
      ),
    );
}
