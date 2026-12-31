### Priyanka Beauty Parlour
**Last Updated:** 2026-12-31
**Current Version:** v1.0.0 (from `pubspec.yaml`; no release has been tagged yet)
**Overall Status:** 🔄 IN PROGRESS. Phases 16 and 17 were completed on 2026-12-31 and are on `dev`.
**Active Phase:** None. Phases 16 (Custom Pricing) and 17 (Client Feedback, Part 2) are finished.
**Last Completed:** Phase 17: groups in every customer search, a saved customer's number from the phone's contacts, Instagram, Google profile and review links with a bill, and a tick that saves a typed price for the customer. Before that, Phase 16: special prices for customers and groups, with its fixes (16.5).
**Next Action:** Try the implemented features on a real phone, above all a PDF bill in a customer's WhatsApp chat and the custom-pricing billing flow. After that, continue the remaining owner decisions and QA items.

---

#### 1. Project Overview
* **Description:** An offline Android app for running a beauty parlour. It replaces paper records with one place for customers, appointments, bills, packages, expenses and reports.
* **Target Audience:** The owner and staff of Priyanka Beauty Parlour today; other beauty parlours once Phases 12 and 13 are done.
* **Primary Goal:** Record every visit and payment accurately, and show what was earned, what is owed and which customers to invite back.

**Detailed docs:** [User guide](docs/USER_GUIDE.md) · [Development](docs/DEVELOPMENT.md) · [Architecture](docs/ARCHITECTURE.md) · [Business rules](docs/FEATURES.md) · [Database](docs/DATABASE.md) · [Known issues](docs/KNOWN_ISSUES.md) · [Feature plan](docs/FEATURE_PLAN.md) · [Design](docs/DESIGN.md)

#### 2. Tech Stack & Platforms
* **Platforms:** Android only, version 7 or later: this Flutter version and `local_auth` need it. The `web/` and `windows/` folders exist but don't work with the current database plugin.
* **Framework / Language:** Flutter (3.50.1 in CI) / Dart 3.12 or later
* **State Management:** Provider (`ChangeNotifier`)
* **Database / Storage:** SQLite through `sqflite`, schema version 31
* **Key Packages / APIs:**
  * Navigation and charts: `go_router`, `fl_chart`
  * Files and sharing: `path_provider`, `file_picker`, `share_plus`, `pdf`, `image_picker` (photos), `archive` (backups with photos)
  * Notifications: `flutter_local_notifications`, `timezone`
  * Other: `intl`, `path`, `crypto`, `local_auth` (fingerprint), `cupertino_icons`
  * Tests only: `sqflite_common_ffi`
* **Architecture Mode:** Offline and local only (confirmed decision). There is no server, login or cloud sync.

#### 3. Commands & Verification
* **Install dependencies:** `flutter pub get`
* **Code generation:** Not used
* **Run app:** `flutter run`
* **Lint / Analyze:** `flutter analyze`. Baseline: 0 errors, 0 warnings and 196 info notes on Flutter 3.50.1, all about one planned package change. The notes make it exit with a failure; add `--no-fatal-infos` to check only errors and warnings, as CI does. Add no new issues.
* **Test:** `flutter test` (551 passing)
* **Build:** `flutter build apk --release` for direct installs, `flutter build appbundle --release` for Google Play

#### 4. Core Features (MVP)
All of these are already built. The prompts are for checking and improving them, not rebuilding them. Full rules are in [docs/FEATURES.md](docs/FEATURES.md).

##### Feature 1: Customers — built
* Add, edit and search customers, and see their visits, balances and reminder history.
* Fill in a new customer from the phone's contacts, and call or WhatsApp a customer from their profile. Bills and messages open the customer's chat directly.
* Put customers in groups of the parlour's own, such as VIP, and list one group at a time.
* Set saved custom service prices on a customer or a customer group in 3 taps, applied silently when billing.
* Keep before and after photos of customers who agree, and compare them on the profile.
* Keep photos of the bills of expenses.
* Keep allergies, skin type, hair colour formula and preferences, and who referred each customer.
* Birthdays appear in reports. Inactive customers are hidden from searches and reminders, and can be reactivated. Duplicate phone numbers show a warning.
* **AI Prompt:** "Read README.md (Sections 2, 6, 7, 9, 10) and docs/FEATURES.md. Check Feature 1 (Customers) against its rules across models, state and UI. List any gaps for approval before changing code, don't break other features, run verification commands, and update statuses."

##### Feature 2: Service Catalogue — built
* Organise services as Category → Service Type → Service, and mark favourites.
* Duplicate names are rejected. Services used in past visits can be deactivated but not deleted.
* **AI Prompt:** "Read README.md (Sections 2, 6, 7, 9, 10) and docs/FEATURES.md. Check Feature 2 (Service Catalogue) against its rules across models, state and UI. List any gaps for approval before changing code, don't break other features, run verification commands, and update statuses."

##### Feature 3: Packages — built
* Sell a bundle of services at a special price for a limited period.
* A package must be active, contain services and be valid on the visit date. Its service amounts must add up to its price. One package per visit.
* **AI Prompt:** "Read README.md (Sections 2, 6, 7, 9, 10) and docs/FEATURES.md. Check Feature 3 (Packages) against its rules across models, state and UI. List any gaps for approval before changing code, don't break other features, run verification commands, and update statuses."

##### Feature 4: Appointments — built
* Book services for a date and time, with a reminder 15, 30 or 60 minutes before.
* See bookings as a list or on a day or week calendar, and tap a free time to book it.
* See today's appointments on an Android home screen widget, without customers' names unless turned on.
* Keep a waiting list, and see who is waiting when an appointment is cancelled.
* Repeat a booking every few weeks, and send the customer a confirmation.
* The end time comes from how long the services take. An overlap asks before saving. Completing an appointment opens a pre-filled visit.
* **AI Prompt:** "Read README.md (Sections 2, 6, 7, 9, 10) and docs/FEATURES.md. Check Feature 4 (Appointments) against its rules across models, state and UI. List any gaps for approval before changing code, don't break other features, run verification commands, and update statuses."

##### Feature 5: Visits & Billing — built
* Create a bill in three steps: customer, services, payment. Discounts, coupons, part payments, several payment methods on one bill and write-offs are supported.
* Silently uses a customer's saved custom price, then her group's saved price, then the normal service price—with no tags, labels or crossed-out prices on the billing screen, PDF or WhatsApp bill.
* A bill or payment entered by mistake can be cancelled, or a payment corrected, with a reason. The record is kept but no longer counted.
* Share a bill at any time as a PDF, with a message and the parlour's links if wanted.
* An optional loyalty reward: every paid bill earns the customer a share, 2% at first, to take off a later one.
* Optional GST invoices, with their own numbers and the tax inside the price. Off until a registered parlour turns them on; the rules wait for an accountant's check in [docs/GST.md](docs/GST.md).
* New visits can't be in the future. Totals never go below zero. Old bills keep their original names and prices.
* **AI Prompt:** "Read README.md (Sections 2, 6, 7, 9, 10) and docs/FEATURES.md. Check Feature 5 (Visits & Billing) against its rules across models, state and UI. List any gaps for approval before changing code, don't break other features, run verification commands, and update statuses."

##### Feature 6: Expenses — built
* Record, edit and delete expenses by category and payment method.
* Expenses reduce the profit shown in reports.
* Recurring expenses such as rent are listed on the home screen when due, and recorded only when confirmed.
* Close the day by comparing the cash counted with the cash expected from payments and expenses.
* **AI Prompt:** "Read README.md (Sections 2, 6, 7, 9, 10) and docs/FEATURES.md. Check Feature 6 (Expenses) against its rules across models, state and UI. List any gaps for approval before changing code, don't break other features, run verification commands, and update statuses."

##### Feature 6b: Products — built
* Keep products with their cost, price and stock, and record every change with a reason.
* The home screen warns when products are running low.
* Sell products on a bill, which takes them out of the stock. They are reported apart from services.
* Set how much of each product a service uses, and see what each service leaves after that cost.

##### Feature 6c: Staff — built
* Keep a list of staff with an optional commission, and choose who does each service on a bill or an appointment.
* The Staff report shows the services, sales and commission of each person.

##### Feature 7: Dashboard & Reports — built
* See today's and this month's figures and progress towards a monthly sales target.
* An unfinished bill is kept if the app closes, and leaving one asks first.
* The home screen shows today's money, what needs attention and today's appointments; charts are in Reports.
* Search customers, bills and services from one box on the home screen.
* Ten reports: Financial, Services, Customers, Expenses, Birthdays, Appointments, Busy Times, Packages, Products and Staff. The Financial report compares with the period before, and each report can be exported to Excel.
* Collected money and profit count on the day of payment. Sales, pending and written-off amounts count on the day of the visit.
* **AI Prompt:** "Read README.md (Sections 2, 6, 7, 9, 10) and docs/FEATURES.md. Check Feature 7 (Dashboard & Reports) against its rules across models, state and UI. List any gaps for approval before changing code, don't break other features, run verification commands, and update statuses."

##### Feature 8: Customer Reminders — built
* Find customers who are due for a service again or haven't visited recently, then review and share a message.
* Nothing is sent automatically. Recently contacted customers are hidden for 15 days by default.
* Share a price list as a PDF.
* Send festival messages one customer at a time, and ask each customer once for a Google review.
* Remind a customer about everything they owe from Pending Payments, and greet customers on their birthday with an optional offer. The parlour can change the wording.
* **AI Prompt:** "Read README.md (Sections 2, 6, 7, 9, 10) and docs/FEATURES.md. Check Feature 8 (Customer Reminders) against its rules across models, state and UI. List any gaps for approval before changing code, don't break other features, run verification commands, and update statuses."

##### Feature 9: Settings, PIN & Backup — built
* Use the app in English, Hindi or Gujarati.
* Set parlour details and a payment QR image, lock the app with a 4-digit PIN, and back up or restore all data as JSON.
* Restoring checks the file first, keeps a safety copy and can be undone. The home screen asks for a backup when the last one is over 7 days old.
* **AI Prompt:** "Read README.md (Sections 2, 6, 7, 9, 10) and docs/FEATURES.md. Check Feature 9 (Settings, PIN & Backup) against its rules across models, state and UI. List any gaps for approval before changing code, don't break other features, run verification commands, and update statuses."

#### 5. Out of Scope (Do Not Build in v1)
*Proposed list; please confirm (Q4). "v1" means the first release, Phases 1–5.*
* User accounts, online login, cloud sync, Google Drive backup or use on several phones (decided: offline only, Q9)
* iOS, web or desktop versions
* Online payment processing (the app shows a QR code and records payments, but can't confirm them)
* Automatic WhatsApp or SMS sending
* Several branches, or staff accounts with different permissions

#### 6. Data Models / Schema
The database has 31 tables. This is a summary; relationships and migration steps are in [docs/DATABASE.md](docs/DATABASE.md). Names below are database columns.

Unless noted, `id` is an auto-increment integer, dates are ISO 8601 text, money is `REAL`, and flags are `0` or `1`.

##### Customer (`customers`)
* id, name (required), phone, birth_date, notes, is_active (default 1), created_date, allergies, skin_type, hair_formula, preferences, referred_by (another customer)
* **Relationships:** Has many visits, appointments and reminders

##### Custom Pricing (schema v32)
* `customer_service_prices`: id, customer_id, service_id, custom_price (whole rupees, >= 0), created_date, updated_date — unique per (customer_id, service_id)
* `group_service_prices`: id, group_id, service_id, custom_price (whole rupees, >= 0), created_date, updated_date — unique per (group_id, service_id)
* **Lookup order:** customer price → group price (lowest if in multiple groups) → normal `services.default_price`.
* **Billing rule:** the resolved price is copied into `visit_services.price` when the bill is saved, so changing a custom price later never alters past bills. A price typed on a new bill can be saved as the customer's own by a tick on the payment step. Packages keep their own bundle price, and so do the events of a bridal booking, whose price was agreed.

##### Service catalogue (`categories`, `service_types`, `services`)
* Shared: id, name (required), description, is_active (default 1), display_order (default 0), created_date, updated_date
* service_types also has: category_id (required)
* services also has: category_id (required), service_type_id (optional), default_price (required), is_favorite (default 0), return_after_days (optional), duration_minutes (optional)
* **Relationships:** A category has many service types and services. A service type has many services.

##### Package (`packages`, `package_services`)
* packages: id, name, package_price, start_date, expiry_date (all required), description, is_active, created_date, updated_date
* package_services: package_id, service_id, name snapshots, normal_price, package_service_amount, quantity
* **Relationships:** A package has many package services

##### Appointment (`appointments`, `appointment_services`)
* appointments: id, customer_id, appointment_date, start_time (all required), end_time, status (default `PENDING`), reminder_minutes_before, notes, visit_id, series_id (shared by repeats), package snapshot fields, created_date, updated_date
* appointment_services: appointment_id, service_id, name snapshots, price, quantity, total
* **Relationships:** Belongs to a customer, has many services, and links to one visit when completed

##### Waiting list (`waiting_list`, `waiting_list_services`)
* waiting_list: id, customer_id, from_date, to_date (all required), notes, created_date
* waiting_list_services: waiting_id, service_id, service_name_snapshot
* **Relationships:** Belongs to a customer and has many services

##### Visit (`visits`, `visit_services`)
* visits: id, customer_id, visit_date, subtotal, final_total (all required), discount_type (default `FIXED`), discount_value, discount_amount, total_paid, pending_amount, payment_status (default `PENDING`), notes, package snapshot fields, cancelled_date, cancel_reason, created_date, updated_date
* visits also has the coupon used: coupon_id, coupon_code, coupon_value
* and the loyalty reward: reward_used, reward_earned, reward_percent. A customer's reward is added up from their bills
* visit_services: visit_id, service_id, name snapshots, price, quantity, total, is_package_item
* **Relationships:** Belongs to a customer; has many services, payments and write-offs

##### Coupon (`coupons`)
* id, code (unique), discount_type, discount_value, start_date, expiry_date (all required), min_bill (default 0), usage_limit (optional), is_active (default 1), created_date
* **Relationships:** Used by many visits

##### Payment and write-off (`payments`, `write_offs`)
* payments: id, visit_id, payment_date, amount, payment_method (default `CASH`), notes, cancelled_date, cancel_reason, created_date
* write_offs: id, visit_id, write_off_date, amount, reason, notes, created_date, reversed_date (empty while the write-off applies)
* **Relationships:** Each belongs to one visit

##### Product (`products`, `stock_changes`, `visit_products`, `service_products`)
* products: id, name (required), cost, price, low_stock (all default 0), pack_size and unit (optional), is_active, created_date
* service_products: service_id, product_id, amount
* stock_changes: product_id, type (`opening`, `bought`, `used`, `damaged`, `sold`, `returned`, `counted`), quantity (below zero when it went out), note, change_date
* visit_products: visit_id, product_id, product_name_snapshot, price, cost, quantity, total
* **Relationships:** What is left is the sum of a product's stock changes, never stored. A change made by a bill has its visit_id

##### Staff (`staff`)
* id, name (required), phone, commission (percent, default 0), is_active, created_date
* **Relationships:** Bill lines and appointment services can have a staff_id. A bill line also keeps the commission agreed then

##### Expense (`expense_categories`, `expenses`, `recurring_expenses`)
* expense_categories: id, name, is_active, created_date
* expenses: id, expense_category_id, expense_date, description, amount (all required), payment_method, notes, created_date, updated_date
* recurring_expenses: id, expense_category_id, description, amount, repeat_every (`WEEKLY`, `MONTHLY` or `YEARLY`), start_date, next_date (all required), payment_method, created_date
* **Relationships:** An expense category has many expenses and recurring expenses

##### Cash closing (`cash_closings`)
* id, closing_date (one per day), opening_cash, cash_received, cash_spent, expected_cash, counted_cash, difference (all required), note, created_date, updated_date

##### Reminder (`reminders`) and setting (`settings`)
* reminders: id, customer_id, reminder_date, status (default `SUGGESTED`), reminder_type (`COME_BACK`, `PAYMENT`, `BIRTHDAY`, `CAMPAIGN` or `REVIEW`), reason, last_visit_id, days_since_visit, created_date
* settings: key (text primary key), value

#### 7. UI / UX & Navigation
* **Primary Navigation:** Bottom bar with Home, Bookings, New Visit, Customers and More
* **Screens:**
  1. Home: shortcuts, today, last 5 visits, appointments, customers to contact, this month
  2. Customers: list and search, profile, add/edit form
  3. New Visit: three-step billing, also used to edit a bill
  4. Visit Detail: the bill, receive or correct a payment, write off, edit, cancel
  5. Reports: up to eight tabs with a date filter, each starting with a summary
  6. Appointments: list, filters, add/edit form
  7. Services: categories, service types and services
  8. Packages: list, add/edit form, sharing
  9. Expenses: list, add/edit form, categories
  10. Pending Payments: unpaid bills, receive or write off
  11. Reminders: customer search, message template, sharing
  12. Cash Closing: today's cash check and past closings
  13. Settings, PIN Setup, PIN Lock, and Backup & Restore
* **Design Guidelines:**
  * **Style:** clean and calm. The rules, colours and components are in [docs/DESIGN.md](docs/DESIGN.md), and `test/design_test.dart` enforces them. Light theme only.
  * **Typography:** Roboto, Material 3
  * **UX Rules:** Use `context.colors`, `context.text`, `AppRadius` and `AppSpace`, and the shared widgets in `lib/shared/widgets/`. Use full screens for add/edit forms, confirm destructive actions, and show amounts in ₹ with Indian number formatting.

#### 8. Folder Structure & Architecture
```text
lib/
├── main.dart          # Startup and provider registration
├── app.dart           # Routes, theme and PIN lock gate
├── core/
│   ├── database/      # Schema, migrations, DAOs, backup
│   ├── models/        # Data models
│   ├── providers/     # State management
│   ├── services/      # Local notifications
│   ├── theme/         # Colours and theme
│   └── utils/         # Formatting, date ranges and billing arithmetic
├── features/          # Screens, one folder per feature
└── shared/            # Reusable widgets and sharing helpers
test/                  # Automated tests
docs/                  # Detailed documentation
```
* **Pattern:** Feature-first screens over a shared core. Data flows Screen → Provider → DAO → SQLite.

#### 9. Git Branching Policy & Workflow
> **Current state:** only `dev` and `main` exist. All planned work is finished on `dev` first. Until the owner says so, don't create `qa`, `uat` or `prod`, and don't push to `main`. Release builds must be started by hand.

```text
Normal Flow:   feature/*  ─┐
               bugfix/*   ─┴─► dev ─► qa ─► uat ─► prod

Hotfix Flow:   prod ─► hotfix/* ─► prod (tag release)
                                     └─► back-merge to uat, qa, dev
```

##### Permanent Branches (Protected — PR Only, No Direct Pushes)
| Branch | Purpose | Merges From |
| ------ | ------ | ------ |
| prod | Live production releases (tagged vX.Y.Z) | uat, hotfix/* |
| uat | User acceptance / client sign-off | qa, prod (hotfix back-merge) |
| qa | Testing & QA verification | dev, prod (hotfix back-merge) |
| dev | Active integration branch | feature/*, bugfix/*, prod (hotfix back-merge) |

##### Temporary Branches & Naming Convention
* **Features:** `feature/<task-id>-<short-name>` — branched from `dev`, merged into `dev`
  * Example: `feature/2.1-branches-and-ci`
* **Bug Fixes:** `bugfix/<task-id>-<short-name>` — branched from `dev` (or the affected lower branch), merged into `dev`
  * Example: `bugfix/1.1-safe-restore`
* **Hotfixes (Urgent Prod Only):** `hotfix/<short-name>` — branched from `prod`, merged into `prod`, then back-merged into `uat` → `qa` → `dev`
  * Example: `hotfix/crash-on-startup`

##### Promotion & Commit Rules
* **Standard promotion order:** `feature/*` or `bugfix/*` → `dev` → `qa` → `uat` → `prod` (no skipping stages).
* **Commit format (Conventional Commits):**
  * `feat(scope): short summary`
  * `fix(scope): short summary`
  * `hotfix(scope): short summary`
  * `chore(scope):` / `docs(scope):` / `test(scope):`
* **Release tagging:** Tag `prod` after each production merge (e.g., `v1.0.0`, `v1.0.1`).
* **Delete merged temporary branches** after PR approval and merge.

##### AI Git Guardrails
* Always create or work on a `feature/*`, `bugfix/*`, or `hotfix/*` branch—never commit directly to `dev`, `qa`, `uat`, or `prod`.
* Never force-push (`git push --force`) or delete permanent branches.
* Run verification commands (Section 3) before suggesting a PR merge.
* Remind the user to **back-merge** after any `hotfix/*` reaches `prod`.

#### 10. Rules & Guardrails for AI
##### Coding Rules
* Do not install new external packages without confirmation.
* Keep code modular; avoid giant single-file components.
* Always handle **loading**, **empty**, and **error** states gracefully.
* **Privacy / Data rule:** Customer data stays on the device unless the user exports or shares it. Never commit backups, signing keys or real customer data.
* **Offline rule:** Every feature must work without internet. Don't add servers, logins, cloud storage or analytics. Opening another app, such as WhatsApp, to share something is fine.
* **Branding rule:** Don't add a parlour's name, logo or contact details to code. Read them from settings.
* **Google Play rule:** The admin sells licences outside the app. Never show licence prices, buy buttons, payment details or purchase links in the app. This doesn't affect a parlour's own bills or its UPI QR code.
* **Billing rule:** Never rebuild an old bill from current names or prices. Save related money changes in one database transaction.
* **Schema rule:** Every schema change needs a version increase, a migration and backup support. Follow [docs/DATABASE.md](docs/DATABASE.md#changing-the-schema).
* **Naming convention:** camelCase variables, PascalCase classes, snake_case files and database columns
* **Localization:** English only, with ₹ and Indian number formatting

##### Progress Tracking Rules
* Before starting work, mark the active Task and Subtask as 🔄 IN PROGRESS.
* Work on **one Task or Subtask at a time** unless instructed otherwise.
* After implementing code, mark the Subtask as 🧪 REVIEW until verified, then ✅ DONE (change `[ ]` to `[x]`).
* When all subtasks under a task are ✅ DONE, update the parent Task status, the **Quick Status Overview** table, and the top handoff block (`Active Phase`, `Last Completed`, `Next Action`).
* If stuck or missing a requirement, mark the item ⛔ BLOCKED and add a note directly below it:
  * `> Blocker: [Short reason / decision needed]`

##### Definition of Done (DoD)
A task is only ✅ DONE when:
* Code is on a compliant branch (Section 9), compiles, and passes lint/analyze with no new issues.
* Tests pass, and each bug fix has a test that would have caught the bug.
* Empty, loading, and error states are handled.
* Data persists correctly across restarts (if applicable).
* `README.md` status, checkboxes, and top handoff block are updated, along with any affected file in `docs/`. For Phases 6–15, statuses are kept in `docs/FEATURE_PLAN.md`.

---

#### 11. Development Roadmap & Progress Tracker
> **Draft for planning.** The features in Section 4 were built before this tracker, so it lists only remaining work. Phases 1–5 lead to the first release; Phases 6–16 add new features.

##### Status Legend
* ⬜ TODO — Not started yet
* 🔄 IN PROGRESS — Currently being worked on
* 🧪 REVIEW — Code written, awaiting testing/verification
* ⏸️ ON HOLD — Waiting for a decision or an earlier step
* ✅ DONE — Completed and verified
* ⛔ BLOCKED — Waiting on a decision, asset, or fix

##### Quick Status Overview
| Phase | Name | Status | Progress |
| ------ | ------ | ------ | ------ |
| Phase 1 | Data Safety & Billing Fixes | ✅ DONE | 4/4 tasks |
| Phase 2 | Project Setup & Release Pipeline | ⏸️ ON HOLD | 1/2 tasks |
| Phase 3 | Security & Data Integrity | ✅ DONE | 3/3 tasks |
| Phase 4 | Everyday Workflow Gaps | ✅ DONE | 4/4 tasks |
| Phase 5 | Testing, Polish & Release | 🔄 IN PROGRESS | 1/2 tasks |
| Phase 6 | [Quick Wins](docs/FEATURE_PLAN.md) | ✅ DONE | 5/5 tasks |
| Phase 7 | [Billing & Payments](docs/FEATURE_PLAN.md) | 🔄 IN PROGRESS | 6/7 tasks |
| Phase 8 | [Customers & Appointments](docs/FEATURE_PLAN.md) | ✅ DONE | 6/6 tasks |
| Phase 9 | [Marketing & Loyalty](docs/FEATURE_PLAN.md) | ✅ DONE | 5/5 tasks |
| Phase 10 | [Business & Reports](docs/FEATURE_PLAN.md) | ✅ DONE | 9/9 tasks |
| Phase 11 | [App Experience](docs/FEATURE_PLAN.md) | ✅ DONE | 5/5 tasks |
| Phase 12 | [White Labelling](docs/FEATURE_PLAN.md) | 🔄 IN PROGRESS | 6/10 tasks |
| Phase 13 | [Parlour Onboarding](docs/FEATURE_PLAN.md) | 🔄 IN PROGRESS | 4/6 tasks |
| Phase 14 | [Professional UI & UX](docs/FEATURE_PLAN.md) | 🔄 IN PROGRESS | 8/9 tasks |
| Phase 15 | [Client Feedback](docs/FEATURE_PLAN.md) | ✅ DONE | 4/4 tasks |
| Phase 16 | Custom Pricing (Customers & Groups) | ✅ DONE | 5/5 tasks |
| Phase 17 | [Client Feedback, Part 2](docs/FEATURE_PLAN.md) | ✅ DONE | 4/4 tasks |

Phases 1–5 and Phase 16 are below. Tasks for Phases 6–15 and 17 are in [docs/FEATURE_PLAN.md](docs/FEATURE_PLAN.md).

##### Task Plan at a Glance
Size is relative effort: S = small, M = medium, L = large.

| Task | Name | Priority | Size | Depends on |
| ------ | ------ | ------ | ------ | ------ |
| 1.1 | Safe backup & restore | High | L | — |
| 1.2 | Correct bill editing | High | L | 1.1.1 |
| 1.3 | Correct amounts and discounts | High | M | 1.1.1 |
| 1.4 | Save payments safely | High | M | 1.1.1 |
| 2.1 | Branches & CI | High | M | — |
| 2.2 | Signing & repository cleanup | High | M | 2.1 |
| 3.1 | Stronger PIN lock | Medium | M | 1.1 |
| 3.2 | Database integrity | Medium | L | 1.1.1 |
| 3.3 | Money collected by date | Medium | S | 1.4, Q3 |
| 4.1 | Fix mistakes in bills | High | M | 1.2, 1.4, Q7 |
| 4.2 | Customer management | Medium | S | — |
| 4.3 | Clear error handling | Medium | M | — |
| 4.4 | Appointment notifications | Medium | S | — |
| 5.1 | Refactor large screens | Medium | L | 1.2 |
| 5.2 | QA & release | High | M | Phases 1–4 and Task 5.1 |
| 16.1 | Custom pricing schema & backup | Medium | S | — |
| 16.2 | Shared price-lookup helper | Medium | S | 16.1 |
| 16.3 | Customer & group Prices UI | Medium | S | 16.2 |
| 16.4 | Silent billing & appointment pricing | Medium | S | 16.2 |
| 16.5 | Custom pricing fixes | High | S | 16.4 |

---

##### Phase 1: Data Safety & Billing Fixes — ✅ DONE (phone check outstanding)
Fix the bugs that can lose data or show wrong balances first.

**Phase AI Prompt:** "Read README.md. Execute Phase 1 task by task in order (1.1 → 1.4) on branches per Section 9. Pause after each task for review, run verification commands, and update Phase 1 statuses and the top handoff block."

* **Task 1.1: Safe backup & restore** — ✅ DONE
  **Task Prompt:** "Complete Task 1.1 (subtasks 1.1.1–1.1.5) following Section 9 (Git Policy) and Section 10 (Rules & DoD). Run the Section 3 commands and update README.md."
  * [x] ✅ DONE 1.1.1: Set up database tests
    * *Prompt:* "Propose a way to run DAO tests on a computer (sqflite_common_ffi as a dev dependency) and get approval before installing it. Add one passing DAO test. Update 1.1.1 status."
  * [x] ✅ DONE 1.1.2: Reject invalid backup files before clearing data
    * *Prompt:* "In BackupService.importData, check that the file is a real backup and not from a newer schema version before deleting anything. Show a clear error. Test wrong JSON, an empty object, an old backup and a current backup. Update 1.1.2 status."
  * [x] ✅ DONE 1.1.3: Save a safety backup before every restore
    * *Prompt:* "Export current data to a local file before restoring, stop if that fails, and tell the user where it is. Update 1.1.3 status."
  * [x] ✅ DONE 1.1.4: Refresh everything after a restore
    * *Prompt:* "Reload settings and packages, cancel old appointment notifications and schedule restored ones. Update 1.1.4 status."
  * [x] ✅ DONE 1.1.5: Remind the user to back up
    * *Prompt:* "Store the last backup date, show it on the backup screen, and prompt when it is more than 7 days old. Advise keeping a copy somewhere other than the phone. Update 1.1.5 status."

* **Task 1.2: Correct bill editing** *(Depends on: 1.1.1)* — ✅ DONE
  **Task Prompt:** "Complete Task 1.2 (subtasks 1.2.1–1.2.4) following Section 9 (Git Policy) and Section 10 (Rules & DoD). Run the Section 3 commands and update README.md."
  * [x] ✅ DONE 1.2.1: Reverse a write-off
    * *Prompt:* "Let the user reverse a write-off with confirmation. In one transaction, restore the balance and mark the write-off as reversed instead of deleting it, and leave reversed write-offs out of all report totals. Include a migration, backup support and tests. Update 1.2.1 status."
  * [x] ✅ DONE 1.2.2: Block editing a written-off bill
    * *Prompt:* "Stop the edit with a message that says to reverse the write-off first. An amount must never be both pending and written off. Add a test. Update 1.2.2 status."
  * [x] ✅ DONE 1.2.3: Block reducing a bill below the amount paid
    * *Prompt:* "Stop the save with a message showing the amount already paid, so total_paid always matches the payments table. Add a test. Update 1.2.3 status."
  * [x] ✅ DONE 1.2.4: Keep visit notes when editing
    * *Prompt:* "Carry existing notes through _saveVisit when editing. Add a test. Update 1.2.4 status."

* **Task 1.3: Correct amounts and discounts** *(Depends on: 1.1.1)* — ✅ DONE
  **Task Prompt:** "Complete Task 1.3 (subtasks 1.3.1–1.3.2) following Section 9 (Git Policy) and Section 10 (Rules & DoD). Run the Section 3 commands and update README.md."
  * [x] ✅ DONE 1.3.1: Limit discounts to the bill total
    * *Prompt:* "Stop percentage discounts above 100% and never store a discount larger than the subtotal. Reject malformed numbers. Add tests. Update 1.3.1 status."
  * [x] ✅ DONE 1.3.2: Use whole rupees
    * *Prompt:* "Accept whole rupees only for prices, fixed discounts and payments, and round the final total to the nearest rupee, so a fully paid bill never keeps a small hidden balance. Don't change saved bills; make sure old balances with paise can still be cleared. Add tests. Update 1.3.2 status."

* **Task 1.4: Save payments safely** *(Depends on: 1.1.1)* — ✅ DONE
  **Task Prompt:** "Complete Task 1.4 (subtasks 1.4.1–1.4.3) following Section 9 (Git Policy) and Section 10 (Rules & DoD). Run the Section 3 commands and update README.md."
  * [x] ✅ DONE 1.4.1: Record a payment in one transaction
    * *Prompt:* "Insert the payment and update the visit balance in one transaction, working out the balance from stored data. Test that a failure changes nothing. Update 1.4.1 status."
  * [x] ✅ DONE 1.4.2: Record a write-off in one transaction
    * *Prompt:* "Insert the write-off and update the visit in one transaction. Test that a failure changes nothing. Update 1.4.2 status."
  * [x] ✅ DONE 1.4.3: Save a visit and complete its appointment together
    * *Prompt:* "Save the visit and mark its appointment completed in one transaction, so a failure can't leave a saved visit that gets entered twice. Add a test. Update 1.4.3 status."

---

##### Phase 2: Project Setup & Release Pipeline — 🔄 IN PROGRESS
Put the branch policy, automatic checks and release signing in place.

**Phase AI Prompt:** "Read README.md. Execute Phase 2 task by task in order (2.1 → 2.2) on branches per Section 9. Pause after each task for review, run verification commands, and update Phase 2 statuses and the top handoff block."

* **Task 2.1: Branches & CI** — ⏸️ ON HOLD
  **Task Prompt:** "Complete Task 2.1 (subtasks 2.1.1–2.1.3) following Section 9 (Git Policy) and Section 10 (Rules & DoD). Run the Section 3 commands and update README.md."
  * [ ] ⏸️ ON HOLD 2.1.1: Create and protect qa, uat and prod (setup approved; waits until all tasks are done on `dev`)
    * *Prompt:* "Propose the exact branch and protection steps, including what happens to main, and wait for approval before changing GitHub. Update 2.1.1 status."
  * [x] ✅ DONE 2.1.2: Run checks on every pull request
    * *Prompt:* "Add a workflow that runs flutter analyze and flutter test on pull requests. Fail on errors, warnings and failed tests. Update 2.1.2 status."
  * [x] ✅ DONE 2.1.3: Build release APKs from prod
    * *Prompt:* "Change the APK workflow to run from prod and stop it if analysis or tests fail. Update 2.1.3 status."

* **Task 2.2: Signing & repository cleanup** *(Depends on: 2.1)* — ✅ DONE
  **Task Prompt:** "Complete Task 2.2 (subtasks 2.2.1–2.2.2) following Section 9 (Git Policy) and Section 10 (Rules & DoD). Run the Section 3 commands and update README.md."
  * [x] ✅ DONE 2.2.1: Set up a permanent release key
    * *Prompt:* "Configure signing from secrets, never committing the key. Use the same app signing key for direct installs and Google Play (Play App Signing lets you provide your own), or existing phones would need reinstalling twice. Write the steps for moving existing phones: back up, uninstall, install, restore. Requires Task 1.1 to be done. Update 2.2.1 status."
  * [x] ✅ DONE 2.2.2: Remove leftover files and packages
    * *Prompt:* "List the project zip, Notes.txt, the unused uuid package and Firebase leftovers for approval, then remove them and refresh pubspec.lock. Keep excel; Task 10.1 uses it. Update 2.2.2 status."

---

##### Phase 3: Security & Data Integrity — ✅ DONE
Protect customer data and make figures dependable.

**Phase AI Prompt:** "Read README.md. Execute Phase 3 task by task in order (3.1 → 3.3) on branches per Section 9. Pause after each task for review, run verification commands, and update Phase 3 statuses and the top handoff block."

* **Task 3.1: Stronger PIN lock** *(Depends on: 1.1)* — ✅ DONE
  **Task Prompt:** "Complete Task 3.1 (subtasks 3.1.1–3.1.3) following Section 9 (Git Policy) and Section 10 (Rules & DoD). Run the Section 3 commands and update README.md."
  * [x] ✅ DONE 3.1.1: Improve PIN storage and limit attempts
    * *Prompt:* "Use a salted, slow hash and add a delay after repeated wrong PINs. Keep existing PINs working. Ask before adding a package. Update 3.1.1 status."
  * [x] ✅ DONE 3.1.2: Keep the PIN out of backups
    * *Prompt:* "Exclude pin_hash and pin_enabled from exports, and keep the device's current PIN when restoring. Update 3.1.2 status."
  * [x] ✅ DONE 3.1.3: Reduce other data exposure
    * *Prompt:* "Apply the decision from Q8 on Android's automatic backup, hide app content in the recent apps view, and remove old backup files from app storage. Update 3.1.3 status."

* **Task 3.2: Database integrity** *(Depends on: 1.1.1)* — ✅ DONE
  **Task Prompt:** "Complete Task 3.2 (subtasks 3.2.1–3.2.3) following Section 9 (Git Policy) and Section 10 (Rules & DoD). Run the Section 3 commands and update README.md."
  * [x] ✅ DONE 3.2.1: Turn on foreign keys
    * *Prompt:* "Check existing data for broken links first, then enable foreign keys. Test deletes, restore and upgrades. Update 3.2.1 status."
  * [x] ✅ DONE 3.2.2: Stop hiding migration errors
    * *Prompt:* "Ignore only expected errors such as a column that already exists, and report the rest. Test an upgrade from an older schema. Update 3.2.2 status."
  * [x] ✅ DONE 3.2.3: Complete the delete checks
    * *Prompt:* "Block deleting services and service types that are used in packages or appointments, as well as past visits. Add tests. Update 3.2.3 status."

* **Task 3.3: Money collected by date** *(Depends on: 1.4, Q3)* — ✅ DONE
  **Task Prompt:** "Complete Task 3.3 (subtask 3.3.1) following Section 9 (Git Policy) and Section 10 (Rules & DoD). Run the Section 3 commands and update README.md."
  * [x] ✅ DONE 3.3.1: Apply the agreed reporting rule
    * *Prompt:* "Apply the decision from Q3 to the dashboard, financial report and payment breakdown so they all agree. Add tests. Update 3.3.1 status."

---

##### Phase 4: Everyday Workflow Gaps — ✅ DONE
Fill the gaps staff are likely to meet in daily use.

**Phase AI Prompt:** "Read README.md. Execute Phase 4 task by task in order (4.1 → 4.4) on branches per Section 9. Pause after each task for review, run verification commands, and update Phase 4 statuses and the top handoff block."

* **Task 4.1: Fix mistakes in bills** *(Depends on: 1.2, 1.4, Q7)* — ✅ DONE
  **Task Prompt:** "Complete Task 4.1 (subtasks 4.1.1–4.1.2) following Section 9 (Git Policy) and Section 10 (Rules & DoD). Run the Section 3 commands and update README.md."
  * [x] ✅ DONE 4.1.1: Cancel a visit or correct a payment
    * *Prompt:* "Apply the decision from Q7. Keep a record of the change and make every report agree. Add tests. Update 4.1.1 status."
  * [x] ✅ DONE 4.1.2: Show write-offs on the bill
    * *Prompt:* "Load and show the write-off amount, date and reason on the visit detail screen. Update 4.1.2 status."

* **Task 4.2: Customer management** — ✅ DONE
  **Task Prompt:** "Complete Task 4.2 (subtasks 4.2.1–4.2.2) following Section 9 (Git Policy) and Section 10 (Rules & DoD). Run the Section 3 commands and update README.md."
  * [x] ✅ DONE 4.2.1: View and reactivate inactive customers
    * *Prompt:* "Add an inactive filter to the customer list and a reactivate action. There is no way to undo deactivation today. Update 4.2.1 status."
  * [x] ✅ DONE 4.2.2: Warn about duplicate phone numbers
    * *Prompt:* "When a phone number already belongs to a customer, warn and offer to open that customer. Let the user continue. Update 4.2.2 status."

* **Task 4.3: Clear error handling** — ✅ DONE
  **Task Prompt:** "Complete Task 4.3 (subtasks 4.3.1–4.3.2) following Section 9 (Git Policy) and Section 10 (Rules & DoD). Run the Section 3 commands and update README.md."
  * [x] ✅ DONE 4.3.1: Stop screens loading forever after an error
    * *Prompt:* "Make every provider clear its loading state on failure and expose the error. Show a message with Retry. Update 4.3.1 status."
  * [x] ✅ DONE 4.3.2: Show an error when saving fails
    * *Prompt:* "Check every form's save action and show a clear message on failure without losing what was typed. Update 4.3.2 status."

* **Task 4.4: Appointment notifications** — ✅ DONE
  **Task Prompt:** "Complete Task 4.4 (subtask 4.4.1) following Section 9 (Git Policy) and Section 10 (Rules & DoD). Run the Section 3 commands and update README.md."
  * [x] ✅ DONE 4.4.1: Open the appointment from its notification
    * *Prompt:* "Handle notification taps, including when the app is closed or PIN locked. Update 4.4.1 status."

---

##### Phase 5: Testing, Polish & Release — 🔄 IN PROGRESS
Make the code easier to maintain, then release.

**Phase AI Prompt:** "Read README.md. Execute Phase 5 task by task in order (5.1 → 5.2) on branches per Section 9. Pause after each task for review, run verification commands, and update Phase 5 statuses and the top handoff block."

* **Task 5.1: Refactor large screens** *(Depends on: 1.2)* — ✅ DONE
  **Task Prompt:** "Complete Task 5.1 (subtasks 5.1.1–5.1.3) following Section 9 (Git Policy) and Section 10 (Rules & DoD). Run the Section 3 commands and update README.md."
  * [x] ✅ DONE 5.1.1: Move billing calculations out of the UI
    * *Prompt:* "Extract totals, discount, balance and status rules from new_visit_screen.dart into a tested class with no change in behaviour. Update 5.1.1 status."
  * [x] ✅ DONE 5.1.2: Split the billing and reports screens
    * *Prompt:* "Break new_visit_screen.dart and reports_home_screen.dart into smaller widgets with no change in behaviour. Update 5.1.2 status."
  * [x] ✅ DONE 5.1.3: Clear analyzer issues
    * *Prompt:* "Fix the warnings and replace deprecated calls in small groups, running tests after each group. Update 5.1.3 status."

* **Task 5.2: QA & release** *(Depends on: Phases 1–4 and Task 5.1)* — 🔄 IN PROGRESS
  **Task Prompt:** "Complete Task 5.2 (subtasks 5.2.1–5.2.3) following Section 9 (Git Policy) and Section 10 (Rules & DoD). Run the Section 3 commands and update README.md."
  * [ ] ⬜ TODO 5.2.1: Test the main flows on a phone
    * *Prompt:* "Check create, edit, payment, restart, backup, restore and notifications on a real Android phone. Log problems in Section 12. Update 5.2.1 status."
  * [ ] ⬜ TODO 5.2.2: Build and tag the release
    * *Prompt:* "Check the version, icon and app name, build the signed APK, promote it per Section 9 and tag prod. Update 5.2.2 status."
  * [x] ✅ DONE 5.2.3: Write a short user guide
    * *Prompt:* "Write a plain-language guide for parlour staff covering billing, backup, restore and the PIN. Update 5.2.3 status."

---

##### Phase 16: Custom Pricing (Customers & Groups) — ✅ DONE *(Completed 2026-12-31)*
Let the parlour save special service prices for a specific customer or group in 3 taps, while keeping them completely hidden from the customer during billing.

* [x] ✅ DONE 16.1: Add `customer_service_prices` and `group_service_prices` tables (schema v31 → v32), migration, and backup/restore support
* [x] ✅ DONE 16.2: Add one shared price-lookup helper (customer → group → normal price; whole rupees only; packages excluded)
* [x] ✅ DONE 16.3: Add a simple **Prices** option inside each Customer profile and each Customer Group (pick service, type price, Save)
* [x] ✅ DONE 16.4: Apply saved prices silently in New Visit and Appointments—no "Custom", "VIP" or crossed-out normal price shown on screen, PDF or WhatsApp bills
* [x] ✅ DONE 16.5: Fixes: the agreed price of a bridal event and a price typed on a bill are kept, closing the price window no longer removes the price, quick taps can't add a service twice, and a service chosen for an appointment is ticked at once

---

#### 12. Open Questions & Known Issues
##### Questions
* [x] **Q1:** When a written-off bill is edited, what should happen? **Answer: block it until the write-off is reversed.** Reversing is added in Subtask 1.2.1.
* [x] **Q2:** When a bill is reduced below the amount already paid, what should happen? **Answer: block it with a message.**
* [x] **Q3:** Should collected money and profit count on the day of payment or the day of the visit? **Provisional answer (the suggestion): the day of payment.**
* [ ] **Q4:** Is the out-of-scope list in Section 5 correct?
* [ ] **Q5:** Once `prod` exists, should `main` be kept, renamed or removed? *Suggested: remove it after releases build from `prod`.*
* [x] **Q6:** Should bills use whole rupees or allow paise? **Answer: whole rupees only, rounding the final total.**
* [x] **Q7:** How should a wrong visit or payment be corrected? **Provisional answer (the suggestion): cancel it with a reason instead of deleting it, so there is a record.**
* [x] **Q8:** May Android's automatic backup copy the app's data to the user's Google account? **Provisional answer (the suggestion): no, it is switched off.**
* [x] **Q9:** May the app use the cloud for Google Drive backup or several phones? **Answer: no. The app stays offline only for now.**
* [x] **Q10:** Does the parlour sell products or have staff? **Answer: both, so Tasks 10.5–10.8 are built.**
* [x] **Q11:** When does money from advances, credit, prepaid packages and vouchers count? **Answer (the owner left the choice to us): as collected on the day it is received, less what is given back, and as a sale on the day the service is given.**
* [x] **Q12:** What are the refund and expiry rules for advances, credit, prepaid packages and vouchers? **Answer (the owner left the choice to us): credit never expires and can be given back at any time. When an appointment is cancelled or missed, its advance becomes credit, is given back or is kept. Packages and vouchers last 12 months unless another date is chosen. Unused package money can be given back, even after that date. A voucher can be given back only while none of it is used.**
* [x] **Q13:** Is the parlour GST registered? **Answer: GST must be optional. It is off until a parlour switches it on.**
* [x] **Q14:** One app that each parlour brands itself, or a separate build for each parlour? **Answer: one app for everyone. No separate builds.**
* [ ] **Q15:** What licence plans will the admin offer: one-time, monthly or yearly, and is there a free trial? *Suggested: yearly key with a 14-day trial, and view and backup access after expiry.*
* [x] **Q16:** Google Play, or an APK sent directly? **Answer: Google Play. The admin sells and issues licences outside the app, with no payment through Google Play.**
* [ ] **Q17:** What is the product called? *It needs a neutral name and icon that don't belong to one parlour.* *Working choice since 2026-12-27: "Elite Parlour" with a flower icon.*
* [ ] **Q18:** Is it for India only at first? *Suggested: yes. Task 12.5 can then wait.*
* [ ] **Q19:** Who owns the app, and has everyone involved agreed to it being sold to other parlours?
* [x] **Q20:** What style should the app have? **Answer: clean and calm, with white space, clear numbers and the brand colour used only for main actions.**
* [x] **Q21:** When a package's service amounts don't add up to its package price, what should happen? **Provisional answer: the package can't be saved until they match, and one button shares the price between the services. The owner can change this.**
* [x] **Q22:** What is the loyalty reward? **Answer: it is optional, and every visit earns 2% of the bill amount.**
* [x] **Q23:** Which other languages should the app have? **Answer: Gujarati and Hindi.**
* [x] **Q24:** How should custom pricing work for a customer or group? **Answer: keep it as simple as possible (3 taps inside a customer or group) and completely hidden during billing—no tags, labels or crossed-out prices on screen, PDF or WhatsApp.** Lookup order: customer price → group price → normal price.

##### Known issues
Details and evidence are in [docs/KNOWN_ISSUES.md](docs/KNOWN_ISSUES.md).
* [x] **Known Issue:** Restoring an unrelated JSON file erases all data and reports success (fixed in Task 1.1)
* [x] **Known Issue:** Editing a written-off visit counts the amount as pending again (fixed in Task 1.2)
* [x] **Known Issue:** Reducing a bill below the amount paid makes totals and payments disagree (fixed in Task 1.2)
* [x] **Known Issue:** A percentage discount above 100% is accepted (fixed in Task 1.3)
* [x] **Known Issue:** A package is billed at the sum of its service amounts, which can differ from its package price (fixed; packages saved earlier are marked in the list until they are edited)
* [x] **Known Issue:** Visits and payments can't be cancelled or corrected, and deactivated customers can't be restored (fixed in Tasks 4.1, 4.2)
* [ ] **Known Issue:** Release APKs use the debug key until the owner creates the permanent key (steps in docs/DEVELOPMENT.md)
* [x] **Known Issue:** The PIN is easy to recover from a backup file (fixed in Task 3.1)

#### 13. Decision Log & Changelog
| Date | Update / Decision | Reason |
| ------ | ------ | ------ |
| 2026-09-24 | Firebase login and Firestore removed; app is local only | Recorded in Git history (commit `6283735`) |
| 2026-12-26 | README rewritten as the project specification and tracker; detailed docs added in `docs/` | Baseline for planning |
| 2026-12-26 | Roadmap expanded after a second code review | Plan all known work before starting |
| 2026-12-26 | New features planned as Phases 6–11 in `docs/FEATURE_PLAN.md` | Keep the README focused on the first release |
| 2026-12-26 | Professional UI and UX planned as Phase 14, starting with approved mock-ups | A polished, consistent app is needed for selling |
| 2026-12-26 | Distributed through Google Play; the admin sells and issues licences outside the app (Q16) | No Google Play payments |
| 2026-12-26 | One app is sold to every parlour; no separate builds (Q14) | Simpler to build, update and support |
| 2026-12-26 | White labelling (Phase 12) and parlour onboarding (Phase 13) planned | The app will be sold to other beauty parlours |
| 2026-12-26 | App stays offline only for now; Google Drive backup and use on several phones deferred | Owner decision (Q9) |
| 2026-12-26 | Written-off bills can't be edited until the write-off is reversed (Q1) | An amount must never be both pending and written off |
| 2026-12-26 | Bills can't be reduced below the amount paid (Q2) | Keeps bill totals and payments matching |
| 2026-12-26 | Bills use whole rupees only (Q6) | Avoids small hidden balances |
| 2026-12-26 | Backup reminders and write-off reversal moved into Phase 1 | Offline-only data needs regular backups, and Q1 needs reversal |
| 2026-12-26 | All tasks are finished on `dev` before anything moves to `qa`, `uat`, `prod` or `main` | Owner decision |
| 2026-12-26 | Branch policy set to `dev` → `qa` → `uat` → `prod` | Defined in the project template |
| 2026-12-27 | The app's style is clean and calm (Q20) | Owner decision |
| 2026-12-27 | Mock-ups for the new look approved | Owner decision |
| 2026-12-27 | Rules for money received before the service (Q11, Q12) | The owner left the choice to us; every sum is stored as entries, so nothing is counted twice |
| 2026-12-27 | Products, staff, an optional GST invoice, an optional loyalty reward of 2% of every bill, and Gujarati and Hindi will be built (Q10, Q13, Q22, Q23) | Owner decisions |
| 2026-12-27 | A camera package (Task 8.2) and a fingerprint package (Task 11.2) may be added | Owner approval |
| 2026-12-31 | Custom pricing planned as Phase 16 (hidden during billing, 3-tap setup per customer or group) | Owner decision (Q24): customer must not see special pricing or crossed-out prices on the bill |

---

**AI Prompt to Resume:** "Read README.md. Check Active Phase and Next Action, follow Section 9 (Git Policy) and Section 10 (Rules & DoD), complete the next subtask, run verification commands from Section 3, and update the status."
