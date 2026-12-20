import 'package:firebase_auth/firebase_auth.dart' show FirebaseAuth;

import '../assignments.dart';
import '../auth_service.dart';
import '../store.dart';
import 'supabase_assignments.dart';
import 'sb.dart';
import 'supabase_auth_service.dart';
import 'supabase_store.dart';

/// The one place that says which backend is behind the app.

AuthService newAuthService() =>
    kUseSupabase ? SupabaseAuthService() : FirebaseAuthService();

AssignmentService newAssignmentService() =>
    kUseSupabase ? SupabaseAssignmentService() : FirestoreAssignmentService();

DataStore newStore(String uid) =>
    kUseSupabase ? SupabaseStore(uid) : FirestoreStore(uid);

/// The signed-in account id, whichever backend holds the session.
String? get currentUid =>
    kUseSupabase ? sbUser?.id : FirebaseAuth.instance.currentUser?.uid;

bool get signedInNow => currentUid != null;
