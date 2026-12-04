import 'dart:async';

import 'package:demo_app/config/supabase_config.dart';
import 'package:demo_app/pages/home_page.dart';
import 'package:demo_app/screen/auth_error_screen.dart';
import 'package:demo_app/services/profiles_service.dart';
import 'package:demo_app/utils/auth_error_helper.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:supabase_auth_ui/supabase_auth_ui.dart';

/// Cổng xác thực (`/dang-nhap`) theo sơ đồ F01:
/// - Đăng nhập / Đăng ký bằng Email & mật khẩu, OTP quên mật khẩu và Google (Gmail).
/// - Chọn Vai trò (`Sinh viên` / `Giảng viên`) ngay tại cổng xác thực.
/// - Kiểm tra quyền sau xác thực:
///   + Hợp lệ -> Rẽ nhánh sang `/sv` (Sinh viên) hoặc `/gv` (Giảng viên).
///   + Sai vai trò / Hết phiên -> Chuyển sang màn hình Lỗi Xác thực / Sai quyền (Đỏ).
class AuthPage extends StatefulWidget {
  const AuthPage({
    super.key,
    this.initialRole = 'student',
    this.profilesService,
  });

  final String initialRole;
  final ProfilesService? profilesService;

  @override
  State<AuthPage> createState() => _AuthPageState();
}

class _AuthPageState extends State<AuthPage> {
  late final ProfilesService _profilesService;
  late String _selectedRole;
  bool _isSigningIn = true;
  bool _isRecoveringPassword = false;
  bool _isVerifyingRole = false;
  bool _didReadRouteArgs = false;

  @override
  void initState() {
    super.initState();
    _profilesService = widget.profilesService ?? ProfilesService();
    _selectedRole = widget.initialRole == 'lecturer' ? 'lecturer' : 'student';
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_didReadRouteArgs) {
      _didReadRouteArgs = true;
      final args = ModalRoute.of(context)?.settings.arguments;
      if (args is Map && args['role'] is String) {
        final role = (args['role'] as String).toLowerCase();
        if (role == 'lecturer' || role == 'student') {
          _selectedRole = role;
        }
      }
    }
  }

  String get _headerTitle {
    if (_isRecoveringPassword) return 'Quên mật khẩu';
    return _isSigningIn ? 'Đăng nhập' : 'Đăng ký tài khoản';
  }

  String get _headerSubtitle {
    if (_isRecoveringPassword) {
      return 'Nhập email để nhận mã OTP và đặt lại mật khẩu mới ngay trong ứng dụng.';
    }
    return _isSigningIn
        ? 'Chọn vai trò và đăng nhập bằng Email & mật khẩu hoặc Google (Gmail).'
        : 'Chọn vai trò tài khoản để tạo mới với Email & mật khẩu hoặc Google (Gmail).';
  }

  String get _selectedRoleLabel =>
      _selectedRole == 'lecturer' ? 'Giảng viên' : 'Sinh viên';

  /// Bước PHÂN LUỒNG — Kiểm tra Quyền ngay sau khi Supabase xác thực thành công.
  /// Sử dụng cờ `_isVerifyingRole` để chặn hoàn toàn lỗi gọi đúp từ
  /// `SupaEmailAuth` + `SupaSocialsAuth` (vốn cùng lắng nghe `onAuthStateChange`).
  Future<void> _verifyRoleAndNavigate({
    required bool isSignUp,
    required bool viaOAuth,
  }) async {
    if (_isVerifyingRole || !mounted) return;
    setState(() => _isVerifyingRole = true);

    try {
      final session = Supabase.instance.client.auth.currentSession;
      if (session == null) {
        if (!mounted) return;
        unawaited(
          Navigator.of(context).pushReplacement(
            MaterialPageRoute<void>(
              builder: (_) => const AuthErrorScreen(
                title: 'Lỗi Xác thực / Hết phiên',
                message: 'Không tìm thấy phiên đăng nhập hợp lệ từ máy chủ.',
              ),
            ),
          ),
        );
        return;
      }

      // Khi đăng ký (đặc biệt qua Google OAuth), đồng bộ vai trò ban đầu vào `public.profiles`.
      final result = await _profilesService.loadCurrentUserProfile(
        syncRoleIfNew: isSignUp ? _selectedRole : null,
      );
      if (!mounted) return;

      final profile = result.profile;
      if (profile == null) {
        unawaited(
          Navigator.of(context).pushReplacement(
            MaterialPageRoute<void>(
              builder: (_) => const AuthErrorScreen(
                title: 'Lỗi Xác thực / Không có hồ sơ',
                message: 'Không thể tải thông tin hồ sơ người dùng.',
              ),
            ),
          ),
        );
        return;
      }

      // Kiểm tra phân luồng quyền: tài khoản đăng nhập có khớp vai trò đã chọn không?
      if (!profile.matchesRequestedRole(_selectedRole)) {
        try {
          await Supabase.instance.client.auth.signOut(
            scope: SignOutScope.local,
          );
        } catch (_) {}
        if (!mounted) return;

        unawaited(
          Navigator.of(context).pushReplacement(
            MaterialPageRoute<void>(
              builder: (_) => AuthErrorScreen(
                title: 'Lỗi Xác thực / Sai quyền',
                message:
                    'Tài khoản "${profile.email}" thuộc vai trò ${profile.roleLabel}, không khớp với không gian $_selectedRoleLabel mà bạn đã chọn.',
                details:
                    'Vui lòng quay lại màn hình Đăng nhập và chọn đúng vai trò "${profile.roleLabel}".',
                signOutBeforeRedirect: false,
              ),
            ),
          ),
        );
        return;
      }

      // Hợp lệ -> Rẽ nhánh rõ ràng sang không gian Sinh viên (/sv) hoặc Giảng viên (/gv).
      unawaited(
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute<void>(
            settings: RouteSettings(
              name: profile.isLecturer ? '/gv' : '/sv',
            ),
            builder: (_) => HomePage(
              profilesService: _profilesService,
              requiredRole: profile.isLecturer ? 'lecturer' : 'student',
              initialProfile: profile,
              initialWarning: result.warning,
            ),
          ),
          (_) => false,
        ),
      );
    } catch (error) {
      if (mounted) {
        setState(() => _isVerifyingRole = false);
        showAuthErrorSnackBar(context, error);
      }
    }
  }

  void _handleSignInComplete(AuthResponse response) {
    if (response.session != null) {
      unawaited(_verifyRoleAndNavigate(isSignUp: false, viaOAuth: false));
    }
  }

  void _handleSignUpComplete(AuthResponse response) {
    if (!mounted) return;

    // Supabase trả về `identities: []` không kèm lỗi nếu email đã tồn tại khi bật email confirm.
    final identities = response.user?.identities;
    if (identities != null && identities.isEmpty) {
      showAuthErrorSnackBar(
        context,
        const AuthException(
          'Email này đã được đăng ký trước đó. Vui lòng chuyển sang tab Đăng nhập.',
        ),
      );
      return;
    }

    if (response.session != null) {
      unawaited(_verifyRoleAndNavigate(isSignUp: true, viaOAuth: false));
      return;
    }

    // Khi Supabase bật xác nhận email, session là null cho tới khi người dùng bấm link xác nhận.
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            'Đăng ký tài khoản $_selectedRoleLabel thành công! Vui lòng kiểm tra hộp thư Gmail để xác nhận email trước khi đăng nhập.',
          ),
        ),
      );
  }

  void _handleSocialSuccess(Session _) {
    // Nếu Email Auth đang xử lý kiểm tra quyền thì bỏ qua sự kiện onAuthStateChange trùng lặp.
    if (_isVerifyingRole) return;
    unawaited(_verifyRoleAndNavigate(isSignUp: !_isSigningIn, viaOAuth: true));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(
        leading: Navigator.of(context).canPop()
            ? IconButton(
                tooltip: 'Về trang chủ',
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.arrow_back),
              )
            : IconButton(
                tooltip: 'Trang chủ / Thi thử',
                onPressed: () {
                  unawaited(
                    Navigator.of(context).pushReplacementNamed('/'),
                  );
                },
                icon: const Icon(Icons.home_outlined),
              ),
        title: const Text('Cổng xác thực'),
      ),
      body: SafeArea(
        child: Stack(
          children: [
            Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 460),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (!SupabaseConfig.isConfigured) ...[
                        Material(
                          color: colorScheme.secondaryContainer,
                          borderRadius: BorderRadius.circular(12),
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Icon(
                                  Icons.info_outline,
                                  color: colorScheme.onSecondaryContainer,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    'Chưa cấu hình SUPABASE_URL và SUPABASE_PUBLISHABLE_KEY trong lib/config/supabase_config.dart.',
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: colorScheme.onSecondaryContainer,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                      ],
                      Card(
                        elevation: 2,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Icon(
                                _isRecoveringPassword
                                    ? Icons.lock_reset_rounded
                                    : _selectedRole == 'lecturer'
                                    ? Icons.cast_for_education_outlined
                                    : Icons.school_outlined,
                                size: 44,
                                color: _selectedRole == 'lecturer'
                                    ? colorScheme.primary
                                    : const Color(0xFF16A34A),
                              ),
                              const SizedBox(height: 12),
                              Text(
                                _headerTitle,
                                textAlign: TextAlign.center,
                                style: theme.textTheme.headlineSmall?.copyWith(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                _headerSubtitle,
                                textAlign: TextAlign.center,
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: colorScheme.onSurfaceVariant,
                                ),
                              ),
                              const SizedBox(height: 20),
                              if (!_isRecoveringPassword) ...[
                                Text(
                                  'Vai trò tài khoản',
                                  style: theme.textTheme.labelLarge?.copyWith(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                SegmentedButton<String>(
                                  segments: const [
                                    ButtonSegment<String>(
                                      value: 'student',
                                      label: Text('Sinh viên'),
                                      icon: Icon(Icons.school_outlined),
                                    ),
                                    ButtonSegment<String>(
                                      value: 'lecturer',
                                      label: Text('Giảng viên'),
                                      icon: Icon(
                                        Icons.cast_for_education_outlined,
                                      ),
                                    ),
                                  ],
                                  selected: {_selectedRole},
                                  onSelectionChanged: (values) {
                                    setState(() {
                                      _selectedRole = values.first;
                                    });
                                  },
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  _isSigningIn
                                      ? 'Hệ thống sẽ kiểm tra vai trò tài khoản khớp với "$_selectedRoleLabel" trước khi vào hệ thống.'
                                      : _selectedRole == 'student'
                                      ? 'Tài khoản Sinh viên sẽ tự động được cấp MSSV (100001...) để giảng viên thêm vào lớp.'
                                      : 'Tài khoản Giảng viên có quyền tạo lớp học, thêm sinh viên bằng MSSV và chấm bài.',
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: colorScheme.onSurfaceVariant,
                                  ),
                                ),
                                const SizedBox(height: 16),
                              ],
                              SupaEmailAuth(
                                key: const ValueKey('supaEmailAuth'),
                                redirectTo: kIsWeb
                                    ? null
                                    : SupabaseConfig.oauthRedirectUrl,
                                showConfirmPasswordField: true,
                                useOtpForPasswordRecovery: true,
                                prefixIconEmail: const Icon(
                                  Icons.email_outlined,
                                ),
                                prefixIconPassword: const Icon(
                                  Icons.lock_outline,
                                ),
                                prefixIconOtp: const Icon(Icons.pin_outlined),
                                extraMetadata: {'role': _selectedRole},
                                metadataFields: [
                                  MetaDataField(
                                    key: 'full_name',
                                    label: 'Họ và tên',
                                    prefixIcon: const Icon(
                                      Icons.person_outline,
                                    ),
                                    validator: (value) {
                                      if (value == null ||
                                          value.trim().isEmpty) {
                                        return 'Vui lòng nhập họ và tên';
                                      }
                                      return null;
                                    },
                                  ),
                                ],
                                onSignInComplete: _handleSignInComplete,
                                onSignUpComplete: _handleSignUpComplete,
                                onToggleSignIn: (isSigningIn) {
                                  setState(() {
                                    _isSigningIn = isSigningIn;
                                  });
                                },
                                onToggleRecoverPassword: (isRecovering) {
                                  setState(() {
                                    _isRecoveringPassword = isRecovering;
                                  });
                                },
                                onError: (error) =>
                                    showAuthErrorSnackBar(context, error),
                              ),
                              if (!_isRecoveringPassword) ...[
                                Row(
                                  children: [
                                    const Expanded(child: Divider()),
                                    Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                      ),
                                      child: Text(
                                        'Hoặc',
                                        style: theme.textTheme.labelMedium
                                            ?.copyWith(
                                              color:
                                                  colorScheme.onSurfaceVariant,
                                            ),
                                      ),
                                    ),
                                    const Expanded(child: Divider()),
                                  ],
                                ),
                                const SizedBox(height: 16),
                                SupaSocialsAuth(
                                  key: const ValueKey('supaSocialsAuth'),
                                  colored: true,
                                  showSuccessSnackBar: false,
                                  socialProviders: const [OAuthProvider.google],
                                  nativeGoogleAuthConfig:
                                      SupabaseConfig.nativeGoogleAuthConfig,
                                  redirectUrl: kIsWeb
                                      ? null
                                      : SupabaseConfig.oauthRedirectUrl,
                                  oAuthButtonLabels: {
                                    OAuthProvider.google:
                                        'Tiếp tục với Google (Gmail)',
                                  },
                                  onSuccess: _handleSocialSuccess,
                                  onError: (error) =>
                                      showAuthErrorSnackBar(context, error),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            if (_isVerifyingRole)
              ColoredBox(
                color: Colors.black26,
                child: Center(
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 24,
                        vertical: 20,
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const CircularProgressIndicator(),
                          const SizedBox(height: 12),
                          Text(
                            'Đang kiểm tra quyền $_selectedRoleLabel...',
                            style: theme.textTheme.bodyMedium,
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
    );
  }
}
