import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// Header trên cùng của trang xác thực theo phong cách Methus.
class AuthMethusTopHeader extends StatelessWidget
    implements PreferredSizeWidget {
  const AuthMethusTopHeader({
    super.key,
    required this.scrollProgress,
    required this.onBackToLanding,
    required this.topInset,
  });

  final ValueListenable<double> scrollProgress;
  final VoidCallback onBackToLanding;
  final double topInset;

  static const _bgSurface = Color(0xFFF7F8F7);
  static const _appBar = Color(0xFFDBEDDB);
  static const _forestGreen = Color(0xFF1B3B2E);
  static const _textPrimary = Color(0xFF111827);
  static const _cardBorder = Color(0xFFE2E8E4);

  @override
  Size get preferredSize => Size.fromHeight(68 + topInset);

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<double>(
      valueListenable: scrollProgress,
      builder: (context, progress, child) {
        final currentColor = Color.lerp(_bgSurface, _appBar, progress)!;
        return DecoratedBox(
          decoration: BoxDecoration(
            color: currentColor,
            border: Border(
              bottom: BorderSide(color: _cardBorder.withValues(alpha: progress)),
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
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
              child: Row(
                children: [
                  InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: onBackToLanding,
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
                  OutlinedButton(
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
                    onPressed: onBackToLanding,
                    child: const Text(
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
    );
  }
}

/// Nhãn trường nhập liệu trên trang đăng nhập / đăng ký.
class AuthFieldLabel extends StatelessWidget {
  const AuthFieldLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        color: Color(0xFF111827),
        fontSize: 13.5,
        fontWeight: FontWeight.w700,
      ),
    );
  }
}

/// Tab gạch chân chuyển đổi Đăng nhập / Đăng ký.
class AuthUnderlineTab extends StatelessWidget {
  const AuthUnderlineTab({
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
    const forestGreen = Color(0xFF1B3B2E);
    const textPrimary = Color(0xFF111827);
    return InkWell(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(8)),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: selected ? forestGreen : Colors.transparent,
              width: 2.5,
            ),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? forestGreen : textPrimary,
            fontSize: 15,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

/// Tuỳ chọn vai trò (Sinh viên / Giảng viên) ở tab Đăng ký.
class RolePillOption extends StatelessWidget {
  const RolePillOption({
    super.key,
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
    const forestGreen = Color(0xFF1B3B2E);
    const textPrimary = Color(0xFF111827);
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 10),
        decoration: BoxDecoration(
          color: selected ? forestGreen : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 17,
              color: selected ? Colors.white : textPrimary,
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: selected ? Colors.white : textPrimary,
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

/// Biểu mẫu khôi phục mật khẩu bằng OTP ngay trong ứng dụng.
class AuthOtpRecoveryForm extends StatelessWidget {
  const AuthOtpRecoveryForm({
    super.key,
    required this.emailController,
    required this.otpController,
    required this.newPasswordController,
    required this.confirmNewPasswordController,
    required this.emailRegex,
    required this.isEnteringOtp,
    required this.isSubmitting,
    required this.inputDecorationBuilder,
    required this.onSendOtp,
    required this.onVerifyAndChangePassword,
    required this.onBackToSignIn,
  });

  final TextEditingController emailController;
  final TextEditingController otpController;
  final TextEditingController newPasswordController;
  final TextEditingController confirmNewPasswordController;
  final RegExp emailRegex;
  final bool isEnteringOtp;
  final bool isSubmitting;
  final InputDecoration Function({required String hintText, Widget? suffixIcon})
      inputDecorationBuilder;
  final VoidCallback onSendOtp;
  final VoidCallback onVerifyAndChangePassword;
  final VoidCallback onBackToSignIn;

  static const _forestGreen = Color(0xFF1B3B2E);
  static const _textMuted = Color(0xFF6B7280);

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Nhập email để nhận mã OTP và đặt lại mật khẩu ngay trong ứng dụng.',
          textAlign: TextAlign.center,
          style: TextStyle(color: _textMuted, fontSize: 13.5),
        ),
        const SizedBox(height: 16),
        const AuthFieldLabel('Email'),
        const SizedBox(height: 6),
        TextFormField(
          key: const ValueKey('emailField'),
          controller: emailController,
          keyboardType: TextInputType.emailAddress,
          decoration: inputDecorationBuilder(
            hintText: 'email@university.edu.vn',
          ),
          validator: (value) {
            final trimmed = value?.trim() ?? '';
            if (trimmed.isEmpty || !emailRegex.hasMatch(trimmed)) {
              return 'Vui lòng nhập địa chỉ email hợp lệ';
            }
            return null;
          },
        ),
        if (!isEnteringOtp) ...[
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
            onPressed: isSubmitting ? null : onSendOtp,
            child: const Text(
              'Gửi mã OTP đặt lại mật khẩu',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ] else ...[
          const SizedBox(height: 14),
          const AuthFieldLabel('Nhập mã OTP'),
          const SizedBox(height: 6),
          TextFormField(
            key: const ValueKey('otpField'),
            controller: otpController,
            keyboardType: TextInputType.number,
            decoration: inputDecorationBuilder(hintText: '123456'),
            validator: (value) {
              if (value == null || value.trim().isEmpty) {
                return 'Vui lòng nhập mã OTP';
              }
              return null;
            },
          ),
          const SizedBox(height: 14),
          const AuthFieldLabel('Nhập mật khẩu mới'),
          const SizedBox(height: 6),
          TextFormField(
            key: const ValueKey('newPasswordField'),
            controller: newPasswordController,
            obscureText: true,
            decoration: inputDecorationBuilder(hintText: '••••••••'),
            validator: (value) {
              if (value == null || value.length < 6) {
                return 'Mật khẩu phải có ít nhất 6 ký tự';
              }
              return null;
            },
          ),
          const SizedBox(height: 14),
          const AuthFieldLabel('Xác nhận mật khẩu'),
          const SizedBox(height: 6),
          TextFormField(
            key: const ValueKey('confirmNewPasswordField'),
            controller: confirmNewPasswordController,
            obscureText: true,
            decoration: inputDecorationBuilder(hintText: '••••••••'),
            validator: (value) {
              if (value != newPasswordController.text) {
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
            onPressed: isSubmitting ? null : onVerifyAndChangePassword,
            child: const Text(
              'Đổi mật khẩu',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
        const SizedBox(height: 10),
        TextButton(
          style: TextButton.styleFrom(foregroundColor: _forestGreen),
          onPressed: onBackToSignIn,
          child: const Text('Quay lại đăng nhập'),
        ),
      ],
    );
  }
}
