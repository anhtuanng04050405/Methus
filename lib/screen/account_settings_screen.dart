import 'dart:async';

import 'package:demo_app/screen/methus_subpage_app_bar.dart';
import 'package:demo_app/services/profiles_service.dart';
import 'package:demo_app/utils/ui_feedback.dart';
import 'package:flutter/material.dart';

/// Màn hình Cài đặt tài khoản cho Giảng viên & Sinh viên:
/// - Hiển thị ảnh đại diện đồng bộ từ tài khoản Google (hoặc chữ cái viết tắt)
/// - Chỉnh sửa họ và tên (`public.profiles.full_name`)
/// - Xem thông tin vai trò, email, MSSV (nếu là sinh viên), đổi mật khẩu và đăng xuất.
class AccountSettingsScreen extends StatefulWidget {
  const AccountSettingsScreen({
    super.key,
    required this.profile,
    required this.onProfileUpdated,
    required this.onSignOut,
    this.profilesService,
    this.embedded = false,
  });

  final UserProfile profile;
  final Future<void> Function() onProfileUpdated;
  final Future<void> Function() onSignOut;
  final ProfilesService? profilesService;
  final bool embedded;

  @override
  State<AccountSettingsScreen> createState() => _AccountSettingsScreenState();
}

class _AccountSettingsScreenState extends State<AccountSettingsScreen> {
  static const _bgSurface = Color(0xFFF7F8F7);
  static const _forestGreen = Color(0xFF1B3B2E);
  static const _textPrimary = Color(0xFF111827);
  static const _textMuted = Color(0xFF6B7280);
  static const _cardBorder = Color(0xFFE2E8E4);

  late final ProfilesService _profilesService;
  final _formKey = GlobalKey<FormState>();
  final ValueNotifier<double> _scrollProgress = ValueNotifier<double>(0);
  late final TextEditingController _nameCtrl;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _profilesService = widget.profilesService ?? ProfilesService();
    _nameCtrl = TextEditingController(text: widget.profile.fullName);
  }

  @override
  void didUpdateWidget(covariant AccountSettingsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.profile.fullName != widget.profile.fullName && !_isSaving) {
      _nameCtrl.text = widget.profile.fullName;
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _scrollProgress.dispose();
    super.dispose();
  }

  bool _handleScrollNotification(ScrollNotification notification) {
    if (notification.metrics.axis != Axis.vertical) return false;
    final progress = (notification.metrics.pixels / 80).clamp(0.0, 1.0);
    if ((progress - _scrollProgress.value).abs() > 0.01) {
      _scrollProgress.value = progress;
    }
    return false;
  }

  String _initials(String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return 'U';
    final parts = trimmed.split(RegExp(r'\s+'));
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  Future<void> _saveChanges() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isSaving = true);
    try {
      final newName = _nameCtrl.text.trim();
      if (newName != widget.profile.fullName) {
        await _profilesService.update(
          widget.profile.id,
          fullName: newName,
        );
      }

      await widget.onProfileUpdated();
      if (!mounted) return;
      showInfoSnackBar(context, 'Đã cập nhật thông tin tài khoản.');
      if (widget.embedded) {
        setState(() => _isSaving = false);
      } else {
        Navigator.of(context).pop(true);
      }
    } catch (error) {
      if (mounted) {
        setState(() => _isSaving = false);
        showErrorMessageSnackBar(context, error);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final profile = widget.profile;
    final avatarUrl = profile.avatarUrl?.trim();
    final hasGoogleAvatar = avatarUrl != null && avatarUrl.isNotEmpty;

    final content = SingleChildScrollView(
      padding: widget.embedded
          ? const EdgeInsets.fromLTRB(20, 16, 20, 108)
          : const EdgeInsets.all(20),
      child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Thẻ hồ sơ & Avatar Google
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: _cardBorder),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Center(
                            child: SizedBox.square(
                              dimension: 92,
                              child: DecoratedBox(
                                position: DecorationPosition.foreground,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: _cardBorder,
                                    width: 1.5,
                                  ),
                                ),
                                child: ClipOval(
                                  child: ColoredBox(
                                    color: const Color(0xFFF3F6F4),
                                    child: hasGoogleAvatar
                                        ? Image.network(
                                            avatarUrl,
                                            width: 92,
                                            height: 92,
                                            fit: BoxFit.cover,
                                            errorBuilder: (_, _, _) => Center(
                                              child: Text(
                                                _initials(profile.fullName),
                                                style: const TextStyle(
                                                  fontSize: 28,
                                                  fontWeight: FontWeight.w800,
                                                  color: _forestGreen,
                                                ),
                                              ),
                                            ),
                                          )
                                        : Center(
                                            child: Text(
                                              _initials(profile.fullName),
                                              style: const TextStyle(
                                                fontSize: 28,
                                                fontWeight: FontWeight.w800,
                                                color: _forestGreen,
                                              ),
                                            ),
                                          ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 10),
                          const Text(
                            'Ảnh đại diện được đồng bộ từ tài khoản Google.',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: _textMuted, fontSize: 12),
                          ),
                          const SizedBox(height: 20),
                          const Text(
                            'Họ và tên',
                            style: TextStyle(
                              color: _textPrimary,
                              fontWeight: FontWeight.w700,
                              fontSize: 13.5,
                            ),
                          ),
                          const SizedBox(height: 6),
                          TextFormField(
                            key: const ValueKey('settingsFullNameField'),
                            controller: _nameCtrl,
                            decoration: const InputDecoration(
                              hintText: 'Nhập họ và tên hiển thị',
                            ),
                            validator: (v) => v == null || v.trim().isEmpty
                                ? 'Vui lòng nhập họ và tên'
                                : null,
                          ),
                          const SizedBox(height: 16),
                          _InfoRow(label: 'Email', value: profile.email),
                          const Divider(height: 18, color: _cardBorder),
                          _InfoRow(label: 'Vai trò', value: profile.roleLabel),
                          if (profile.isStudent) ...[
                            const Divider(height: 18, color: _cardBorder),
                            _InfoRow(
                              label: 'MSSV',
                              value: profile.studentCodeText,
                            ),
                          ],
                          const SizedBox(height: 20),
                          FilledButton(
                            key: const ValueKey('settingsSaveButton'),
                            style: FilledButton.styleFrom(
                              backgroundColor: _forestGreen,
                              foregroundColor: Colors.white,
                              minimumSize: const Size.fromHeight(48),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                            onPressed: _isSaving ? null : _saveChanges,
                            child: _isSaving
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : const Text(
                                    'Lưu thay đổi',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 15,
                                    ),
                                  ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    // Thẻ Bảo mật & Đăng xuất
                    Material(
                      color: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18),
                        side: const BorderSide(color: _cardBorder),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Column(
                        children: [
                          ListTile(
                            leading: const Icon(Icons.lock_reset),
                            title: const Text('Đổi mật khẩu'),
                            trailing: const Icon(Icons.chevron_right),
                            onTap: () {
                              unawaited(
                                Navigator.of(
                                  context,
                                ).pushNamed('/update-password'),
                              );
                            },
                          ),
                          const Divider(height: 1, color: _cardBorder),
                          ListTile(
                            leading: const Icon(
                              Icons.logout,
                              color: Color(0xFFDC2626),
                            ),
                            title: const Text(
                              'Đăng xuất',
                              style: TextStyle(color: Color(0xFFDC2626)),
                            ),
                            onTap: () async {
                              if (!widget.embedded) {
                                Navigator.of(context).pop();
                              }
                              await widget.onSignOut();
                            },
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );

    if (widget.embedded) {
      return content;
    }

    return Scaffold(
      backgroundColor: _bgSurface,
      appBar: MethusSubpageAppBar(
        title: 'Cài đặt tài khoản',
        scrollProgress: _scrollProgress,
      ),
      body: SafeArea(
        child: NotificationListener<ScrollNotification>(
          onNotification: _handleScrollNotification,
          child: content,
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(
          label,
          style: const TextStyle(
            color: _AccountSettingsScreenState._textMuted,
            fontSize: 13.5,
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.right,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: _AccountSettingsScreenState._textPrimary,
              fontWeight: FontWeight.w600,
              fontSize: 13.5,
            ),
          ),
        ),
      ],
    );
  }
}
