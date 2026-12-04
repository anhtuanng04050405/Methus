import 'package:flutter/material.dart';
import 'package:supabase_auth_ui/supabase_auth_ui.dart';

/// Displays a consistent error snackbar for Supabase auth exceptions.
void showAuthErrorSnackBar(BuildContext context, Object error) {
  if (!context.mounted) return;
  final message = error is AuthException
      ? error.message
      : 'Đã xảy ra lỗi: $error';
  final colorScheme = Theme.of(context).colorScheme;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(
          message,
          style: TextStyle(color: colorScheme.onErrorContainer),
        ),
        backgroundColor: colorScheme.errorContainer,
      ),
    );
}
