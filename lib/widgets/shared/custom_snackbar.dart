import 'package:flutter/material.dart';
import 'package:kottab/config/app_colors.dart';

enum SnackBarType { success, error, warning, info }

/// Floating, theme-aware snackbar with an icon.
void showCustomSnackBar({
  required BuildContext context,
  required String message,
  SnackBarType type = SnackBarType.info,
  Duration duration = const Duration(seconds: 3),
}) {
  final Color color;
  final IconData icon;
  switch (type) {
    case SnackBarType.success:
      color = AppColors.primary;
      icon = Icons.check_circle;
      break;
    case SnackBarType.error:
      color = const Color(0xFFDC2626);
      icon = Icons.error;
      break;
    case SnackBarType.warning:
      color = AppColors.amber;
      icon = Icons.warning_amber_rounded;
      break;
    case SnackBarType.info:
      color = AppColors.blue;
      icon = Icons.info;
      break;
  }
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (messenger == null) return;
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Directionality(
          textDirection: TextDirection.rtl,
          child: Row(
            children: [
              Icon(icon, color: Colors.white, size: 20),
              const SizedBox(width: 10),
              Expanded(child: Text(message, style: const TextStyle(color: Colors.white))),
            ],
          ),
        ),
        backgroundColor: AppColors.fill(color),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        duration: duration,
      ),
    );
}
