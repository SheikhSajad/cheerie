/// App-wide constants. The Supabase anon key is public by design: every
/// database call goes through server functions that check a session token.
class AppConfig {
  static const appName = 'Cheerie';
  static const supabaseUrl = 'https://ryolwbifazhxyzmkuala.supabase.co';
  static const supabaseAnonKey =
      'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6InJ5b2x3YmlmYXpoeHl6bWt1YWxhIiwicm9sZSI6ImFub24iLCJpYXQiOjE3NzM1OTkzMjEsImV4cCI6MjA4OTE3NTMyMX0.D7ND55aI6nodLOVZFBEu8z7jhIR1lWydG0uLKc48JKw';

  /// Public web address of the app (Flutter web build). Used in WhatsApp
  /// messages so members can open the app from a link.
  static const webUrl = 'https://cheerie.sbnapps.com';

  /// Spin animation length — identical on every device so all screens reveal together.
  static const spinMs = 3500;
}
