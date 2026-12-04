import 'package:flutter/material.dart';

/// Shows a standard success or info snackbar.
void showInfoSnackBar(BuildContext context, String message) {
  if (!context.mounted) return;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

/// Shows an error snackbar using the theme error container colors.
void showErrorMessageSnackBar(BuildContext context, Object error) {
  if (!context.mounted) return;
  final colorScheme = Theme.of(context).colorScheme;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(
          error.toString(),
          style: TextStyle(color: colorScheme.onErrorContainer),
        ),
        backgroundColor: colorScheme.errorContainer,
      ),
    );
}

/// Formats a nullable [DateTime] into `dd/MM/yyyy HH:mm` local time.
String formatDateTimeVi(DateTime? dt) {
  if (dt == null) return 'Chưa có';
  final local = dt.toLocal();
  final d = local.day.toString().padLeft(2, '0');
  final m = local.month.toString().padLeft(2, '0');
  final y = local.year.toString();
  final h = local.hour.toString().padLeft(2, '0');
  final min = local.minute.toString().padLeft(2, '0');
  return '$d/$m/$y $h:$min';
}
