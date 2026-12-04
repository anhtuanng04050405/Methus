import 'package:supabase_auth_ui/supabase_auth_ui.dart';

/// Supabase and Google OAuth configuration for demo_app.
///
/// Replace the fallback placeholder values below with your Supabase project's
/// credentials (Project Settings -> API), or pass them via `--dart-define`:
/// ```
/// flutter run --dart-define=SUPABASE_URL=... --dart-define=SUPABASE_PUBLISHABLE_KEY=...
/// ```
class SupabaseConfig {
  const SupabaseConfig._();

  static const String _placeholderUrl = 'https://YOUR_PROJECT_ID.supabase.co';
  static const String _placeholderKey = 'YOUR_SUPABASE_PUBLISHABLE_KEY';

  static const String supabaseUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'https://asdvriheihnkzawvemfj.supabase.co',
  );

  static const String supabasePublishableKey = String.fromEnvironment(
    'SUPABASE_PUBLISHABLE_KEY',
    defaultValue: 'sb_publishable_ZHsn6FcD0E8RUh_S632Y_Q_fR5kuNeg',
  );

  /// Optional Google OAuth client IDs for native mobile sign-in.
  /// When left empty, `SupaSocialsAuth` automatically uses browser OAuth.
  static const String googleWebClientId = String.fromEnvironment(
    'GOOGLE_WEB_CLIENT_ID',
    defaultValue:
        '717418522781-3uba3vpicnkt4vbgp23rmm0minca1pfi.apps.googleusercontent.com',
  );

  static const String googleIosClientId = String.fromEnvironment(
    'GOOGLE_IOS_CLIENT_ID',
    defaultValue:
        '717418522781-ra6tk8sc41s5nd2lafiti8iqap6gd9gf.apps.googleusercontent.com',
  );

  /// Custom URL scheme used for mobile OAuth callbacks.
  static const String oauthRedirectUrl = 'io.supabase.demoapp://login-callback';

  static bool get isConfigured =>
      supabaseUrl != _placeholderUrl &&
      supabasePublishableKey != _placeholderKey &&
      supabaseUrl.isNotEmpty &&
      supabasePublishableKey.isNotEmpty;

  static NativeGoogleAuthConfig? get nativeGoogleAuthConfig {
    if (googleWebClientId.isEmpty && googleIosClientId.isEmpty) {
      return null;
    }
    return NativeGoogleAuthConfig(
      webClientId: googleWebClientId.isEmpty ? null : googleWebClientId,
      iosClientId: googleIosClientId.isEmpty ? null : googleIosClientId,
    );
  }
}
