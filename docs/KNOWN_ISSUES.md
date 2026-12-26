# Known issues

Reviewed against `dev` at commit `4f0b0bb` on 26 December 2026. Remove an entry when it is fixed.

"Reproduced" means confirmed by running the code against a test database. "Code review" means found by reading the code or configuration.

## High priority

| Issue | Effect | Where | Evidence |
| --- | --- | --- | --- |
| Restore accepts any JSON object | An unrelated file **erases all data** and reports success | `backup_service.dart`, `importData` | Reproduced |
| Editing a written-off visit reopens its balance | The amount counts as both pending and written off | `new_visit_screen.dart`, `_paymentStatus` | Reproduced |
| A bill can be edited to below the amount paid | The visit's paid total no longer matches its payments | `new_visit_screen.dart`, `_saveVisit` | Reproduced |
| Release builds use the debug key | CI builds may not install over each other, forcing an uninstall that deletes data | `android/app/build.gradle.kts` | Code review |
| The PIN is easy to recover | It is an unsalted hash of 4 digits, included in backups, with no limit on attempts | `settings_provider.dart` | Code review |

**Until the restore bug is fixed:** create a new backup before every restore, and check that you picked the right file.

## Medium priority

| Issue | Effect | Where |
| --- | --- | --- |
| Payments and write-offs save in two separate steps | A crash between them leaves the wrong balance | `visit_provider.dart` |
| Collected and profit use the visit date | Money received today for an old visit is missing from today's figures | `report_dao.dart` |
| Restore doesn't reschedule notifications | Restored appointments have no reminders until edited | `backup_restore_screen.dart` |
| Restore doesn't reload settings or packages | Old values can show until the app restarts | `backup_restore_screen.dart` |
| Foreign keys are not enforced | Records can point to rows that no longer exist | `app_database.dart` |
| Migration errors are ignored | A failed upgrade can go unnoticed | `app_database.dart` |
| Percentage discounts above 100% are accepted | The stored discount can be larger than the bill | `new_visit_screen.dart`, `_discountAmount` |
| Payments accept whole rupees only, but bills can include paise | A small hidden balance can remain unpaid | `new_visit_screen.dart`, `visit_detail_screen.dart` |
| A visit and its appointment are saved separately | If the second step fails, the visit may be entered twice | `new_visit_screen.dart`, `_saveVisit` |
| Services used only in packages or appointments can be deleted | Those records point to a missing service | `service_dao.dart` |
| Most providers don't handle load errors | A screen can stay on its loading spinner | `lib/core/providers/` |
| Editing a visit clears its notes | Notes on imported visits are lost | `new_visit_screen.dart`, `_saveVisit` |

## Missing actions

- A visit or payment can't be cancelled or corrected, and a write-off can't be reversed.
- A deactivated customer can't be reactivated.
- The bill screen doesn't show write-off details.
- Tapping an appointment notification doesn't open the appointment.

## Cleanup

- Remove the project `.zip` and `Notes.txt` from the repository.
- Regenerate `pubspec.lock` and the Windows plugin files, which still mention Firebase.
- Remove the unused `uuid` dependency. `excel` is also unused, but is kept for the planned report export.
- Split `new_visit_screen.dart` and `reports_home_screen.dart`, and move billing calculations out of the UI.
- Replace deprecated Flutter and `share_plus` calls.
