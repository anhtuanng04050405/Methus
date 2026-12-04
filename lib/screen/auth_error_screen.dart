import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_auth_ui/supabase_auth_ui.dart';

/// Màn hình trạng thái ĐỎ (Lỗi hệ thống) theo sơ đồ F01 & F02:
/// Hiển thị khi hết phiên đăng nhập, token lỗi, hoặc truy cập sai vai trò (SV ↔ GV)
/// và ép người dùng quay về màn hình Đăng nhập (`/dang-nhap`).
class AuthErrorScreen extends StatelessWidget {
  const AuthErrorScreen({
    super.key,
    this.title = 'Lỗi Xác thực / Sai quyền',
    this.message =
        'Phiên đăng nhập đã hết hạn hoặc vai trò tài khoản không phù hợp với không gian bạn chọn.',
    this.details,
    this.signOutBeforeRedirect = true,
  });

  final String title;
  final String message;
  final String? details;
  final bool signOutBeforeRedirect;

  Future<void> _returnToLogin(BuildContext context) async {
    if (signOutBeforeRedirect) {
      try {
        await Supabase.instance.client.auth.signOut(scope: SignOutScope.local);
      } catch (_) {}
    }
    if (!context.mounted) return;
    unawaited(
      Navigator.of(context).pushNamedAndRemoveUntil('/dang-nhap', (_) => false),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    const errorRed = Color(0xFFDC2626);
    const errorBg = Color(0xFFFEF2F2);
    const errorBorder = Color(0xFFFECACA);

    return Scaffold(
      backgroundColor: errorBg,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Card(
                elevation: 0,
                color: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                  side: const BorderSide(color: errorBorder, width: 1.5),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(28),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Center(
                        child: Container(
                          width: 68,
                          height: 68,
                          decoration: BoxDecoration(
                            color: errorRed.withValues(alpha: 0.12),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.gpp_bad_rounded,
                            color: errorRed,
                            size: 38,
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: errorRed.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          'LỖI HỆ THỐNG • KIỂM TRA QUYỀN',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: errorRed,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 0.8,
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        title,
                        textAlign: TextAlign.center,
                        style: theme.textTheme.headlineSmall?.copyWith(
                          color: errorRed,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        message,
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          height: 1.5,
                        ),
                      ),
                      if (details != null && details!.isNotEmpty) ...[
                        const SizedBox(height: 16),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: errorBg,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: errorBorder),
                          ),
                          child: Text(
                            details!,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: const Color(0xFF991B1B),
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(height: 24),
                      FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: errorRed,
                          foregroundColor: Colors.white,
                          minimumSize: const Size.fromHeight(48),
                        ),
                        onPressed: () => unawaited(_returnToLogin(context)),
                        icon: const Icon(Icons.login_rounded),
                        label: const Text('Về Đăng nhập'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
