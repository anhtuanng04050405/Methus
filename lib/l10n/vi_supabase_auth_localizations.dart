import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:supabase_auth_ui/supabase_auth_ui.dart';

/// Vietnamese localizations for [SupabaseAuthUILocalizations].
class ViSupabaseAuthLocalizations extends SupabaseAuthUILocalizations {
  ViSupabaseAuthLocalizations([super.locale = 'vi']);

  static const LocalizationsDelegate<SupabaseAuthUILocalizations> delegate =
      _ViSupabaseAuthLocalizationsDelegate();

  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        ...SupabaseAuthUILocalizations.localizationsDelegates,
      ];

  static const List<Locale> supportedLocales = <Locale>[
    Locale('vi'),
    Locale('en'),
  ];

  @override
  String get enterEmail => 'Nhập email (Gmail) của bạn';

  @override
  String get validEmailError => 'Vui lòng nhập địa chỉ email hợp lệ';

  @override
  String get enterPassword => 'Nhập mật khẩu';

  @override
  String get passwordLengthError => 'Mật khẩu phải có ít nhất 6 ký tự';

  @override
  String get signIn => 'Đăng nhập';

  @override
  String get signUp => 'Đăng ký';

  @override
  String get forgotPassword => 'Quên mật khẩu?';

  @override
  String get dontHaveAccount => 'Chưa có tài khoản? Đăng ký ngay';

  @override
  String get haveAccount => 'Đã có tài khoản? Đăng nhập';

  @override
  String get sendPasswordReset => 'Gửi mã OTP đặt lại mật khẩu';

  @override
  String get passwordResetSent =>
      'Đã gửi mã OTP đặt lại mật khẩu tới email của bạn';

  @override
  String get backToSignIn => 'Quay lại đăng nhập';

  @override
  String get unexpectedError => 'Đã xảy ra lỗi không mong muốn';

  @override
  String get requiredFieldError => 'Trường này là bắt buộc';

  @override
  String get confirmPasswordError => 'Mật khẩu xác nhận không khớp';

  @override
  String get confirmPassword => 'Xác nhận mật khẩu';

  @override
  String get enterOtpCode => 'Nhập mã OTP';

  @override
  String get enterNewPassword => 'Nhập mật khẩu mới';

  @override
  String get changePassword => 'Đổi mật khẩu';

  @override
  String get passwordChangedSuccess => 'Cập nhật mật khẩu thành công';

  @override
  String get otpCodeError => 'Mã OTP không hợp lệ hoặc đã hết hạn';

  @override
  String get otpDisabledError => 'Tính năng OTP đang bị tắt';

  @override
  String get enterPhoneNumber => 'Nhập số điện thoại';

  @override
  String get validPhoneNumberError => 'Vui lòng nhập số điện thoại hợp lệ';

  @override
  String get continueWithMagicLink => 'Tiếp tục bằng Magic Link';

  @override
  String get checkYourEmail => 'Vui lòng kiểm tra hộp thư email!';

  @override
  String get successSignInMessage => 'Đăng nhập thành công!';

  @override
  String get updatePassword => 'Cập nhật mật khẩu';

  @override
  String get enterOneTimeCode => 'Vui lòng nhập mã xác thực đã gửi';

  @override
  String get enterCodeSent => 'Nhập mã xác thực';

  @override
  String get verifyPhone => 'Xác thực số điện thoại';

  @override
  String continueWithProvider(String provider) => 'Tiếp tục với $provider';
}

class _ViSupabaseAuthLocalizationsDelegate
    extends LocalizationsDelegate<SupabaseAuthUILocalizations> {
  const _ViSupabaseAuthLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) => locale.languageCode == 'vi';

  @override
  Future<SupabaseAuthUILocalizations> load(Locale locale) {
    return SynchronousFuture<SupabaseAuthUILocalizations>(
      ViSupabaseAuthLocalizations(locale.toString()),
    );
  }

  @override
  bool shouldReload(_ViSupabaseAuthLocalizationsDelegate old) => false;
}
