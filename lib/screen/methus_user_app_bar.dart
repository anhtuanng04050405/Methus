import 'dart:async';

import 'package:demo_app/services/profiles_service.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// AppBar dùng chung cho không gian Giảng viên và Sinh viên theo phong cách Methus:
/// - Bên trái: Logo `m` + `Methus`
/// - Bên phải: Vai trò (`Giảng viên` / `Sinh viên`) + Họ tên xếp dọc + Avatar tròn mở menu cài đặt.
class MethusUserAppBar extends StatelessWidget implements PreferredSizeWidget {
  const MethusUserAppBar({
    super.key,
    required this.profile,
    required this.roleTitle,
    required this.onOpenSettings,
    required this.onSignOut,
    this.onRefresh,
    this.isRefreshing = false,
    this.scrollProgress,
  });

  final UserProfile profile;
  final String roleTitle;
  final VoidCallback onOpenSettings;
  final VoidCallback? onRefresh;
  final Future<void> Function() onSignOut;
  final bool isRefreshing;
  final ValueListenable<double>? scrollProgress;

  static const _bgSurface = Color(0xFFF7F8F7);
  static const _appBar = Color(0xFFDBEDDB);
  static const _forestGreen = Color(0xFF1B3B2E);
  static const _textPrimary = Color(0xFF111827);
  static const _textMuted = Color(0xFF6B7280);
  static const _cardBorder = Color(0xFFE2E8E4);

  @override
  Size get preferredSize => const Size.fromHeight(68);

  String _initials(String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return 'U';
    final parts = trimmed.split(RegExp(r'\s+'));
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final avatarUrl = profile.avatarUrl?.trim();
    final hasAvatar = avatarUrl != null && avatarUrl.isNotEmpty;

    final content = SafeArea(
      bottom: false,
      child: SizedBox(
          height: 68,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 960),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                child: Row(
                  children: [
                    // Bên trái: Logo Methus
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: _forestGreen,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      alignment: Alignment.center,
                      child: const Text(
                        'm',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          fontFamily: 'serif',
                          height: 1,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    const Text(
                      'Methus',
                      style: TextStyle(
                        color: _textPrimary,
                        fontSize: 21,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.4,
                      ),
                    ),
                    const SizedBox(width: 12),
                    // Bên phải: Vai trò + Tên + Avatar (bấm để mở menu Cài đặt / Đăng xuất)
                    Expanded(
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: PopupMenuButton<String>(
                          tooltip: 'Cài đặt tài khoản',
                          offset: const Offset(0, 48),
                          onSelected: (value) {
                            switch (value) {
                              case 'settings':
                                onOpenSettings();
                              case 'refresh':
                                if (!isRefreshing) onRefresh?.call();
                              case 'password':
                                unawaited(
                                  Navigator.of(
                                    context,
                                  ).pushNamed('/update-password'),
                                );
                              case 'logout':
                                unawaited(onSignOut());
                            }
                          },
                          itemBuilder: (_) => [
                            const PopupMenuItem(
                              value: 'settings',
                              child: ListTile(
                                contentPadding: EdgeInsets.zero,
                                dense: true,
                                leading: Icon(Icons.settings_outlined),
                                title: Text('Cài đặt tài khoản'),
                              ),
                            ),
                            const PopupMenuDivider(),
                            const PopupMenuItem(
                              value: 'logout',
                              child: ListTile(
                                contentPadding: EdgeInsets.zero,
                                dense: true,
                                leading: Icon(
                                  Icons.logout,
                                  color: Color(0xFFDC2626),
                                ),
                                title: Text(
                                  'Đăng xuất',
                                  style: TextStyle(color: Color(0xFFDC2626)),
                                ),
                              ),
                            ),
                          ],
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 4,
                              vertical: 2,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Flexible(
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      Text(
                                        roleTitle,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: _textPrimary,
                                          fontSize: 15.5,
                                          fontWeight: FontWeight.w600,
                                          height: 1.15,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        profile.fullName,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: _textMuted,
                                          fontSize: 12.5,
                                          height: 1.15,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 10),
                                SizedBox.square(
                                  dimension: 40,
                                  child: DecoratedBox(
                                    position: DecorationPosition.foreground,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: _cardBorder,
                                        width: 1,
                                      ),
                                    ),
                                    child: ClipOval(
                                      child: ColoredBox(
                                        color: const Color(0xFFF3F6F4),
                                        child: hasAvatar
                                            ? Image.network(
                                                avatarUrl,
                                                width: 40,
                                                height: 40,
                                                fit: BoxFit.cover,
                                                errorBuilder: (_, _, _) =>
                                                    Center(
                                                      child: Text(
                                                        _initials(
                                                          profile.fullName,
                                                        ),
                                                        style: const TextStyle(
                                                          color: _textPrimary,
                                                          fontWeight:
                                                              FontWeight.w700,
                                                          fontSize: 13,
                                                        ),
                                                      ),
                                                    ),
                                              )
                                            : Center(
                                                child: Text(
                                                  _initials(profile.fullName),
                                                  style: const TextStyle(
                                                    color: _textPrimary,
                                                    fontWeight: FontWeight.w700,
                                                    fontSize: 13,
                                                  ),
                                                ),
                                              ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );

    final progressListenable = scrollProgress;
    if (progressListenable == null) {
      return DecoratedBox(
        decoration: const BoxDecoration(color: _bgSurface),
        child: content,
      );
    }

    return ValueListenableBuilder<double>(
      valueListenable: progressListenable,
      child: content,
      builder: (context, progress, child) {
        final currentColor = Color.lerp(_bgSurface, _appBar, progress)!;
        return DecoratedBox(
          decoration: BoxDecoration(
            color: currentColor,
            border: Border(
              bottom: BorderSide(
                color: _cardBorder.withValues(alpha: progress),
              ),
            ),
          ),
          child: child,
        );
      },
    );
  }
}
