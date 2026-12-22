import 'package:supabase_flutter/supabase_flutter.dart';

/// The project the app now runs on.
const String kSupabaseUrl = 'https://gwhdomxemowxefaviiog.supabase.co';
const String kSupabaseKey = 'sb_publishable_Dxhsv4g2LewVJiUjKZdH4Q_gw3si-f6';

/// Which database the app talks to.
///
/// Firebase is the app's own backend: its project holds the accounts, the
/// university tree and the modules the app has been used with. The Supabase
/// build stays available behind `--dart-define=RAFIQ_SUPABASE=true` while the
/// two are compared, and nothing is deleted on either side.
const bool kUseSupabase = bool.fromEnvironment('RAFIQ_SUPABASE', defaultValue: false);

bool _ready = false;

Future<void> initSupabase() async {
  if (_ready) return;
  await Supabase.initialize(url: kSupabaseUrl, publishableKey: kSupabaseKey);
  _ready = true;
}

SupabaseClient get sb => Supabase.instance.client;

/// The signed-in account, or null.
User? get sbUser => _ready ? Supabase.instance.client.auth.currentUser : null;
