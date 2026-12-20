import 'package:supabase_flutter/supabase_flutter.dart';

/// The project the app now runs on.
const String kSupabaseUrl = 'https://gwhdomxemowxefaviiog.supabase.co';
const String kSupabaseKey = 'sb_publishable_Dxhsv4g2LewVJiUjKZdH4Q_gw3si-f6';

bool _ready = false;

Future<void> initSupabase() async {
  if (_ready) return;
  await Supabase.initialize(url: kSupabaseUrl, publishableKey: kSupabaseKey);
  _ready = true;
}

SupabaseClient get sb => Supabase.instance.client;

/// The signed-in account, or null.
User? get sbUser => _ready ? Supabase.instance.client.auth.currentUser : null;
