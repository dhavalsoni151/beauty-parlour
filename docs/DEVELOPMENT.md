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
| `test/restored_records_test.dart` | What is listed after a restore, and the warning when totals changed |
| `test/backup_reminder_test.dart` | When the backup reminder appears |
| `test/bill_math_test.dart` | Discounts, rounding, clearing balances and amount fields |
| `test/save_payments_test.dart` | Payments, write-offs and appointment visits saving completely or not at all |
| `test/pin_lock_test.dart` | PIN storage, waiting after wrong PINs, and keeping the PIN out of backups |
| `test/database_integrity_test.dart` | Upgrades from version 1, broken links, foreign keys and delete checks |
| `test/collected_by_payment_date_test.dart` | Money counted in the period it was paid |
| `test/cancel_and_correct_test.dart` | Cancelling visits, correcting payments, and leaving both out of every report |
| `test/customer_management_test.dart` | Inactive customers and duplicate phone numbers |
| `test/customer_group_test.dart` | Customer groups: names, members, the list of one group, backups, and the upgrade to version 31 |
| `test/load_and_save_errors_test.dart` | Every screen's Retry, and messages when a save fails |
| `test/notification_tap_test.dart` | Opening an appointment from its notification, after the splash screen and the PIN |
| `test/package_price_test.dart` | Package amounts that must match the price |
| `test/bill_draft_test.dart` | The rules for a bill being made or edited |
| `test/unfinished_bill_test.dart` | Continuing a bill after the app closed, and asking before leaving one |
| `test/new_visit_flow_test.dart` | Making a bill from start to finish: prices, discounts, packages and part payment |
| `test/design_test.dart` | Screens keep to the shared styles, colours are easy to read, and components fit a small phone |
| `test/branding_test.dart` | Choosing the parlour's colour |
| `test/brand_images_test.dart` | The logo and payment QR image: resizing, backups, the upgrade and the Branding screen |
| `test/parlour_logo_test.dart` | Checking and fitting a logo, showing it outside the app, and keeping "Powered By" off what customers get |
| `test/brand_test.dart` | Neutral branding for new installs, and keeping the first parlour's in updates and old backups |
| `test/payment_reminder_test.dart` | Reminding customers about money they owe |
| `test/birthday_test.dart` | Upcoming birthdays, greetings and offers |
| `test/service_reminder_test.dart` | Who is due for a service again, the return time and the message |
| `test/cash_closing_test.dart` | Expected cash, closing a day and noticing later changes |
| `test/bill_share_test.dart` | Bill messages and PDF bills |
| `test/beauty_details_test.dart` | Beauty details, allergies when billing, and referrals |
| `test/phone_service_test.dart` | WhatsApp numbers, sharing in a customer's chat, calling, and choosing a contact |
| `test/appointment_calendar_test.dart` | End times, overlapping bookings, and the day and week views |
| `test/repeat_booking_test.dart` | Repeat bookings, changing later ones, and confirmation messages |
| `test/waiting_list_test.dart` | Waiting list, offering freed times, and missed appointments |
| `test/home_test.dart` | The home screen's figures, last 5 visits and appointments, the bottom bar and Back |
| `test/screen_layout_test.dart` | Customer balances, sending reminders in turn, services by type, expenses and the sales chart |
| `test/feedback_test.dart` | Placeholders while loading, short messages, Undo and reduced motion |
| `test/translations_test.dart` | Every text has a Hindi and a Gujarati translation, with the same values, and none is left over; changing the language |
| `test/screen_sizes_hindi_test.dart`, `test/screen_sizes_gujarati_test.dart` | Every screen in these languages on a phone, and on a small one with 200% text. They need a font of macOS and are skipped elsewhere |
| `test/screen_sizes_test.dart` | Every screen on a small phone with 200% text, a phone on its side and a tablet, and in light and dark with every ready-made colour |
| `test/dark_theme_test.dart` | Choosing light or dark, and that payment codes and logos stay on white |
| `test/more_menu_test.dart` | The More menu on a short screen |
| `test/campaign_and_review_test.dart` | Festival messages and review requests |
| `test/price_list_test.dart` | The PDF price list |
| `test/report_export_test.dart` | Comparing periods and exporting reports to Excel |
| `test/targets_and_recurring_expenses_test.dart` | The monthly sales target and recurring expenses |
| `test/home_widget_test.dart` | The home screen widget's queries, and hiding names |
| `test/message_footer_test.dart` | Contact details at the end of shared messages |
| `test/feature_switches_test.dart` | Hiding features a parlour doesn't use |
| `test/lock_overlay_test.dart` | The PIN lock hides the whole app, and Back can't get behind it |
| `test/record_import_test.dart` | Importing customers and services from Excel and CSV files |
| `test/upi_test.dart` | UPI IDs, payment links and the QR code for a bill |
| `test/starter_services_test.dart` | Adding common services with the parlour's own prices |
| `test/prepaid_credit_test.dart` | Customer credit: counted once, never below zero, and given back when a bill is cancelled |
| `test/prepaid_package_test.dart` | Prepaid packages: sessions come to exactly the price, only paid ones can be used, and a cancelled bill returns its session |
| `test/gift_voucher_test.dart` | Gift vouchers: unique codes, full and part use by anyone, and expired or used-up ones refused |
| `test/bridal_booking_test.dart` | Bridal bookings: agreed price, payments used by the bills once, settling, and the upgrade to version 23 |
| `test/product_sale_test.dart` | Products on bills: stock follows every change to the bill, and reports keep them apart from services |
| `test/fingerprint_test.dart` | When the lock asks for a fingerprint, and that the PIN always works |
| `test/photo_test.dart` | Photos: consent, deletion, bills of expenses, backups with pictures, and the upgrade to version 30 |
| `test/gst_test.dart` | GST invoices: numbers, tax inside the price, saved rates, and the upgrade to version 29 |
| `test/loyalty_test.dart` | Rewards earned and used on bills, edits, cancellations, and the upgrade to version 28 |
| `test/service_profit_test.dart` | What a service uses, the cost kept on each bill, and the report |
| `test/staff_test.dart` | Staff on bills and appointments, their report and commission, and overlapping appointments |
| `test/product_stock_test.dart` | Products: stock from its history, low-stock warnings, and the upgrade to version 24 |
| `test/advance_test.dart` | Advances for appointments: used on the bill, and settled when the appointment is cancelled |
| `test/first_use_test.dart` | The first steps on the home screen, and that the demo never touches real records |
| `test/setup_file_test.dart` | Setup files: what they hold, what is refused, and loading one in the set-up |
| `test/setup_test.dart` | Setting up a new install, and when it is skipped |
| `test/search_test.dart` | Searching everything, and its speed with a large history |
| `test/links_test.dart` | Every link in the code leads to a route |
| `test/demand_insights_test.dart` | Busy days and hours, and lost regular customers |
| `test/coupon_test.dart` | Coupon rules when applying, saving and editing a bill |
| `test/bill_editing_test.dart` | Reversing write-offs, editing rules, report totals and the upgrade from version 7 |
| `test/bill_editing_screen_test.dart` | Editing a bill, discounts, receiving a payment and reversing a write-off from the screens |

For tests that need a database, call `useTestDatabase()` from `test/support/test_database.dart` at the top of `main()`. Each test then gets its own empty database. `test/support/bills.dart` adds a sample bill. `test/support/new_visit.dart` adds sample services and opens a screen with every provider. `test/support/version1_schema.dart` has the first version's tables, for testing upgrades.

## Before a release

Try the release build on a phone, not only a debug build. Release builds leave out code they think is unused, which tests and debug builds don't show. `android/app/proguard-rules.pro` lists what must stay.

- Book an appointment with a reminder a minute or two away, leave the app, and check that the reminder appears.
- Share a bill as a PDF.

## Release signing

Android only installs an update that is signed with the same key as the installed app. The build uses the permanent key when `android/key.properties` exists. Otherwise it uses the computer's debug key, which is only for testing.

### Create the key (once, by the owner)

```bash
keytool -genkeypair -v -keystore ~/beauty-parlour-release.jks \
  -alias release -keyalg RSA -keysize 4096 -validity 10000
```

Keep the file and its passwords in two safe places, such as a password manager and a USB drive. **If they are lost, installed apps can never be updated.** Never commit them or send them by chat.

Create `android/key.properties` on the computer that builds releases. Git ignores this file:

```properties
storeFile=/full/path/to/beauty-parlour-release.jks
storePassword=...
keyAlias=release
keyPassword=...
```

For GitHub builds, add these repository secrets: `ANDROID_KEYSTORE_BASE64` (from `base64 -i beauty-parlour-release.jks`), `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS` and `ANDROID_KEY_PASSWORD`. Builds from `prod` stop if the key is missing. A password containing a backslash must have it doubled in `key.properties`.

### Move existing phones to the new key

Phones with a debug-signed app can't be updated in place, and **uninstalling deletes all data**. Apps from before 2026-12-31 also have another application ID (`com.beautyparlour.beauty_parlour`), so the new one is installed beside them. On each phone:

1. Export a backup and save it somewhere other than the phone.
2. Open the file on another device and check that it isn't empty.
3. Uninstall the old app and install the new one.
4. Restore the backup, then check the customers and recent bills.
5. Set the PIN again (backups don't include it) and upload the payment QR code.

### Google Play

The application ID is `com.elitecodetechnologies.parlour`. It can't be changed after the first upload.

Google Play needs an app bundle (`flutter build appbundle --release`) and uses Play App Signing. When setting it up, choose to provide your own app signing key and upload this one. If Google creates a different key, phones that installed the APK can't update from Google Play.

## Adding a feature

1. Add the model in `lib/core/models/`.
2. Add the table and migration; see [Changing the schema](DATABASE.md#changing-the-schema).
3. Add a DAO and export it from `database.dart`.
4. Add a provider and register it in `main.dart`.
5. Add the screen in `lib/features/<name>/` and its route in `app.dart`.
6. Add tests and update these documents.

## Adding or changing text

1. Write it in English inside `tr`, from `lib/core/l10n/l10n.dart`: `tr('Save')`. Fill in values by name: `tr('Hello {name}', {'name': customer.name})`. Write whole sentences, because the order of words differs between languages.
2. Add the English text and its translation to `assets/translations/hi.json` and `gu.json`. When the English changes, change it there too. A text without a translation is shown in English, and `test/translations_test.dart` names it.
3. Don't translate text that is stored or compared, such as a recorded reason or the headings of an import file. Translate it where it is shown, and list it in `_lookedUp` in that test.
4. Wrap the making of a PDF or Excel file in `inEnglish`, because the PDF package can't draw Hindi or Gujarati letters.

To add a language, add it to `AppLanguage`, add its file, and add its texts to `TodayWidget.kt`.
