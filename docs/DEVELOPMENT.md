# Development

## Requirements

| Tool | Version |
| --- | --- |
| Flutter | 3.50.1 (the version CI uses) |
| Dart | 3.12 or later |
| Java | 17 |
| Android | compile and target SDK 36 |

Gradle 9.5.0 is downloaded by the wrapper. Run `flutter doctor` to check your setup.

## Everyday commands

```bash
flutter pub get          # install dependencies
flutter run              # run on a connected device or emulator
flutter analyze          # static checks
flutter test             # all tests
flutter build apk --release
```

The APK is written to `build/app/outputs/flutter-apk/app-release.apk`.

## Branches

The branch policy, naming and commit rules are in [README Section 9](../README.md#9-git-branching-policy--workflow).

Only `dev` and `main` exist today. Branch from `dev`, run `flutter analyze` and `flutter test`, then open a pull request into `dev`.

### Branch setup (approved, not finished)

On hold until all planned tasks are done on `dev`. Then do these in order. Someone with admin access to the GitHub repository must do steps 3 and 4.

1. Merge `feature/2.1-branches-and-ci` into `dev`, through a pull request so the new checks run once.
2. Create `prod`, `uat` and `qa` from `main`. `main` is what has been built so far, so the new work then reaches `prod` only by passing through `qa` and `uat`.
3. In **Settings → General**, make `dev` the default branch, so new pull requests target it.
4. In **Settings → Rules → Rulesets**, add one active branch ruleset for `dev`, `qa`, `uat` and `prod`:
   - Restrict deletions and block force pushes.
   - Require a pull request before merging. Use 0 required approvals while one person does most of the work, because GitHub doesn't let people approve their own pull requests.
   - Require the **Analyze and test** status check. It can be selected once it has run, in step 1.
5. Keep `main` unchanged until the first release has been built from `prod`, then delete it. It holds nothing that isn't in `dev`.

After step 4, nobody can push to `dev` directly. Every change needs a pull request.

## CI

| Workflow | Runs on | Does |
| --- | --- | --- |
| `checks.yml` | Every pull request | Fails on analyzer errors, analyzer warnings or failed tests |
| `build_apk.yml` | Pushes to `prod`, or started by hand on any branch | Runs the same checks, then builds a release APK and keeps it for 30 days |

Both use Flutter 3.50.1 and the exact package versions in `pubspec.lock`. When you upgrade Flutter, change the version in both files.

## Tests

| File | Covers |
| --- | --- |
| `test/migration_mapping_test.dart` | Old category mapping, bill arithmetic and report grouping |
| `test/appointment_models_test.dart` | Appointment model conversion |
| `test/widget_test.dart` | The app starts |
| `test/backup_restore_test.dart` | File checks, restore, old backups, safety copies and rescheduling |
| `test/backup_restore_screen_test.dart` | Undoing a restore from the screen |
| `test/backup_reminder_test.dart` | When the backup reminder appears |
| `test/bill_math_test.dart` | Discounts, rounding, clearing balances and amount fields |
| `test/save_payments_test.dart` | Payments, write-offs and appointment visits saving completely or not at all |
| `test/bill_editing_test.dart` | Reversing write-offs, editing rules, report totals and the upgrade from version 7 |
| `test/bill_editing_screen_test.dart` | Editing a bill, discounts, receiving a payment and reversing a write-off from the screens |

For tests that need a database, call `useTestDatabase()` from `test/support/test_database.dart` at the top of `main()`. Each test then gets its own empty database. `test/support/bills.dart` adds a sample bill. There are no tests yet for upgrades from versions before 7 or for creating a new bill.

## Release signing

Release builds currently use the debug key. Before distributing the app widely, create a permanent key, keep it out of Git and configure it in `android/app/build.gradle.kts`.

Android won't install an update signed with a different key. Changing the key means uninstalling the app, **which deletes its data**, so export a backup from every device first.

The app will be published on Google Play, which needs an app bundle (`flutter build appbundle --release`) and uses Play App Signing. Give Google Play the same signing key used for direct installs. Otherwise phones that installed the APK can't update from Google Play.

## Adding a feature

1. Add the model in `lib/core/models/`.
2. Add the table and migration; see [Changing the schema](DATABASE.md#changing-the-schema).
3. Add a DAO and export it from `database.dart`.
4. Add a provider and register it in `main.dart`.
5. Add the screen in `lib/features/<name>/` and its route in `app.dart`.
6. Add tests and update these documents.
