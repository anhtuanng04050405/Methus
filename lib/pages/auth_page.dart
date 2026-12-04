import 'dart:async';

import 'package:demo_app/config/supabase_config.dart';
import 'package:demo_app/pages/home_page.dart';
import 'package:demo_app/screen/auth_error_screen.dart';
import 'package:demo_app/services/profiles_service.dart';
import 'package:demo_app/utils/auth_error_helper.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:supabase_auth_ui/supabase_auth_ui.dart';

/// Cổng xác thực (`/dang-nhap`) thiết kế theo phong cách Methus:
/// - Chuyển tab `Đăng nhập` / `Đăng ký` có gạch chân xanh đậm `#1B3B2E`.
/// - Giữ đầy đủ: chọn vai trò (`Sinh viên` / `Giảng viên`), quên mật khẩu bằng OTP,
///   đăng ký tài khoản mới (`Tạo tài khoản`) và Google OAuth.
/// - Chặn đăng nhập bằng Google nếu tài khoản Google đó chưa từng đăng ký trên hệ thống.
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
  static const _bgSurface = Color(0xFFF7F8F7);
  static const _appBar = Color(0xFFDBEDDB);
  static const _forestGreen = Color(0xFF1B3B2E);
  static const _textPrimary = Color(0xFF111827);
  static const _textMuted = Color(0xFF6B7280);
  static const _cardBorder = Color(0xFFE2E8E4);
  static const _inputBorder = Color(0xFFCFD8D3);
  static const _scrollTransitionDistance = 80.0;

  static final _emailRegex = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  late final ProfilesService _profilesService;
  final ScrollController _scrollController = ScrollController();
  final ValueNotifier<double> _scrollProgress = ValueNotifier<double>(0.0);

  final _formKey = GlobalKey<FormState>();
  final _fullNameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _confirmPasswordCtrl = TextEditingController();
  final _otpCtrl = TextEditingController();
  final _newPasswordCtrl = TextEditingController();
  final _confirmNewPasswordCtrl = TextEditingController();

  late String _selectedRole;
  bool _isSigningIn = true;
  bool _isRecoveringPassword = false;
  bool _isEnteringOtp = false;
  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;
  bool _isSubmitting = false;
  bool _isVerifyingRole = false;
  bool _didReadRouteArgs = false;
  String? _inlineAlertMessage;

  @override
  void initState() {
    super.initState();
    _profilesService = widget.profilesService ?? ProfilesService();
    _selectedRole = widget.initialRole == 'lecturer' ? 'lecturer' : 'student';
    _scrollController.addListener(_onScroll);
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

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final t = (_scrollController.offset / _scrollTransitionDistance).clamp(
      0.0,
      1.0,
    );
    if ((t - _scrollProgress.value).abs() > 0.005 || t == 0.0 || t == 1.0) {
      _scrollProgress.value = t;
    }
  }

  @override
  void dispose() {
    _scrollController
      ..removeListener(_onScroll)
      ..dispose();
    _scrollProgress.dispose();
    _fullNameCtrl.dispose();
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    _confirmPasswordCtrl.dispose();
    _otpCtrl.dispose();
    _newPasswordCtrl.dispose();
    _confirmNewPasswordCtrl.dispose();
    super.dispose();
  }

  String get _headerTitle {
    if (_isRecoveringPassword) return 'Quên mật khẩu';
    return _isSigningIn ? 'Đăng nhập' : 'Đăng ký';
  }

  String get _selectedRoleLabel =>
      _selectedRole == 'lecturer' ? 'Giảng viên' : 'Sinh viên';

  void _switchAuthTab(bool signIn) {
    if (_isSigningIn == signIn && !_isRecoveringPassword) return;
    _formKey.currentState?.reset();
    setState(() {
      _isSigningIn = signIn;
      _isRecoveringPassword = false;
      _isEnteringOtp = false;
      _inlineAlertMessage = null;
    });
  }

  void _goBackToLanding(BuildContext context) {
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    } else {
      unawaited(Navigator.of(context).pushReplacementNamed('/'));
    }
  }

  /// Kiểm tra một tài khoản Google vừa xác thực ở chế độ Đăng nhập có thực sự
  /// đã đăng ký từ trước hay chỉ vừa bị GoTrue tự sinh khi bấm Google lần đầu.
  bool _wasJustAutoCreatedByUnregisteredOAuth(User? authUser) {
    if (authUser == null) return false;
    final provider = authUser.appMetadata['provider']?.toString().toLowerCase();
    final registeredFlag =
        authUser.userMetadata?['registered_in_app'] == true ||
        authUser.userMetadata?['role'] != null;
    if (provider != 'google' || registeredFlag) return false;

    final createdAt = DateTime.tryParse(authUser.createdAt);
    if (createdAt == null) return false;
    final ageSeconds = DateTime.now()
        .toUtc()
        .difference(createdAt.toUtc())
        .inSeconds
        .abs();
    return ageSeconds < 25;
  }

  /// Bước PHÂN LUỒNG — Kiểm tra đăng ký & kiểm tra quyền vai trò.
  Future<void> _verifyRoleAndNavigate({
    required bool isSignUp,
    required bool viaOAuth,
  }) async {
    if (_isVerifyingRole || !mounted) return;
    setState(() {
      _isVerifyingRole = true;
      _inlineAlertMessage = null;
    });

    try {
      final client = Supabase.instance.client;
      final session = client.auth.currentSession;
      if (session == null) {
        if (!mounted) return;
        setState(() => _isVerifyingRole = false);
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

      // CHẶN ĐĂNG NHẬP GOOGLE NẾU CHƯA ĐĂNG KÝ TÀI KHOẢN
      if (viaOAuth && !isSignUp) {
        UserProfile? existingProfile;
        try {
          existingProfile = await _profilesService
              .getRegisteredProfileForCurrentUser();
        } catch (_) {}

        final autoCreatedNow = _wasJustAutoCreatedByUnregisteredOAuth(
          client.auth.currentUser,
        );

        if (existingProfile == null || autoCreatedNow) {
          await _profilesService.abortUnregisteredOAuthSignIn();
          try {
            await client.auth.signOut(scope: SignOutScope.local);
          } catch (_) {}
          if (!mounted) return;

          const msg =
              'Tài khoản Google này chưa được đăng ký. Vui lòng chuyển sang tab "Đăng ký" để tạo tài khoản trước khi đăng nhập.';
          setState(() {
            _isVerifyingRole = false;
            _inlineAlertMessage = msg;
          });
          showAuthErrorSnackBar(context, const AuthException(msg));
          return;
        }
      }

      // Nếu người dùng ở tab ĐĂNG KÝ với Google, đánh dấu đã đăng ký & đồng bộ vai trò đã chọn.
      if (viaOAuth && isSignUp) {
        try {
          await client.auth.updateUser(
            UserAttributes(
              data: {'role': _selectedRole, 'registered_in_app': true},
            ),
          );
        } catch (_) {}
      }

      final result = await _profilesService.loadCurrentUserProfile(
        syncRoleIfNew: isSignUp ? _selectedRole : null,
        syncFullName:
            isSignUp && _fullNameCtrl.text.trim().isNotEmpty
            ? _fullNameCtrl.text.trim()
            : null,
      );
      if (!mounted) return;

      final profile = result.profile;
      if (profile == null) {
        setState(() => _isVerifyingRole = false);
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

      // Ở tab Đăng ký, kiểm tra vai trò hồ sơ khớp với vai trò đã chọn.
      // Ở tab Đăng nhập, hệ thống tự động phân luồng theo `profile.role` đã đăng ký.
      if (isSignUp && !profile.matchesRequestedRole(_selectedRole)) {
        try {
          await client.auth.signOut(scope: SignOutScope.local);
        } catch (_) {}
        if (!mounted) return;

        setState(() => _isVerifyingRole = false);
        unawaited(
          Navigator.of(context).pushReplacement(
            MaterialPageRoute<void>(
              builder: (_) => AuthErrorScreen(
                title: 'Lỗi Xác thực / Sai quyền',
                message:
                    'Tài khoản "${profile.email}" thuộc vai trò ${profile.roleLabel}, không khớp với không gian $_selectedRoleLabel mà bạn đã chọn.',
                details:
                    'Vui lòng quay lại màn hình Đăng nhập để vào đúng không gian "${profile.roleLabel}".',
                signOutBeforeRedirect: false,
              ),
            ),
          ),
        );
        return;
      }

      // Hợp lệ -> Rẽ nhánh sang /sv hoặc /gv.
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

  Future<void> _submitEmailAuth() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _isSubmitting = true;
      _inlineAlertMessage = null;
    });

    try {
      final auth = Supabase.instance.client.auth;
      final email = _emailCtrl.text.trim();
      final password = _passwordCtrl.text.trim();

      if (_isSigningIn) {
        final response = await auth.signInWithPassword(
          email: email,
          password: password,
        );
        if (response.session != null) {
          await _verifyRoleAndNavigate(isSignUp: false, viaOAuth: false);
        }
      } else {
        final response = await auth.signUp(
          email: email,
          password: password,
          emailRedirectTo: kIsWeb ? null : SupabaseConfig.oauthRedirectUrl,
          data: {
            'full_name': _fullNameCtrl.text.trim(),
            'role': _selectedRole,
            'registered_in_app': true,
          },
        );

        if (!mounted) return;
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
          await _verifyRoleAndNavigate(isSignUp: true, viaOAuth: false);
          return;
        }

        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text(
                'Đăng ký tài khoản $_selectedRoleLabel thành công! Vui lòng kiểm tra hộp thư Gmail để xác nhận email trước khi đăng nhập.',
              ),
            ),
          );
        _switchAuthTab(true);
      }
    } catch (error) {
      if (mounted) showAuthErrorSnackBar(context, error);
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  Future<void> _sendRecoveryOtp() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isSubmitting = true);
    try {
      await Supabase.instance.client.auth.resetPasswordForEmail(
        _emailCtrl.text.trim(),
        redirectTo: kIsWeb ? null : SupabaseConfig.oauthRedirectUrl,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text(
              'Đã gửi mã OTP đặt lại mật khẩu tới email của bạn',
            ),
          ),
        );
      setState(() => _isEnteringOtp = true);
    } catch (error) {
      if (mounted) showAuthErrorSnackBar(context, error);
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  Future<void> _verifyOtpAndChangePassword() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isSubmitting = true);
    try {
      final auth = Supabase.instance.client.auth;
      await auth.verifyOTP(
        type: OtpType.recovery,
        email: _emailCtrl.text.trim(),
        token: _otpCtrl.text.trim(),
      );
      await auth.updateUser(
        UserAttributes(password: _newPasswordCtrl.text.trim()),
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(content: Text('Cập nhật mật khẩu thành công')),
        );
      setState(() {
        _isRecoveringPassword = false;
        _isEnteringOtp = false;
        _isSigningIn = true;
        _otpCtrl.clear();
        _newPasswordCtrl.clear();
        _confirmNewPasswordCtrl.clear();
      });
    } catch (error) {
      if (mounted) showAuthErrorSnackBar(context, error);
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  void _handleSocialSuccess(Session _) {
    if (_isVerifyingRole || _isSubmitting) return;
    unawaited(_verifyRoleAndNavigate(isSignUp: !_isSigningIn, viaOAuth: true));
  }

  InputDecoration _methusInputDecoration({
    required String hintText,
    Widget? suffixIcon,
  }) {
    return InputDecoration(
      hintText: hintText,
      hintStyle: const TextStyle(color: Color(0xFF9CA3AF), fontSize: 14.5),
      filled: true,
      fillColor: Colors.white,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      suffixIcon: suffixIcon,
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: _inputBorder),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: _forestGreen, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: Color(0xFFDC2626)),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: Color(0xFFDC2626), width: 1.5),
      ),
    );
  }

  PreferredSizeWidget _buildTopHeader(BuildContext context) {
    final topInset = MediaQuery.paddingOf(context).top;

    return PreferredSize(
      preferredSize: Size.fromHeight(68 + topInset),
      child: ValueListenableBuilder<double>(
        valueListenable: _scrollProgress,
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
        child: SafeArea(
          bottom: false,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 960),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 8,
                ),
                child: Row(
                  children: [
                    InkWell(
                      borderRadius: BorderRadius.circular(10),
                      onTap: () => _goBackToLanding(context),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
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
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.4,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Spacer(),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: _textPrimary,
                        side: const BorderSide(color: Color(0xFFD5DDD8)),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 10,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: () => _goBackToLanding(context),
                      icon: const Icon(Icons.arrow_back_rounded, size: 18),
                      label: const Text(
                        'Trang chủ',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Scaffold(
      backgroundColor: _bgSurface,
      appBar: _buildTopHeader(context),
      body: SafeArea(
        child: Stack(
          children: [
            Center(
              child: SingleChildScrollView(
                controller: _scrollController,
                padding: const EdgeInsets.all(24),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 440),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (!SupabaseConfig.isConfigured) ...[
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: colorScheme.secondaryContainer,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            'Chưa cấu hình SUPABASE_URL và SUPABASE_PUBLISHABLE_KEY trong lib/config/supabase_config.dart.',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colorScheme.onSecondaryContainer,
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                      ],
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 28,
                          vertical: 30,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: _cardBorder),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.03),
                              blurRadius: 16,
                              offset: const Offset(0, 6),
                            ),
                          ],
                        ),
                        child: Form(
                          key: _formKey,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              // Logo `m` ở giữa đỉnh form giống mẫu Methus
                              Center(
                                child: Container(
                                  width: 40,
                                  height: 40,
                                  decoration: BoxDecoration(
                                    color: _forestGreen,
                                    borderRadius: BorderRadius.circular(11),
                                  ),
                                  alignment: Alignment.center,
                                  child: const Text(
                                    'm',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 24,
                                      fontWeight: FontWeight.w800,
                                      fontFamily: 'serif',
                                      height: 1,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 14),
                              Text(
                                _headerTitle,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  color: _textPrimary,
                                  fontSize: 24,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.4,
                                ),
                              ),
                              const SizedBox(height: 18),
                              if (!_isRecoveringPassword) ...[
                                _buildMethusTabs(),
                                const SizedBox(height: 18),
                                if (!_isSigningIn) ...[
                                  _buildRoleSelector(),
                                  const SizedBox(height: 16),
                                ],
                              ],
                              if (_inlineAlertMessage != null) ...[
                                Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFFEF2F2),
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                      color: const Color(0xFFFECACA),
                                    ),
                                  ),
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      const Icon(
                                        Icons.error_outline,
                                        color: Color(0xFFDC2626),
                                        size: 18,
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          _inlineAlertMessage!,
                                          style: const TextStyle(
                                            color: Color(0xFF991B1B),
                                            fontSize: 12.5,
                                            height: 1.4,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 16),
                              ],
                              if (_isRecoveringPassword)
                                _buildRecoveryForm()
                              else
                                _buildSignInOrSignUpForm(),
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
                            'Đang kiểm tra tài khoản $_selectedRoleLabel...',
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

  Widget _buildMethusTabs() {
    return Container(
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: Color(0xFFE5E7EB))),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          _AuthUnderlineTab(
            key: const ValueKey('signInTabButton'),
            label: 'Đăng nhập',
            selected: _isSigningIn,
            onTap: () => _switchAuthTab(true),
          ),
          const SizedBox(width: 24),
          _AuthUnderlineTab(
            key: const ValueKey('toggleSignInButton'),
            label: 'Đăng ký',
            selected: !_isSigningIn,
            onTap: () => _switchAuthTab(false),
          ),
        ],
      ),
    );
  }

  Widget _buildRoleSelector() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Vai trò tài khoản',
          style: TextStyle(
            color: _textPrimary,
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: const Color(0xFFF3F6F4),
            borderRadius: BorderRadius.circular(11),
            border: Border.all(color: _cardBorder),
          ),
          child: Row(
            children: [
              Expanded(
                child: _RolePillOption(
                  label: 'Sinh viên',
                  icon: Icons.school_outlined,
                  selected: _selectedRole == 'student',
                  onTap: () => setState(() => _selectedRole = 'student'),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: _RolePillOption(
                  label: 'Giảng viên',
                  icon: Icons.cast_for_education_outlined,
                  selected: _selectedRole == 'lecturer',
                  onTap: () => setState(() => _selectedRole = 'lecturer'),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSignInOrSignUpForm() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!_isSigningIn) ...[
          const _FieldLabel('Họ và tên'),
          const SizedBox(height: 6),
          TextFormField(
            key: const ValueKey('fullNameField'),
            controller: _fullNameCtrl,
            textInputAction: TextInputAction.next,
            decoration: _methusInputDecoration(hintText: 'Nguyễn Văn A'),
            validator: (value) {
              if (value == null || value.trim().isEmpty) {
                return 'Vui lòng nhập họ và tên';
              }
              return null;
            },
          ),
          const SizedBox(height: 14),
        ],
        const _FieldLabel('Email'),
        const SizedBox(height: 6),
        TextFormField(
          key: const ValueKey('emailField'),
          controller: _emailCtrl,
          keyboardType: TextInputType.emailAddress,
          autofillHints: const [AutofillHints.email],
          textInputAction: TextInputAction.next,
          decoration: _methusInputDecoration(
            hintText: 'email@university.edu.vn',
          ),
          validator: (value) {
            final trimmed = value?.trim() ?? '';
            if (trimmed.isEmpty || !_emailRegex.hasMatch(trimmed)) {
              return 'Vui lòng nhập địa chỉ email hợp lệ';
            }
            return null;
          },
        ),
        const SizedBox(height: 14),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const _FieldLabel('Mật khẩu'),
            if (_isSigningIn)
              TextButton(
                style: TextButton.styleFrom(
                  foregroundColor: _forestGreen,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                onPressed: () {
                  _formKey.currentState?.reset();
                  setState(() {
                    _isRecoveringPassword = true;
                    _isEnteringOtp = false;
                    _inlineAlertMessage = null;
                  });
                },
                child: const Text(
                  'Quên mật khẩu?',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 6),
        TextFormField(
          key: const ValueKey('passwordField'),
          controller: _passwordCtrl,
          obscureText: _obscurePassword,
          textInputAction: _isSigningIn
              ? TextInputAction.done
              : TextInputAction.next,
          decoration: _methusInputDecoration(
            hintText: '••••••••',
            suffixIcon: IconButton(
              onPressed: () =>
                  setState(() => _obscurePassword = !_obscurePassword),
              icon: Icon(
                _obscurePassword
                    ? Icons.visibility_outlined
                    : Icons.visibility_off_outlined,
                size: 19,
                color: _textMuted,
              ),
            ),
          ),
          validator: (value) {
            if (value == null || value.length < 6) {
              return 'Mật khẩu phải có ít nhất 6 ký tự';
            }
            return null;
          },
          onFieldSubmitted: (_) {
            if (_isSigningIn) unawaited(_submitEmailAuth());
          },
        ),
        if (!_isSigningIn) ...[
          const SizedBox(height: 14),
          const _FieldLabel('Xác nhận mật khẩu'),
          const SizedBox(height: 6),
          TextFormField(
            key: const ValueKey('confirmPasswordField'),
            controller: _confirmPasswordCtrl,
            obscureText: _obscureConfirmPassword,
            textInputAction: TextInputAction.done,
            decoration: _methusInputDecoration(
              hintText: '••••••••',
              suffixIcon: IconButton(
                onPressed: () => setState(
                  () => _obscureConfirmPassword = !_obscureConfirmPassword,
                ),
                icon: Icon(
                  _obscureConfirmPassword
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                  size: 19,
                  color: _textMuted,
                ),
              ),
            ),
            validator: (value) {
              if (value != _passwordCtrl.text) {
                return 'Mật khẩu xác nhận không khớp';
              }
              return null;
            },
            onFieldSubmitted: (_) => unawaited(_submitEmailAuth()),
          ),
        ],
        const SizedBox(height: 20),
        FilledButton(
          key: const ValueKey('primaryAuthSubmitButton'),
          style: FilledButton.styleFrom(
            backgroundColor: _forestGreen,
            foregroundColor: Colors.white,
            minimumSize: const Size.fromHeight(48),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          onPressed: _isSubmitting ? null : _submitEmailAuth,
          child: _isSubmitting
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : Text(
                  _isSigningIn ? 'Đăng nhập' : 'Tạo tài khoản',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
        ),
        const SizedBox(height: 18),
        Row(
          children: [
            const Expanded(child: Divider(color: Color(0xFFE5E7EB))),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Text(
                'Hoặc',
                style: TextStyle(
                  color: _textMuted.withValues(alpha: 0.9),
                  fontSize: 12.5,
                ),
              ),
            ),
            const Expanded(child: Divider(color: Color(0xFFE5E7EB))),
          ],
        ),
        const SizedBox(height: 14),
        SupaSocialsAuth(
          key: const ValueKey('supaSocialsAuth'),
          colored: true,
          showSuccessSnackBar: false,
          socialProviders: const [OAuthProvider.google],
          nativeGoogleAuthConfig: SupabaseConfig.nativeGoogleAuthConfig,
          redirectUrl: kIsWeb ? null : SupabaseConfig.oauthRedirectUrl,
          oAuthButtonLabels: {
            OAuthProvider.google: _isSigningIn
                ? 'Tiếp tục với Google (Gmail)'
                : 'Đăng ký với Google (Gmail)',
          },
          onSuccess: _handleSocialSuccess,
          onError: (error) => showAuthErrorSnackBar(context, error),
        ),
        if (_isSigningIn) ...[
          const SizedBox(height: 8),
          const Text.rich(
            TextSpan(
              style: TextStyle(color: _textMuted, fontSize: 11.5),
              children: [
                TextSpan(
                  text: 'Lưu ý: ',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: _textPrimary,
                  ),
                ),
                TextSpan(
                  text:
                      'Đăng nhập Google chỉ áp dụng cho tài khoản đã đăng ký.',
                ),
              ],
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ],
    );
  }

  Widget _buildRecoveryForm() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Nhập email để nhận mã OTP và đặt lại mật khẩu ngay trong ứng dụng.',
          textAlign: TextAlign.center,
          style: TextStyle(color: _textMuted, fontSize: 13.5),
        ),
        const SizedBox(height: 16),
        const _FieldLabel('Email'),
        const SizedBox(height: 6),
        TextFormField(
          key: const ValueKey('emailField'),
          controller: _emailCtrl,
          keyboardType: TextInputType.emailAddress,
          decoration: _methusInputDecoration(
            hintText: 'email@university.edu.vn',
          ),
          validator: (value) {
            final trimmed = value?.trim() ?? '';
            if (trimmed.isEmpty || !_emailRegex.hasMatch(trimmed)) {
              return 'Vui lòng nhập địa chỉ email hợp lệ';
            }
            return null;
          },
        ),
        if (!_isEnteringOtp) ...[
          const SizedBox(height: 18),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: _forestGreen,
              foregroundColor: Colors.white,
              minimumSize: const Size.fromHeight(48),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            onPressed: _isSubmitting ? null : _sendRecoveryOtp,
            child: const Text(
              'Gửi mã OTP đặt lại mật khẩu',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ] else ...[
          const SizedBox(height: 14),
          const _FieldLabel('Nhập mã OTP'),
          const SizedBox(height: 6),
          TextFormField(
            key: const ValueKey('otpField'),
            controller: _otpCtrl,
            keyboardType: TextInputType.number,
            decoration: _methusInputDecoration(hintText: '123456'),
            validator: (value) {
              if (value == null || value.trim().isEmpty) {
                return 'Vui lòng nhập mã OTP';
              }
              return null;
            },
          ),
          const SizedBox(height: 14),
          const _FieldLabel('Nhập mật khẩu mới'),
          const SizedBox(height: 6),
          TextFormField(
            key: const ValueKey('newPasswordField'),
            controller: _newPasswordCtrl,
            obscureText: true,
            decoration: _methusInputDecoration(hintText: '••••••••'),
            validator: (value) {
              if (value == null || value.length < 6) {
                return 'Mật khẩu phải có ít nhất 6 ký tự';
              }
              return null;
            },
          ),
          const SizedBox(height: 14),
          const _FieldLabel('Xác nhận mật khẩu'),
          const SizedBox(height: 6),
          TextFormField(
            key: const ValueKey('confirmNewPasswordField'),
            controller: _confirmNewPasswordCtrl,
            obscureText: true,
            decoration: _methusInputDecoration(hintText: '••••••••'),
            validator: (value) {
              if (value != _newPasswordCtrl.text) {
                return 'Mật khẩu xác nhận không khớp';
              }
              return null;
            },
          ),
          const SizedBox(height: 18),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: _forestGreen,
              foregroundColor: Colors.white,
              minimumSize: const Size.fromHeight(48),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            onPressed: _isSubmitting ? null : _verifyOtpAndChangePassword,
            child: const Text(
              'Đổi mật khẩu',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
        const SizedBox(height: 10),
        TextButton(
          style: TextButton.styleFrom(foregroundColor: _forestGreen),
          onPressed: () {
            _formKey.currentState?.reset();
            setState(() {
              _isRecoveringPassword = false;
              _isEnteringOtp = false;
            });
          },
          child: const Text('Quay lại đăng nhập'),
        ),
      ],
    );
  }
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        color: _AuthPageState._textPrimary,
        fontSize: 13.5,
        fontWeight: FontWeight.w700,
      ),
    );
  }
}

class _AuthUnderlineTab extends StatelessWidget {
  const _AuthUnderlineTab({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(8)),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: selected
                  ? _AuthPageState._forestGreen
                  : Colors.transparent,
              width: 2.5,
            ),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected
                ? _AuthPageState._forestGreen
                : _AuthPageState._textPrimary,
            fontSize: 15,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

class _RolePillOption extends StatelessWidget {
  const _RolePillOption({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 10),
        decoration: BoxDecoration(
          color: selected ? _AuthPageState._forestGreen : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 17,
              color: selected ? Colors.white : _AuthPageState._textPrimary,
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: selected ? Colors.white : _AuthPageState._textPrimary,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
