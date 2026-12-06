/// Public client configuration injected via `--dart-define` / `--dart-define-from-file`.
/// Never place service-role keys, TURN secrets, or FCM keys here.
final class AppEnv {
  const AppEnv({
    required this.supabaseUrl,
    required this.supabaseAnonKey,
    required this.diagnosticsRelayToggleEnabled,
  });

  factory AppEnv.fromDefines() => const AppEnv(
    supabaseUrl: String.fromEnvironment('DUOLINK_SUPABASE_URL'),
    supabaseAnonKey: String.fromEnvironment('DUOLINK_SUPABASE_ANON_KEY'),
    diagnosticsRelayToggleEnabled: bool.fromEnvironment(
      'DUOLINK_ENABLE_DIAGNOSTICS_RELAY_TOGGLE',
      defaultValue: true,
    ),
  );

  final String supabaseUrl;
  final String supabaseAnonKey;
  final bool diagnosticsRelayToggleEnabled;

  bool get isSupabaseConfigured =>
      supabaseUrl.trim().isNotEmpty &&
      supabaseAnonKey.trim().isNotEmpty &&
      !supabaseUrl.contains('YOUR_PROJECT_REF');
}
