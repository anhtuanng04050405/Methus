import 'dart:async';

import 'package:demo_app/screen/auth_error_screen.dart';
import 'package:demo_app/screen/lecturer/lecturer_home_screen.dart';
import 'package:demo_app/screen/student/student_home_screen.dart';
import 'package:demo_app/services/profiles_service.dart';
import 'package:flutter/material.dart';
import 'package:supabase_auth_ui/supabase_auth_ui.dart';

/// Cổng phân luồng & kiểm tra quyền (`/home`, `/sv`, `/gv`):
/// - Kiểm tra phiên đăng nhập còn hợp lệ không.
/// - Tải hồ sơ từ `public.profiles` và đối chiếu với [requiredRole] (nếu có).
/// - Nếu hết phiên hoặc sai quyền -> hiển thị [AuthErrorScreen] (Đỏ) ép về `/dang-nhap`.
/// - Nếu hợp lệ -> rẽ nhánh sang [LecturerHomeScreen] hoặc [StudentHomeScreen].
class HomePage extends StatefulWidget {
  const HomePage({
    super.key,
    this.profilesService,
    this.requiredRole,
    this.initialProfile,
    this.initialWarning,
  });

  final ProfilesService? profilesService;
  final String? requiredRole;
  final UserProfile? initialProfile;
  final String? initialWarning;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  late final ProfilesService _profilesService;
  UserProfile? _profile;
  bool _isLoading = true;
  String? _warning;
  bool _sessionExpired = false;

  @override
  void initState() {
    super.initState();
    _profilesService = widget.profilesService ?? ProfilesService();
    if (widget.initialProfile != null) {
      _profile = widget.initialProfile;
      _warning = widget.initialWarning;
      _isLoading = false;
    } else {
      unawaited(_loadProfile());
    }
  }

  Future<void> _loadProfile() async {
    setState(() {
      _isLoading = true;
      _warning = null;
      _sessionExpired = false;
    });

    final session = Supabase.instance.client.auth.currentSession;
    final user = Supabase.instance.client.auth.currentUser;
    if (session == null || user == null) {
      if (!mounted) return;
      setState(() {
        _sessionExpired = true;
        _isLoading = false;
      });
      return;
    }

    final result = await _profilesService.loadCurrentUserProfile();
    if (!mounted) return;

    setState(() {
      _profile = result.profile;
      _warning = result.warning;
      _sessionExpired = result.profile == null;
      _isLoading = false;
    });
  }

  Future<void> _signOut() async {
    try {
      await Supabase.instance.client.auth.signOut();
    } catch (_) {
      try {
        await Supabase.instance.client.auth.signOut(scope: SignOutScope.local);
      } catch (_) {}
    }
    if (!mounted) return;
    unawaited(
      Navigator.of(context).pushNamedAndRemoveUntil('/dang-nhap', (_) => false),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(),
              SizedBox(height: 12),
              Text('Đang kiểm tra quyền truy cập...'),
            ],
          ),
        ),
      );
    }

    final profile = _profile;
    if (_sessionExpired || profile == null) {
      return const AuthErrorScreen(
        title: 'Lỗi Xác thực / Hết phiên',
        message: 'Phiên đăng nhập của bạn đã hết hạn hoặc không hợp lệ.',
        details: 'Vui lòng đăng nhập lại để tiếp tục sử dụng hệ thống.',
      );
    }

    final requiredRole = widget.requiredRole;
    if (requiredRole != null && !profile.matchesRequestedRole(requiredRole)) {
      final targetSpace = requiredRole == 'lecturer'
          ? 'Giảng viên (/gv)'
          : 'Sinh viên (/sv)';
      return AuthErrorScreen(
        title: 'Lỗi Xác thực / Sai quyền',
        message:
            'Tài khoản "${profile.email}" (${profile.roleLabel}) không được phép truy cập không gian $targetSpace.',
        details: 'Hệ thống đã chặn truy cập trái vai trò (SV ↔ GV).',
      );
    }

    if (profile.isLecturer) {
      return LecturerHomeScreen(
        profile: profile,
        warning: _warning,
        onSignOut: _signOut,
        onProfileUpdated: _loadProfile,
      );
    }

    return StudentHomeScreen(
      profile: profile,
      warning: _warning,
      onSignOut: _signOut,
      onProfileUpdated: _loadProfile,
    );
  }
}
