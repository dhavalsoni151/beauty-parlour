# Database

SQLite through `sqflite`. The file is `beauty_parlour.db` and the schema version is **7**. The schema and migrations are in `lib/core/database/app_database.dart`.

## Relationships

```mermaid
erDiagram
    customers ||--o{ visits : has
    customers ||--o{ appointments : books
    customers ||--o{ reminders : receives
    categories ||--o{ service_types : groups
    categories ||--o{ services : contains
    service_types |o--o{ services : groups
    packages ||--o{ package_services : includes
    services |o--o{ package_services : "used in"
    visits ||--o{ visit_services : lists
    visits ||--o{ payments : "paid by"
    visits ||--o{ write_offs : "cancelled by"
    visits |o--o{ appointments : completes
    appointments ||--o{ appointment_services : lists
    expense_categories ||--o{ expenses : groups
```

SQLite foreign keys are declared but **not enforced**, because the app doesn't turn on `PRAGMA foreign_keys`. The delete checks in the DAOs are the only protection.

## Tables

| Table | Holds |
| --- | --- |
| `settings` | Key/value pairs (see below) |
| `customers` | Name, phone, birth date, notes, active flag |
| `categories`, `service_types`, `services` | Service catalogue |
| `packages`, `package_services` | Package definitions |
| `appointments`, `appointment_services` | Bookings and their services |
| `visits` | Bill totals, discount, balance and status |
| `visit_services` | Bill lines |
| `payments`, `write_offs` | Money received and balances cancelled |
| `expense_categories`, `expenses` | Spending |
| `reminders` | Log of reminder actions |

Things to know:

- Dates are ISO 8601 text. `visit_date` includes a time; `appointment_date` and package dates are `yyyy-MM-dd`.
- Booleans are stored as `0` or `1`. Money is stored as `REAL`.
- `*_snapshot` columns keep names as they were when billed.
- `visits.total_paid` and `pending_amount` are stored copies, so they must be updated along with `payments`.
- `appointments.service_id` and `service_name_snapshot` date from single-service appointments. Use `appointment_services` for the full list.

### Settings keys

`parlour_name`, `owner_name`, `phone`, `address`, `currency`, `default_payment_method`, `scanner_image_path`, `pin_enabled`, `pin_hash`, `reminder_suppress_days`, `reminder_message_template`, `pending_migration_report`

## Schema history

| Version | Change |
| --- | --- |
| 2 | Service types, and old categories such as "Rica Wax" moved under "Wax" |
| 3 | Appointments |
| 4 | Several services per appointment |
| 5 | Favourite services |
| 6 | Packages |
| 7 | Customer reminders |

### Changing the schema

New installs and upgrades follow different code paths, so both must be updated:

1. Increase `schemaVersion`.
2. Add `_createTablesV8`, calling `_createTablesV7` first, and call it from `_onCreate`. Do the same for indexes.
3. Add `_upgradeV7toV8` and call it from `_onUpgrade` when `oldVersion < 8`.
4. Add any new table to `_tables` in `backup_service.dart`, with parents before children. Otherwise it is left out of backups.
5. Update the model and DAO, then this document.
6. Test both a new install and an upgrade from version 7.

## Backup and restore

A backup is one JSON file containing `schemaVersion`, `exported_at` and one array per table, named `beauty_parlour_backup_YYYYMMDD_HHMM.json`.

Restoring **replaces all data** in a single transaction. Files with `schemaVersion` 2 or higher, or a service types list, are loaded directly. Any other file is treated as the old format and converted.

- Backups are not encrypted. They contain customer details and the PIN hash, so store them privately.
- The payment QR image is not included; only its file path is.
- Read the restore warnings in [Known issues](KNOWN_ISSUES.md) first.
