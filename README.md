# MyOwnRestoApp

Open this directory as a Flutter project. Android connects to the POS API, SQLite, JobScheduler and Firebase Messaging through a MethodChannel.

## Code map

- `lib/main.dart` owns the station lifecycle, navigation and session. Screen extensions share the station state. Shared controls live in `lib/ui`.
- `lib/core/access_policy.dart` defines routes, entitlements and permission checks. Server-side authorization remains authoritative.
- `lib/data/pos_client.dart` scopes native calls to a staff session. Identical in-flight GETs share work. Writes always run independently.
- `lib/data/records_repository.dart` reads and shapes records. `lib/requests.dart` checks the screen generation and session before committing results.
- `lib/features/billing` contains cart rules, paise arithmetic and billing actions. Keep tax and rounding consistent with the Android validator.
- `android/app/src/main/kotlin/com/myownresto/mobile` owns offline persistence and sync. A successful local save returns a state patch. Login and full sync return complete snapshots.

## Review checks

Run the commands below before delivery. The Flutter tests mock the platform channel. On Android also check an offline bill, restart, reconnect and verify one order, KOT and payment. Confirm that switching staff clears the cart and that a different outlet cannot see the previous queue.

## Build

Use Flutter 3.50.4 with Dart 3.14.4, the Android SDK and JDK 21. Set POS_SIGNING_DIR to the private directory containing pos.p12 (alias myownresto) and password. The default is ~/.config/myownresto/android. Keep signing material and the Firebase Admin credential outside this project.

    flutter pub get
    dart analyze lib test
    flutter test
    flutter build apk --release

The APK is at build/app/outputs/flutter-apk/app-release.apk. Increment the build number in pubspec.yaml before distributing updates. android/app/src/main/res/values/config.xml holds the Android Firebase public client settings and POS origin. If moving servers, also update the domain, TLS public-key pin and public CA under res/xml and res/raw. Never disable server validation. A working backend is required for first sign-in, live features and reconciliation.

## Installation and sync

The package and signing identity match the earlier Android app. Sync all earlier bills, check server history, and sign out of the old app before installing. Flutter uses separate storage and cannot see outstanding IndexedDB transactions. A downgrade may require uninstalling the new app, which removes local data.

After online login, allow alerts and load the menu. Offline checkout stores a snapshot and stable identifier in SQLite. Reconciliation resumes at the last acknowledged order, kitchen ticket or payment. Android schedules connected work and the open app retries on reconnect. Review pending entries in Sync. Reconcile conflicts against server orders before re-entering a sale. Shared running table edits require connectivity. UPI and card buttons record a payment already collected externally.

## Coverage in 2.2.0

Open Apps to access inventory and receipts, recipes, journals and ledgers, sales and GST reports, staff, tasks, device preferences and other tools. Availability follows licence entitlements and staff permissions. Use a connected device for administrative changes. Android saves PDF and Excel exports through the system file picker.

This is an Android beta. Owners manage checkout and mandates in Plans. Use Printers for Android printing and server USB configuration. Use Menu for dish variants, extras, pricing, imports and availability. Gateway credentials stay on the server. Hardware and external services require separate verification.

Run flutter test --no-pub for standalone tests. Set QA_RESPONSES to a private JSON file mapping GET paths including query strings to QA results and access to the QA saas/access response for the five additional route and role tests. Use a full-feature test tenant with default roles. Keep this data outside source control.
