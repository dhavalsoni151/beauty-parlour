# Design

The app's style is **clean and calm** (Q20): white space, clear numbers, and the brand colour used only for the main action and the current selection.

**Status:** the owner approved the mock-ups below on 27 December 2026. The text styles, colours and shared components are in place; every screen has its new layout.

## In the code

* Colours, text styles, corners and spacing are in `lib/core/theme/app_theme.dart`. Screens get colours from `context.colors` and text styles from `context.text`, so they follow the light or dark theme by themselves. `AppRadius` and `AppSpace` are the same in both.
* The parlour's colour is `context.brandColor`, and its pale version `context.brandTint`. `BrandPalette` darkens a colour that is too light for white text, or in the dark theme lightens one that is too dark to read. Text and icons on it use `context.onBrandColor`. The secondary and accent colours stored for the first parlour are kept but no longer shown, because this style uses one brand colour.
* Shared components are in `lib/shared/widgets/design.dart`: cards, rows, figures, notices, statuses, initials, sheets and the bottom action bar. Buttons, chips and fields get their look from the theme.
* To see every component, open **Settings → Design Preview** in a debug build.
* `test/design_test.dart` fails when a screen sets its own font size, corner size, colour or shadow, when a text colour is hard to read, or when a component doesn't fit a small phone with 200% text. Printed documents, payment codes and logos are left out.
* `test/screen_sizes_test.dart` opens every screen in light and dark with each ready-made colour, and fails when text on it is hard to read.

## Mock-ups

Home, Services and Payment (steps 2 and 3 of New Visit) and the customer profile. All names and amounts are made up.

![Mock-ups in pink](design/mockups-pink.png)

The same screens with another parlour's colour:

![Mock-ups in teal](design/mockups-teal.png)

### What changes

* **Home** starts with shortcuts and today's figures, then the last 5 visits, appointments, customers to contact and this month. The approved mock-up was shorter; the parlour asked for its earlier sections back on 28 December 2026 (Task 15.2).
* **Bottom bar:** appointments replace Reports, which moves to More. If a parlour switches appointments off, Reports takes that place again.
* **Services** can be searched and filtered by category. The total and the Continue button stay on screen.
* **Payment** shows the amount to pay first, offers Full, Half and Pay later, and says in words what is still owed. The discount moves here from the Services step.
* **Customer profile** shows the balance, last visit and quick actions at the top.

Billing rules stay the same.

## Rules

| Item | Rule |
| --- | --- |
| Text sizes | 32 main amount, 20 title, 16 heading, 15 row text, 14 supporting text, 12 small labels. Nothing smaller than 12 |
| Spacing | 4, 8, 12, 16, 24 |
| Corners | 8 for chips, 12 for cards, buttons and fields, 20 for sheets and dialogs |
| Surfaces | Near-white background, white cards with a thin line. No gradients or shadows |
| Brand colour | Main button, current selection and text links. It is darkened when white text on it would be under 4.5:1. In the dark theme it is lightened instead, with dark text on it |
| Dark theme | Near-black background and dark grey cards with a thin line. Payment codes and logos stay on white, and printed documents don't change |
| Red, amber, green | Only for a problem, a warning or a completed payment, always with words and an icon |
| Main action | One filled button per screen, fixed at the bottom |

| Light theme | Value | Contrast |
| --- | --- | --- |
| Text | `#1D1B20` | — |
| Supporting text | `#5F5B66` | 5.8:1 on grey fields |
| Pink, darkened from `#E91E8C` | `#C2176F` | 5.8:1 with white |
| Problem | `#B3261E` | 5.8:1 on its tint |
| Warning | `#8A4B00` | 6.5:1 on the background |
| Done | `#1E6B34` | 6.6:1 on white |

In the dark theme, all of these are at least 4.5:1 on the background, cards, fields and their own tint, which `test/design_test.dart` checks:

| Dark theme | Value |
| --- | --- |
| Background, cards, fields | `#131216`, `#1D1B21`, `#2A2830` |
| Text | `#ECE9F0` |
| Supporting text | `#B5B0BD` |
| Problem | `#F2938C` |
| Warning | `#F0B264` |
| Done | `#7BC792` |

### Words and icons

| Meaning | Say |
| --- | --- |
| A customer coming to the parlour | Visit |
| What they are charged, including the PDF and the message | Bill |
| Money owed | Still to pay. The list of these bills is Pending Payments |
| State of a bill | Paid, Partly paid, Not paid, Written off, Cancelled |
| State of an appointment | Booked, Completed, Missed, Cancelled |
| An appointment, where space is short | Booking |

* Titles and buttons start each main word with a capital. Row names, messages and helper texts are plain sentences. No exclamation marks in the app itself.
* The stored values, such as `PENDING` and `NOT_ATTENDED`, stay as they are.
* Icons are Flutter's own rounded ones, whose names end in `_rounded`. `test/design_test.dart` checks this.
* An empty screen uses `EmptyState`: a small picture, a title and a sentence. It has no button of its own when the screen already has a fixed one.

### Large text, small phones and tablets

* Every screen must work at 200% text on a phone 320 wide. When `context.hasLargeText` is true, things that sit side by side go under each other: use `ButtonRow` for buttons and `BesideOrBelow` for anything else.
* Never cut a word or an amount across two lines. `MainAmount` shrinks a large figure to stay on one line.
* Anything that can be tapped is at least 48 by 48, and an icon button has a tooltip, which screen readers read out.
* On a wide screen, `PageWidth` keeps a page at 720 or narrower. From 900 wide, the customer list sits beside the open profile. The calendar uses the full width.
* `test/screen_sizes_test.dart` opens every screen on a small phone, a phone on its side and a tablet, and checks all of this. A new route is added to the list in `test/support/all_screens.dart`.

### Loading, messages and motion

* While something loads for the first time, show `LoadingRows`. When it is refreshed, keep the old content until the new has arrived. `LoadsData` does both.
* Say what happened with `showMessage` or `messenger.say`, in one short sentence. A new message replaces the one before it.
* If nothing is lost, do it at once and offer **Undo**: hiding a customer or service, removing someone from the waiting list, or marking an appointment as missed. Ask first when it can't be undone, and always when it changes money already recorded.
* Motion takes 150 to 200 milliseconds and only shows where something came from. Flutter shortens it to almost nothing when animations are off on the phone.
* `feelSaved()` gives one gentle vibration after a bill, payment, expense or cash closing is saved. Use it for nothing else.

## Review of the current screens

Reviewed on 27 December 2026 by showing 21 screens at 360 × 780 with made-up data, and by reading the code. No parlour staff were involved; that is Task 14.9. Problems are ranked by their effect on daily work.

| # | Problem | Where | Fixed in |
| --- | --- | --- | --- |
| 1 | The total and the button to continue are below the whole service list, so every bill needs scrolling | New Visit, Services | 14.4.1 |
| 2 | Closing an unfinished bill discards it without asking | New Visit | 14.4.3 |
| 3 | Home shows coloured shortcuts and summary cards before pending payments and appointments, which need scrolling | Home | 14.3.2 |
| 4 | Appointments take two taps through More, and the bottom bar then highlights Home | Navigation | 14.3.1 |
| 5 | Text is hard to read: hint text 2.3:1 to 2.6:1, orange labels 2.6:1, gold text 1.8:1, white on pink 4.2:1. The goal is 4.5:1 | Everywhere | 14.2.1, 14.7.1 |
| 6 | Text as small as 9 and 10 on badges, shortcuts and the New Visit label | Everywhere | 14.2.1, 14.7.1 |
| 7 | Pink, purple, orange, red, green, gold and blue compete, so the main action doesn't stand out | Home, More, Reports | 14.2, 14.5 |
| 8 | Expense rows are too wide for a 360-wide phone, so the payment method runs under the amount | Expenses | 14.5.5 |
| 9 | Large coloured headers push useful information down | Home, Customer Profile, Bill | 14.3.2, 14.4.4, 14.5.1 |
| 10 | The balance is one of four equal boxes, with no way to receive payment there | Customer Profile | 14.5.1 |
| 11 | Finding customers to remind needs two groups of filters before any name appears, and some labels are cut off | Reminders | 14.5.2 |
| 12 | Favourite services are listed twice, once under Favorites and again in their category | New Visit, Services | 14.4.1 |
| 13 | Back is a text button on the right, away from its usual place | New Visit | 14.4.1 |
| 14 | "Pending" means both an unpaid bill and an appointment that hasn't happened yet | Home, Appointments, Payments | 14.8.1 |
| 15 | Wording slips: "1 services", "Favorites" beside British spelling, and Visit and Bill used for the same thing | Several | 14.8.1 |

**Taps now:** billing one service with full payment takes 6 taps plus scrolling: New Visit, customer, service, Proceed to Payment, Full, Save Bill. The new layout keeps the 6 taps and removes the scrolling. Repeat Last Visit already shortens it further for regulars.
