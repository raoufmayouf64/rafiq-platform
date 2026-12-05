# Alrafiq (الرفيق) - Flutter
Teacher/student attendance and grades app. Firebase Auth (email + password, verified email) + Firestore.
- Accounts: `accounts/{uid}` holds role, names and bac number (write-once). Teachers need a verified .dz email.
- Students pick specialty, year, module and group from the published catalog at sign-up; their bac number then claims their record (create-only claim). Teachers can reset a claim in Settings.
- `flutter test` - unit and widget tests
- `rules_test/` - Firestore rules tests (`npm i firebase-tools@13 @firebase/rules-unit-testing firebase`, run with emulator, JDK 11+)
- `android/app/debug.keystore` is a throwaway debug key.
