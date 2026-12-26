# Known issues

Reviewed against `dev` at commit `4f0b0bb` on 26 December 2026. Remove an entry when it is fixed.

"Reproduced" means confirmed by running the code against a test database. "Code review" means found by reading the code or configuration.

## High priority

| Issue | Effect | Where | Evidence |
| --- | --- | --- | --- |
| Release builds use the debug key until the owner creates the permanent one | Builds from different computers may not install over each other, forcing an uninstall that deletes data | See Release signing in `DEVELOPMENT.md` | Tested with a throwaway key |

The restore bug is fixed by Task 1.1. Phones still running an older version can lose all data if the wrong file is restored, so back up first and check the file.

Task 1.2 stops bills being edited while written off or reduced below the amount paid. Bills already affected by an older version still show wrong amounts until they are corrected: use **Reverse Write-Off** if a bill is both pending and written off, or edit the bill if its paid amount is too low.

## Medium priority

| Issue | Effect | Where |
| --- | --- | --- |

## Missing actions


## Cleanup

- Remove the project `.zip` and `Notes.txt` from the repository.
- Regenerate `pubspec.lock` and the Windows plugin files, which still mention Firebase.
- Remove the unused `uuid` dependency. `excel` is also unused, but is kept for the planned report export.
- The analyzer's 64 notes all say that Flutter's Material widgets moved to the `material_ui` package. Moving needs the owner's approval to add it: `dart fix --apply --code=migrate_design_widgets`.
- Replace deprecated Flutter and `share_plus` calls.
