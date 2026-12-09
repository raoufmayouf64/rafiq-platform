import 'package:firebase_core/firebase_core.dart';

/// The manager app's own registration in project rafiq-platform-cad61, so the
/// two apps do not share one install identity. Same backend, same rules; these
/// identifiers are not secrets, access is enforced by firestore.rules.
const firebaseOptionsAdmin = FirebaseOptions(
  apiKey: 'AIzaSyDx8DzckcZOZd3ncZvyYYnQyWfRYHGc6ko',
  appId: '1:903569147756:android:2609074a104e544f949549',
  messagingSenderId: '903569147756',
  projectId: 'rafiq-platform-cad61',
  storageBucket: 'rafiq-platform-cad61.firebasestorage.app',
);
