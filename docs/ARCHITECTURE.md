# Architecture

The app has three layers. Screens talk to providers, providers talk to DAOs, and DAOs talk to SQLite.

```mermaid
flowchart TD
    UI["Screens (lib/features)"] --> P["Providers (lib/core/providers)"]
    P --> D["DAOs (lib/core/database/daos)"]
    D --> DB[("SQLite: beauty_parlour.db")]
    P --> N["NotificationService"]
    UI --> B["BackupService"]
    B --> DB
```

`BackupRestoreScreen` is the exception: it calls `BackupService` directly, then reloads the providers.

## Folders

| Path | Contents |
| --- | --- |
| `lib/main.dart` | Startup, provider registration, loading and error screens |
| `lib/app.dart` | All routes, the app theme and the PIN lock gate |
| `lib/core/database/` | Schema, migrations, DAOs and backup |
| `lib/core/models/` | Data classes with `fromMap` / `toMap` |
| `lib/core/providers/` | App state, using `ChangeNotifier` |
| `lib/core/services/` | Local notifications |
| `lib/core/theme/`, `lib/core/utils/` | Colours and theme; currency, date and date-range helpers, and billing arithmetic (`bill_math.dart`) |
| `lib/features/<name>/` | Screens, one folder per feature |
| `lib/features/visits/bill_draft.dart` | The rules for a bill being made or edited, without any UI. `new_visit/` has one file per step |
| `lib/features/visits/unfinished_bill.dart` | Keeps a new bill on the phone until it is saved |
| `lib/features/reports/` | `reports_home_screen.dart` loads the figures; each tab has its own file |
| `lib/shared/` | Shared widgets, the bottom navigation and WhatsApp sharing |

Import the data layer through `lib/core/database/database.dart`, which exports every DAO.

## Startup

1. `main()` registers the providers above the app, so they exist for its whole lifetime.
2. `_StartupRoot` opens the database (running any migration), then sets up notifications.
3. Settings load, followed by customers, categories, services, visits, expenses and packages.
4. The splash screen shows for two seconds, then the dashboard opens.

If startup fails, the user sees the error and a Retry button.

Tapping an appointment notification sets `NotificationService.tappedAppointment`. `_AppLockGate` opens that appointment once the splash screen is gone and the PIN has been entered.

`PhoneService` opens the contact picker, dialler and WhatsApp through a method channel handled in `MainActivity.kt`. Anything for a customer goes through `WhatsAppShare`, or `PhoneService.sendOnWhatsApp` for a PDF, which open the customer's chat and otherwise use the share sheet. The PDF uses the shared folder and file provider of `share_plus`, so check it after updating that package.

## State

| Provider | Responsibility |
| --- | --- |
| `SettingsProvider` | The parlour's branding (`Brand`), logo, payment QR image and PIN |
| `AppLockProvider` | Whether the app is locked now (memory only) |
| `CustomerProvider` | Customers and search |
| `CategoryProvider`, `ServiceProvider` | Service catalogue (both in `category_provider.dart`) |
| `PackageProvider` | Packages and their validity |
| `VisitProvider` | Visits, payments, write-offs and report queries |
| `AppointmentProvider` | Appointments and their notifications |
| `ExpenseProvider` | Expenses |
| `DashboardProvider` | Today's and this month's figures and the latest visits, for the home screen |
| `ReminderProvider` | Reminder search, selection and message template |

## Navigation

Routes use `go_router` and are all defined in `lib/app.dart`.

- **With bottom navigation:** `/`, `/customers`, `/reports`, `/appointments`
- **Full screen:** everything else, such as `/new-visit`, `/visit/:id` and `/settings`

`/new-visit` handles three cases through query parameters:

| Parameter | Effect |
| --- | --- |
| `customerId` | Starts a visit with that customer selected |
| `fromAppointmentId` | Completes an appointment, with its services filled in |
| `editVisitId` | Edits an existing bill |

## Conventions that matter

- **Bills are snapshots.** Visit lines store their own names and prices. Never rebuild an old bill from the current catalogue.
- **Date ranges exclude the end.** Report queries use `>= start AND < endExclusive`; get both from `DateRange`.
- **Report totals are calculated in SQL,** not by looping over rows in Dart.
- **DAOs throw friendly errors.** Those that implement `UserMessageException` carry a message meant for the user. Never show any other error's text.
- **Loading can fail.** Providers use the `LoadState` mixin, and screens that load their own data use `LoadsData`. Show `LoadError`, with its Retry button, when `loadFailed` is true. An empty list and a failed load must look different. `isReady` says there is something to show, also during a refresh; `isLoading` is true whenever data is being read.
- **Saving can fail.** Save through `trySave` (`lib/shared/widgets/load_and_save.dart`), and use `DialogSaveButton` in dialogs. They show a message and keep what was typed.
- **Multi-row writes belong in a transaction.** See `VisitDao.insertVisit`.
