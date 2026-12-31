# Database

SQLite through `sqflite`. The file is `beauty_parlour.db` and the schema version is **32**. The schema and migrations are in `lib/core/database/app_database.dart`.

## Relationships

```mermaid
erDiagram
    customers ||--o{ visits : has
    customers ||--o{ appointments : books
    customers ||--o{ reminders : receives
    customers |o--o{ customers : refers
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
    customers ||--o{ bookings : makes
    bookings |o--o{ appointments : "has events"
    customers |o--o{ prepaid : "pays early"
    prepaid ||--o{ prepaid_entries : lists
    prepaid |o--o{ payments : "used by"
    staff |o--o{ visit_services : did
    staff |o--o{ appointment_services : "will do"
    products ||--o{ stock_changes : lists
    products ||--o{ visit_products : "sold as"
    services ||--o{ service_products : uses
    visits ||--o{ photos : shows
    expenses ||--o{ photos : "bill of"
    products ||--o{ service_products : "used in"
    visits ||--o{ visit_products : sells
    visits |o--o{ stock_changes : causes
    expense_categories ||--o{ expenses : groups
    expense_categories ||--o{ recurring_expenses : groups
```

Foreign keys are enforced: SQLite refuses a row that points to a missing record. They are turned on each time the database opens, after any upgrade. `package_id` columns and `visits.coupon_id` are the exception, because they were added without a foreign key. The DAOs still check before deleting, so the user gets a clear message.

Older data can contain broken links. The upgrade to version 9 and every restore repair them with `repairBrokenLinks` in `broken_links.dart`, which never deletes a row. It clears optional links and adds back a missing customer or category as an inactive "Unknown" record. A payment or bill line whose bill is gone is left as it is.

## Tables

| Table | Holds |
| --- | --- |
| `settings` | Key/value pairs (see below) |
| `customers` | Name, phone, birth date, notes, active flag, beauty details, and `referred_by`, which points to another customer |
| `customer_groups`, `customer_group_members` | The parlour's own groups, and which customers are in each |
| `customer_service_prices`, `group_service_prices` | Whole-rupee custom service prices for a customer or group |
| `categories`, `service_types`, `services` | Service catalogue |
| `packages`, `package_services` | Package definitions |
| `appointments`, `appointment_services` | Bookings and their services |
| `bookings` | Bridal bookings. Their events are the appointments with this `booking_id`. The agreed price and what is still to pay are worked out from those and their bills, never stored |
| `visits` | Bill totals, discount, balance and status. A cancelled visit has the status `CANCELLED`, a `cancelled_date` and a `cancel_reason`. `reward_used` is the loyalty reward taken off after the discount; `reward_earned` counts for the customer while the bill is paid, at the `reward_percent` it was saved with. A customer's reward is always added up from these, never stored. `invoice_number` and `gst_number` are null unless it is a GST invoice; `gst_rate` on its lines is the tax inside their price |
| `visit_services` | Bill lines. `commission` is the percentage agreed with the person in `staff_id` when the bill was saved, and `product_cost` what the products for one cost then (null on bills older than version 27) |
| `photos` | The file name and kind of each photo, with the visit or expense it belongs to. The pictures are files in the app's private `databases/photos` folder. A visit's customer must have a `photo_consent_date` |
| `staff` | The people who work here, with their commission in percent. They have no account in the app |
| `coupons` | Discount codes and their rules. A bill keeps the code and value it used in `coupon_code` and `coupon_value` |
| `prepaid`, `prepaid_entries` | Money received before the service. `prepaid` is one sum, such as a customer's credit, and `prepaid_entries` is every addition (above zero) and removal (below zero). An entry with a `payment_method` is money that changed hands. What is left is never stored: it is the entries that aren't cancelled, less the payments with this `prepaid_id` on bills that aren't cancelled |
| `products`, `stock_changes` | What the parlour sells and uses. `stock_changes` is every pack that came in (above zero) or went out (below zero). What is left is never stored: it is their sum. A change with a `visit_id` was made by saving or cancelling that bill |
| `service_products` | How much of a product a service uses, in the product's `unit`, or in packs when it has no `pack_size` |
| `visit_products` | Products on a bill, with their name, price and cost as they were then |
| `payments`, `write_offs` | Money received and balances cancelled. A write-off with a `reversed_date` no longer applies and must be left out of totals. So must a payment with a `cancelled_date` |
| `expense_categories`, `expenses` | Spending |
| `recurring_expenses` | Expenses that come back. `next_date` is the first date not yet added or skipped, and `start_date` keeps the day of the month |
| `reminders` | Log of reminder actions |
| `waiting_list`, `waiting_list_services` | Customers waiting for a free time, and what they want. `service_id` has no foreign key, so a service can still be deleted |
| `cash_closings` | One row for each closed day: opening, received, spent, expected and counted cash, the difference and a note. The figures are kept as they were at closing |

Things to know:

- Dates are ISO 8601 text. `visit_date` includes a time; `appointment_date` and package dates are `yyyy-MM-dd`.
- Booleans are stored as `0` or `1`. Money is stored as `REAL`.
- The oldest supported phones have SQLite 3.8, so queries can't use window functions or `ON CONFLICT DO UPDATE`.
- `*_snapshot` columns keep names as they were when billed.
- A query that counts or adds up visits must leave out cancelled ones. Use `notCancelled` from `bill_state.dart`.
- `visits.total_paid` and `pending_amount` are stored copies, so they must be updated along with `payments`.
- `appointments.service_id` and `service_name_snapshot` date from single-service appointments. Use `appointment_services` for the full list.

### Settings keys

`parlour_name`, `owner_name`, `phone`, `address`, `currency`, `default_payment_method`, `loyalty_percent`, `gst_on`, `gst_number`, `gst_service_rate`, `gst_product_rate`, `gst_invoice_prefix`, `gst_service_code`, `scanner_image_path`, `upi_id`, `pin_enabled`, `pin_hash`, `fingerprint_unlock`, `photo_waiting_for`, `reminder_suppress_days`, `reminder_message_template`, `payment_message_template`, `service_due_message_template`, `birthday_message_template`, `appointment_message_template`, `diwali_message_template`, `karva_chauth_message_template`, `new_year_message_template`, `wedding_message_template`, `review_message_template`, `review_link`, `bill_links`, `bill_message`, `birthday_offer`, `birthday_offer_days`, `missed_you_message_template`, `instagram`, `website`, `map_link`, `message_footer`, `hidden_features`, `setup_step`, `first_steps_hidden`, `alarms_asked`, `theme_mode`, `language`, `monthly_sales_target`, `widget_show_names`, `pending_migration_report`, `brand_tagline`, `brand_logo`, `brand_primary`, `brand_secondary`, `brand_accent`, `last_backup_at`, `backup_reminder_snoozed_until`, `unfinished_bill`

## Schema history

| Version | Change |
| --- | --- |
| 2 | Service types, and old categories such as "Rica Wax" moved under "Wax" |
| 3 | Appointments |
| 4 | Several services per appointment |
| 5 | Favourite services |
| 6 | Packages |
| 7 | Customer reminders |
| 8 | Reversing write-offs |
| 9 | Broken links repaired so foreign keys can be enforced |
| 10 | Cancelling visits and payments |
| 11 | The first parlour's branding stored in settings, because it was fixed in the app before |
| 12 | What a reminder was about (`reminders.reminder_type`) |
| 13 | When a customer usually needs a service again (`services.return_after_days`) |
| 14 | Daily cash closings (`cash_closings`) |
| 15 | Beauty details and referrals on customers |
| 16 | How long a service takes (`services.duration_minutes`) |
| 17 | Repeat bookings (`appointments.series_id`, the id of the first one) |
| 18 | Waiting list (`waiting_list`, `waiting_list_services`) |
| 19 | Discount coupons (`coupons`), and the coupon used on a bill |
| 20 | Recurring expenses (`recurring_expenses`) |
| 21 | The logo and payment QR image (`images`), as base64 text |
| 22 | Money received before the service (`prepaid`, `prepaid_entries`, `payments.prepaid_id`) |
| 23 | Bridal bookings (`bookings`, `booking_id` and `event_name` on `appointments`, `prepaid.booking_id`) |
| 24 | Products and their stock (`products`, `stock_changes`) |
| 25 | Products on bills (`visit_products`, `stock_changes.visit_id`) |
| 26 | Staff (`staff`, `staff_id` on `visit_services` and `appointment_services`, `visit_services.commission`) |
| 27 | What a service uses (`service_products`, `products.pack_size`, `products.unit`, `visit_services.product_cost`) |
| 28 | Loyalty reward (`reward_percent`, `reward_earned`, `reward_used` on `visits`) |
| 29 | GST (`gst_number`, `invoice_number`, `invoice_year` and `invoice_sequence` on `visits`; `gst_rate` on `products`, `visit_services` and `visit_products`) |
| 30 | Photos (`photos`, `customers.photo_consent_date`) |
| 31 | Customer groups and group membership (`customer_groups`, `customer_group_members`) |
| 32 | Customer and group custom service prices (`customer_service_prices`, `group_service_prices`) |

### Changing the schema

New installs and upgrades follow different code paths, so both must be updated:

1. Increase `schemaVersion`.
2. Add `_createTablesV32`, calling `_createTablesV31` first, and call it from `_onCreate`. Do the same for indexes.
3. Add the upgrade step to `_onUpgrade` for `oldVersion < 32`. Use `_addColumn` for columns and `_createIndex` for indexes. Don't ignore errors, so a failed upgrade is rolled back and tried again.
4. Add any new table to `_tables` in `backup_service.dart`, with parents before children. Otherwise it is left out of backups.
5. Update the model and DAO, then this document.
6. Test both a new install and an upgrade from the version before. `test/database_integrity_test.dart` has examples.

## Backup and restore

A backup is one JSON file containing `schemaVersion`, `exported_at` and one array per table, named `beauty_parlour_backup_YYYYMMDD_HHMM.json`.

Restoring **replaces all data**, in this order:

1. The file is checked. Unrelated, incomplete, damaged or empty files are refused, as are backups from a newer schema version or from the old Firestore version.
2. The user sees the backup's date and size and confirms.
3. A safety copy of the current data is saved in the app's private storage. If that fails, the restore stops. The newest three copies are kept.
4. The data is replaced in a single transaction, so a failure changes nothing.
5. Cached data is reloaded and appointment notifications are rescheduled.

**Undo Last Restore** on the backup screen restores the newest safety copy. Safety copies are lost if the app is uninstalled, so they don't replace real backups.

Files with `schemaVersion` 2 or higher, or a service types list, are loaded directly. Older files are converted.

- Without photos a backup is a JSON file, as before. With photos it is a zip file with that JSON as `data.json` and the pictures in `photos/` (`BackupFiles`). Both can be restored, and so can older JSON backups. Pictures are written before the data, and a picture that a restore replaced stays until its safety copy is gone, so that Undo brings it back.
- Backups are not encrypted. They contain customer details, so store them privately. PIN settings (`BackupService.deviceOnlySettings`) are left out, and a restore keeps the phone's own PIN. The language belongs to the phone in the same way. The unfinished bill (`unfinished_bill`) is left out too, and a restore removes it.
- The files written for sharing are deleted when the app next starts, once they are an hour old. Android's automatic backup to a Google account is switched off.
- The logo and payment QR image are included since schema version 21. Before that the payment image was a file, and backups held only its path. The app copies such a file into the database when it finds one, and removes the path (`scanner_image_path`).
- The home screen asks for a backup when the last one is more than 7 days old. **Later** hides this for a day.
