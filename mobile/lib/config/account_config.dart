/// Where accounts live: a Supabase project in the EU (Frankfurt).
///
/// Set at build time, so the values are not in the code:
///   flutter build web --dart-define=SUPABASE_URL=https://xyz.supabase.co \
///     --dart-define=SUPABASE_PUBLISHABLE_KEY=sb_publishable_...
/// The publishable key (sb_publishable_…, or the older "anon" key) is meant
/// to be public: row level security in supabase/schema.sql decides what it
/// may do. Never use a secret
/// (sb_secret_… or service_role) key here.
///
/// Without these values the app works as before, with no account option.
class AccountConfig {
  static const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  static const supabaseKey = String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');

  static bool get enabled => supabaseUrl.isNotEmpty && supabaseKey.isNotEmpty;
}
