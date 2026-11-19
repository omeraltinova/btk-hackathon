import 'package:cuzdan_kocu/core/theme/app_colors.dart';
import 'package:flutter/material.dart';

/// Consistent Turkish toast notifications with optional Undo action support.
void showAppToast(
  BuildContext context,
  String message, {
  bool isError = false,
  String? actionLabel,
  VoidCallback? onAction,
  Duration duration = const Duration(seconds: 3),
}) {
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (messenger == null) return;
  final c = context.colors;
  messenger.hideCurrentSnackBar();
  messenger.showSnackBar(
    SnackBar(
      content: Text(
        message,
        style: TextStyle(
          color: isError ? c.destructiveForeground : c.background,
          fontWeight: FontWeight.w600,
        ),
      ),
      backgroundColor: isError ? c.destructive : c.foreground,
      duration: duration,
      action: actionLabel != null && onAction != null
          ? SnackBarAction(
              label: actionLabel,
              textColor: c.accent,
              onPressed: onAction,
            )
          : null,
    ),
  );
}
