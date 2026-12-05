# Alrafiq (الرفيق) - Flutter
Teacher/student attendance and grades app. Firebase Auth (email + password, verified email) + Firestore.
- Accounts: `accounts/{uid}` holds role, names and bac number (write-once). Teachers need a verified .dz email.
- Students claim their record with course code + their account's bac number (create-only claim). Teachers can reset a claim in Settings.
- Demo data: Settings "load sample data" / empty-state button fills synthetic students in the signed-in teacher's own data only.
- `flutter test` - unit and widget tests
- `rules_test/` - Firestore rules tests (`npm i firebase-tools@13 @firebase/rules-unit-testing firebase`, run with emulator, JDK 11+)
- `android/app/debug.keystore` is a throwaway debug key.
