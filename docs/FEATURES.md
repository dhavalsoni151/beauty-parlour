# Features and business rules

This describes what the code does today. Bugs are listed separately in [Known issues](KNOWN_ISSUES.md).

## Setting up a new install

After the splash screen, a new, empty install opens a short set-up: **Set Up a New Parlour**, **I Have a Setup File** or **I Have a Backup**.

- It shows only when no parlour name is saved and there are no records. Phones already in use and restored backups go straight to the home screen.
- There are five steps: the parlour's details, where only the name is required; the logo and colour, with a preview; how customers pay; safety, which offers a PIN and explains that the records are only on this phone; and services, to choose from a list of common ones. All but the first can be skipped.
- Each step is saved. If the app is closed, the set-up goes on from the same step, after the PIN if one was set.
- **I Have a Backup** opens the usual restore screen. If the restored backup holds records, the set-up is over.

## Setup files

A setup file prepares another phone in one step. The person selling the app sets up a parlour on their own phone, then uses **Make a Setup File** in Settings, under About. The parlour picks it with **I Have a Setup File** when the app first opens.

- It holds the parlour's name and contact details, logo, colour, UPI ID, usual payment method, message texts, hidden features, and the active services with their prices, times and return days.
- It never holds customers, bills or other records, the PIN, or a licence key. The app writes only what is on a fixed list, and refuses a whole file that has anything else in it. The uploaded payment QR picture is not included either.
- Every value is checked before anything is saved. The parlour first sees the name, the number of services and the UPI ID, because payments will go to that UPI ID.
- All of it is saved or none. Services the parlour already has are left as they are. The set-up then goes on from the first step, with the details filled in.
- The file is not encrypted or signed, so use only a file from someone you trust.

## First steps

After the set-up, the home screen lists four things to do: add a service, add a customer, make a bill and make a backup. Each is ticked once done. The list goes away when all are done, or with **Hide**. Parlours that already used the app before the set-up existed don't see it.

## Demo

**See a Demo**, on the first set-up screen and in Settings under About, shows the app with a made-up parlour and two months of records.

- The demo has a database file of its own, `demo.db`. It is made when the demo starts and deleted when it ends, so nothing done in it reaches the parlour's records.
- A bar over every screen says it is a demo, and **Leave Demo** ends it. Closing the app ends it too. If a PIN is set, it is asked for on the way back.
- The demo can't be backed up or restored, and it sets no appointment notifications. The home screen widget keeps showing the real appointments.
- Its phone numbers start with 1, which no Indian mobile number does.

## Common services

The last set-up step, and **Add common services** on the Service Categories screen, list services many parlours offer, in seven categories.

- The app suggests no prices. A service is added only when a price is entered beside it, and all are saved or none.
- Services the parlour already has, in the same category and service type, aren't listed.
- The list is a draft until the owner has reviewed it.

## Importing customers and services

**Settings → Import From a File** adds customers or services from an Excel (.xlsx) or CSV file, using a template the app makes.

- A preview shows what is new, what is left out and what must be corrected. Nothing can be added while a row has an error, and then all new rows are saved or none.
- A customer is left out when the phone number is already used, in the app or earlier in the file. Without a phone number, the name is compared instead. Inactive customers count too.
- A service is left out when the same name exists in the same category and service type. Its price is never changed. Missing categories and service types are added.
- Dates are read as day, month, year. Two-digit years, impossible dates and formulas are errors.
- Imported customers count as added today, so the Customers report shows them as new.
- A file can have up to 5,000 rows and 5 MB. The copy that the file picker makes is deleted after reading.

## Service catalogue

Services sit under Category → Service Type → Service. The service type is optional. For example: Wax → Rica Wax → Full Arms.

- Active category names must be unique. Service names must be unique within their category and type. Both checks ignore case.
- A category, service or package that is in use can't be deleted; deactivate it instead. "In use" includes past visits, appointments and packages.
- Favourite services appear first when billing.
- **Share price list**, on the Service Categories screen, makes a PDF of the active services in the chosen categories, with the parlour's details and the date. Like the PDF bill, it can't show Hindi or other Indian scripts, or emoji; they appear as boxes.
- A service can have a **Time Taken** in minutes, used for appointment end times.
- A service can have a **Return After** number of days, for when a customer usually needs it again. It is used for reminders.

## Packages

A package bundles services at a special price between a start date and an expiry date, both inclusive.

- To be used, it must be active, contain services and be valid on the visit date.
- Validity is checked again when a new visit is saved. Editing an old visit skips this check and keeps the original package details.
- A visit can have one package, plus any number of individual services.

## Customers

- On a tablet at least 900 wide, the list and the chosen customer's profile are side by side.
- A customer can be deactivated but not deleted. It happens at once, and the message offers **Undo**. Inactive customers are hidden from lists, choices and reminders, and their history is kept. The **Inactive** filter on the customer list shows them, and **Reactivate** on their profile brings them back.
- When a new or changed phone number already belongs to another customer, the app warns and offers to open or use that customer. The user can save anyway. Spaces, dashes and country codes are ignored.
- **Choose from Contacts** fills in a new customer's name and phone number. The phone's own picker is used, so the app needs no contacts permission and sees only the chosen contact. For a saved customer, the button beside the phone number takes only the number.
- **Call** on the profile opens the dialler with the number; the user starts the call. **WhatsApp** opens the chat, in the app chosen with **WhatsApp to Use** in Settings. A number without a country code is taken as Indian.
- Allergies, skin type, hair colour formula and preferences are optional and shown on the profile. Allergies are also shown in red while choosing services for a bill.
- The list shows each customer's last visit and what they still owe. On the profile, **Receive** next to the balance takes a payment, and asks which bill it is for when several are unpaid.
- **Groups** on the customer list opens the parlour's own groups, such as VIP or Bridal. A customer can be in any number of them, chosen by ticking names in the group or on the customer's form. Once there are groups, the list can show one at a time. Two groups can't have the same name. Deleting a group keeps its customers. The phone number and groups show under the name wherever customers are searched or chosen. An inactive customer keeps their groups but isn't counted.
- A customer can have one referrer, who can't be themselves. The Customers report lists the top referrers, counting customers added in the chosen period. The app doesn't give a reward.

### Before and after photos

- A bill has a **Photos** card with a **Before** and an **After** side. A photo is taken with the camera or chosen from the phone. The app needs no permission for either, and gets only the chosen picture.
- The first time, the app asks whether the customer agrees, and keeps the date. Without that nothing can be added.
- The customer's profile shows the photos of each visit side by side, latest first. Tapping one opens it, to zoom in or delete it.
- **Delete All Photos** on the profile deletes every photo of the customer and forgets that they agreed.
- Photos are in the app's private folder, not in the gallery, and are made smaller, to at most 1280 pixels each way. A backup includes them; see [DATABASE.md](DATABASE.md).
- A cancelled bill keeps its photos, but none can be added. The photos can be hidden in Settings, under Features.

## Appointments

Statuses are `PENDING` (shown as Booked), `COMPLETED`, `NOT_ATTENDED` (shown as Missed) and `CANCELLED`.

- An appointment needs a customer and at least one service.
- The end time is worked out from the **Time Taken** of the services, times their quantity. Services without one add nothing. If none has one, there is no end time, and the appointment counts as 30 minutes long. Times never run past the end of the day.
- Changing a service's time taken doesn't change saved appointments. Saving an appointment again works out its end time again.
- If a pending appointment overlaps another pending one, the app lists the clashes and asks before saving. One may start the moment another ends. The number of staff isn't considered yet.
- The **Day** and **Week** views show 08:00 to 21:00, and more when an appointment falls outside that. Overlapping appointments sit side by side. Tapping a free time books that half hour. Cancelled appointments appear only when filtering by them.
- A new appointment can **Repeat** every 1, 2, 3, 4, 6, 8 or 12 weeks, 2 to 12 times. All of them are saved together, after one warning listing any clashes. A package must be valid up to the last date.
- The first time a reminder is set, Android asks to allow notifications, and the app offers to open the phone's alarm setting so reminders come on time. That offer is made once. Reminders still to come are set again each time the app starts.
- Editing, cancelling or deleting a repeat booking asks whether to include the later ones. Only later ones that are still pending are changed. They move by the same number of days and take the same time, services, notes and reminder. Completed and missed ones never change.
- After booking or moving a coming appointment, the app offers an editable confirmation with the date, time and services. The user sends it; nothing is sent by itself. **Send Confirmation** in an appointment's menu offers it again, and the wording can be changed from the Appointments screen.
- The **waiting list** holds a customer, the services they want and the first and last date that suit them. When a coming appointment is cancelled or deleted, the app lists everyone waiting for that date, whatever their services. Booking one of them fills in the form, and they leave the list once it is saved. Dates that have passed stay on the list, marked, until removed.
- Appointments marked as missed are counted on the customer's profile and shown when booking for them. The count never blocks a booking.
- Reminders can be 15, 30 or 60 minutes before, or off. The default is 30.
- **Start the Bill** on an appointment, or "Mark as Completed" in its menu, opens a pre-filled visit. The appointment is completed only when that visit is saved, and both are saved together. If the appointment is no longer pending, the visit isn't saved.
- An appointment linked to a visit can't be deleted.

### Bridal bookings

A bridal booking keeps all the events of one occasion, such as a trial, a haldi and a wedding, in one place. It is under **Bridal** in the More menu and in the menu on a customer's profile.

- Each event is an appointment with a name, so it is in the calendar, has reminders and becomes a bill like any other. It belongs to the booking's customer, can't be repeated and doesn't use a package.
- The agreed price is for a whole event. It starts as the usual price of its services. A price that is typed is shared between them in whole rupees, in proportion to their usual prices, and the bill comes to exactly that.
- **Agreed** is the agreed price of the events still to come plus the bills of the others. A cancelled or missed event doesn't count. **Received** is what was paid on those bills plus what is still held.
- Money received for the booking counts as collected on that day. The bill of any of its events uses it from the start, up to the whole bill, and it never counts again. Bills outside the booking can't use it.
- What is held stays with the booking until its bills use it. When no event is to come, the app asks to settle it like an advance: as credit, given back or kept.
- Cancelling a bill opens its event again and puts the money back on the booking.
- Cancelling a booking cancels the events still to come. Only a booking without events and payments can be deleted.

### Home screen widget

An Android widget lists today's appointments that aren't completed, missed or cancelled: the time and services of the first four, and how many more there are. The parlour's logo is beside the title. Tapping it opens the app.

- Customers' names are left out, because anyone near the phone can read them. **Names on the Home Screen Widget** in Settings turns them on. The choice stays on this phone and isn't part of a backup.
- It updates when the user leaves the app, and about every half hour. The date is shown, so an old list is easy to notice.
- It is written in Kotlin (`TodayWidget.kt`) and reads the app's database directly, so it works while the app is closed.

## Visits and billing

Creating a visit has three steps: customer, services, payment. New visits can't be dated in the future.

New Visit has three steps: customer, services and payment. The total and the main button stay at the bottom.

- The last five customers served are listed first. Services start with the favourites, and anything chosen outside the open category is listed under **On this bill**.
- An amount or discount above what the bill allows is lowered to the most allowed, with a message beside the field. When a bill becomes smaller, the amount entered as received is lowered too.
- Leaving a bill with services on it asks first. So does leaving changes to a saved bill.
- **Unfinished bill.** A new bill is stored on the phone after every change. If the app closes, the home screen and New Visit offer to continue it, with the prices as typed. Saving any new bill clears it in the same transaction, so it can't be saved twice. It is left out of backups, and restoring a backup removes it.

**Repeat Last Visit** on the customer's profile, or **Repeat Last** in New Visit, adds the services of their latest visit that wasn't cancelled. It uses today's prices and names any service that is no longer offered. The discount, package and payments aren't copied: services from a package are added on their own at their normal price.

| Figure | Calculation |
| --- | --- |
| Subtotal | Sum of price × quantity |
| Discount | A fixed amount up to the subtotal, or a percentage up to 100% |
| Final total | Subtotal − discount, rounded to the nearest rupee. The stored discount is adjusted to match |
| Still to pay | Final total − paid, never below 0 |

| Status | Meaning |
| --- | --- |
| `PAID` | Nothing is owed |
| `PARTIALLY_PAID` | Shown as Partly paid. Something is paid and something is owed |
| `PENDING` | Shown as Not paid. Nothing is paid yet |
| `WRITTEN_OFF` | The remaining balance was cancelled, with a reason |
| `CANCELLED` | The whole bill was entered by mistake; it is kept but never counted |

- A **coupon** gives a percentage or an amount off, in place of a discount typed in. It has a first and last day, and can have a minimum bill (before the discount) and a limit on how many bills use it. The rules use the visit date. They are checked when it is applied and again when the bill is saved.
- The bill keeps the coupon's code and value, so changing the coupon later doesn't change old bills. An edited bill keeps its coupon after it has ended or been used up, but still needs the minimum bill. Cancelling a bill gives its use back. A coupon used on any bill can't be deleted, only deactivated.
- Payment methods are cash, UPI, card, bank transfer and other. The default one from Settings is already chosen when making a bill or receiving a payment.
- A new bill can be paid with several methods, such as part cash and part UPI. Each method is used once, is saved as its own payment together with the bill, and can be corrected or cancelled on its own. Together they can't exceed the total.
- A write-off clears the pending balance and is never counted as money collected.
- A write-off can be reversed from the bill. The balance becomes pending again, and the write-off is kept as a record but left out of reports.
- A payment or write-off and the bill's new balance are saved together. The balance is worked out from the stored bill and its payments, not from the screen.
- A payment can't be received on a written-off bill until the write-off is reversed.
- A written-off bill can't be edited until the write-off is reversed.
- A bill's total can't be reduced below the amount already paid.
- **Cancel This Bill** needs a reason and can't be undone. The bill, its payments and its write-offs stay in the history but are left out of every total, list of money owed and reminder, including for past months. If the bill came from an appointment, that appointment is pending again.
- A payment can be corrected (amount or method) or cancelled from the menu beside it, with a reason. A corrected payment keeps its original date. The old one stays in the history, crossed out. Neither is possible while the bill is written off.
- The bill shows each write-off's amount, date and reason, including reversed ones.
- Editing a visit replaces its services and discount, and keeps its notes. Payments are added with **Receive** on the bill, not by editing.
- Prices, fixed discounts and payments are entered in whole rupees. Percentages can have two decimals.
- Bills saved before this rule can contain paise and are not changed. Paying the suggested amount clears them exactly, and editing one that is fully paid keeps it fully paid.
- Displayed amounts are rounded to whole rupees, except the balance shown when receiving a payment.

### Money paid in advance

A customer's **credit** is money they paid that no bill has used yet.

- It is added from the customer's profile (**Credit** in the menu), or by keeping the extra when they pay more than a bill. When receiving a payment, the extra is kept only if that is ticked, because change may have been given.
- It pays a new bill when switched on under **Paid earlier**, before any other payment, or an old bill in **Receive Payment**. It can't go below zero or pay another customer's bill.
- It never expires and can be given back at any time, with a reason.
- **It counts as collected on the day it is received**, in that payment method. What is given back is taken off the collected money of that day. A bill paid with it counts as a sale but not as collected again. Cash closing follows the same rule.
- Cancelling the bill or that payment makes the credit available again. Cancelling a bill that added credit takes that credit back, and isn't possible once it has been used.
- What is left is worked out from the history each time and never stored. An entry made by mistake is cancelled with a reason and stays in the history.
- A bill that used or added credit can't be moved to another customer.

An **advance** is money taken for one booked appointment, on that appointment's screen. It can be taken in parts and follows the same rules for collected money.

- The bill made from the appointment uses it from the start. What is left over, or all of it when it is switched off, becomes the customer's credit when the bill is saved. Cancelling that bill puts it back on the appointment.
- When the appointment is cancelled or marked as missed, the app asks what happens to the money: keep it as credit, give it back, or the parlour keeps it. This can be decided later; until then, the appointment and the customer's profile show it.
- Money the parlour keeps stays in collected money, but is never a sale.
- An appointment with an advance can't be deleted or moved to another customer.

A **prepaid package** is several sessions of one service, sold together from the customer's profile. It is separate from **Packages**, which are sets of services for one visit.

- It has a number of sessions, a price for all of them and a last day. The last day is a year ahead unless another is chosen, and can be changed later. The form suggests what was sold last for the same service.
- It can be paid in parts. Only sessions that are paid for can be used, so a package never creates a debt.
- When its service is on a new bill, one session is used by itself. It can be switched off on the Payment step. The service then costs its usual price.
- A session puts the package's price divided by its sessions on the bill, in whole rupees. The last one takes what is left, so together they come to exactly the price. A discount or coupon applies only to the rest of the bill.
- An expired, ended or used-up package can't be used, going by the visit date. One bill uses at most one session of a package.
- Cancelling the bill or that payment returns the session. While a saved bill has the payment, its service can't be removed.
- Ending a package, even an expired one, gives back as much of the unused money as you choose, and the parlour keeps the rest. An entry made by mistake can be cancelled.
- The customer's profile shows what is left. **Prepaid** in the More menu lists every open package, starting with those that expire within 30 days.

A **gift voucher** is an amount paid now for anyone to use later. It is sold from **Prepaid** in the More menu or from a customer's profile.

- It gets a code of eight letters and numbers, without the ones that are easy to mix up. The code can be shared as a message. The buyer is a customer, a name or left out. For a customer, sharing opens the buyer's chat.
- It is paid in full when it is sold and has a last day, a year ahead unless another is chosen. That day can be changed later.
- **Use a Gift Voucher** on the Payment step asks for the code. Whoever has the code can use it, for any customer's bill, in one visit or several. It is used before credit, which doesn't expire.
- An expired or used-up voucher is refused, going by the visit date. A voucher pays only for a new bill, not for one that was saved earlier.
- Cancelling the bill or that payment puts the money back on the voucher.
- It can be given back only while no bill has used any of it.

### Loyalty reward

**Settings → Loyalty** turns on a reward for every customer. It is off until then, and starts at 2% of each bill.

- A bill earns the reward once it is fully paid, in whole rupees, worked out from its total after any discount. Bills that are unpaid, written off or cancelled earn nothing, and neither do bills from before the reward was on.
- On the Payment step, **Loyalty Reward** takes what the customer has off the bill. It comes off after the discount, up to what the bill comes to; the rest stays for later. The customer's profile shows what they have.
- The reward is a discount, not money received. The Financial report shows it on its own line, and it never counts as collected.
- Cancelling a bill returns the reward it used and takes back what it earned. If that was already used, the next bills make up for it first.
- A saved bill keeps the percentage and the reward it was saved with. Turning the reward off hides what customers have; turning it on again brings it back.
- The bill, its PDF and its message show the reward used, and the message says what a paid bill earned.

### GST invoices

**Settings → GST Invoices** is for a parlour that is registered for GST. It is off until then, and needs a valid GSTIN.

- New bills become tax invoices with a number such as `INV/26-27/0001`, which goes up by one and starts again each April. A cancelled invoice keeps its number.
- Prices include GST, so a customer pays the same as before. The bill shows the tax inside its total, at the rate for services, for products, or the product's own.
- An invoice keeps its number, GSTIN and rates. Bills made while GST is off never become invoices.
- The PDF is titled Tax Invoice and lists the taxable value, CGST and SGST for each rate. The Financial report adds them up, and its Excel export lists every invoice.
- What an accountant should check is in [GST.md](GST.md).

### Sharing a bill

A bill can be shared when it is saved, or at any time with the share icon on it. A cancelled bill can't be shared.

- **Message**: the visit date, services, total and anything still owed. It can be edited before sending.
- **PDF bill**: the parlour's name, logo, address and phone from Settings, the bill lines, discount, payments, write-off and balance. Cancelled payments are left out. It is not a tax invoice.
- The PDF's font covers English and other Latin letters and ₹. Other scripts, such as Hindi, and emoji appear as boxes.

## Products

**Products** in the More menu keeps what the parlour sells and uses, counted in whole packs.

- A product has a name, what the parlour pays, what a customer pays, and the number at which the app warns. A product without a price for customers is only used in the parlour. Two products can't have the same name.
- Stock changes only by adding, taking out or counting again, and each change is kept with its date and note. Taking out asks whether it was used, or damaged or expired, and can't be more than is left. A wrong entry is put right with **Count Again**, which needs a reason.
- A product is running low when as many as its warning number, or fewer, are left. The home screen shows how many are, once there is a product.
- **Product** on the Services step of a bill adds something to sell, at its price. A bill can have only products. The discount on a bill covers its products too.
- Saving a bill takes its products out of the stock. Changing the number, removing one or cancelling the bill puts back what is no longer sold. More can be sold than the app thinks there is; it says so, and the product then asks to be counted.
- Products are reported apart from services: in the **Products** report with what they had cost, and as a line in the Financial report. Reports about services leave them out.
- What was paid for stock isn't added to expenses by itself.
- A product that is no longer used is switched off, not deleted.

### What a service uses

- **Products Used** in the menu of a service sets which products it uses and how much each time. A product can say how much is in one, such as 500 ml; without that, amounts are parts of a pack, such as 0.1.
- The cost is the product's price for the parlour, shared out by the amount. Each bill keeps the cost of the day it was saved, so later changes don't touch it.
- **Sales Less Product Cost** in the Services report shows what each service leaves. It says clearly that rent, salaries, commission and other expenses aren't taken off, and how many bill lines are older than this figure. It is before discounts on the whole bill, and is also in the Excel export.
- Billing a service doesn't change the stock, as an opened pack lasts for many. **Take Out** records a pack that is used up.

## Staff

**Staff** in the More menu lists the people who work at the parlour, with an optional phone number and commission. They don't have their own login.

- Once there is someone, a bill and an appointment have a **Staff** row to choose who does each service. It is always optional, and one tap chooses the same person for everything. The bill of an appointment starts with the people booked for it.
- A bill keeps the commission it was saved with. Changing someone's percentage counts from the next bill, or when another person is chosen on an old one.
- Two appointments at the same time don't ask about an overlap when every service has someone chosen and nobody is on both.
- The **Staff** report shows the services, sales and commission of each person, before discounts on the whole bill, and what was done without anyone chosen. Products are left out. Commission that is paid isn't added to expenses by itself.
- Someone on a bill or an appointment can't be deleted. With **Works Here** off they are no longer offered, and old bills still show them. The name on a shared bill is only the parlour's.

## Cash closing

**More → Cash Closing** checks the cash in the drawer against the records of a day. Today or any earlier day can be closed.

- Expected cash = cash at the start of the day + cash payments − cash expenses, rounded to the nearest rupee. Other payment methods don't count, nor do cancelled bills and payments.
- The start of the day is filled in from the cash counted at the latest closing before it. It can be changed, for example when cash was taken to the bank.
- A note is required when the counted cash differs from the expected cash.
- A closing keeps its figures. If a cash payment or expense of that day is added, changed or removed later, the day is marked and shows both figures. Nothing is blocked. Updating the closing clears the mark.
- A day has one closing, so closing it again replaces the earlier one.
- Past closings are listed latest first, with differences in red.

## Expense bill photos

- An expense can have photos of its bill, taken with the camera or chosen from the phone. They are kept when the expense is saved; going back without saving keeps nothing.
- Tapping a photo on the expense opens it, to zoom in or delete it. A photo that was already saved is deleted at once, without waiting for **Save Changes**.
- The list of expenses says how many photos each one has. Deleting an expense deletes its photos too.
- They are stored, backed up and hidden in Settings like [before and after photos](#before-and-after-photos).

## Recurring expenses

Expenses such as rent can repeat every week, month or year. The home screen lists each one from the day it is due.

- Nothing is recorded until the user taps **Add** and confirms. The amount, payment method and date can be changed first, up to today.
- **Skip** moves to the next date without recording anything.
- Each due date can be dealt with only once. Several missed dates are asked about one after another.
- A warning appears when a similar expense was already entered by hand: the same category, with the same description or amount, from a week before the date (2 days for weekly ones) until the next date.
- One due on the 31st falls on the last day of shorter months.
- Deleting a recurring expense keeps the expenses already added.

## Reports and dashboard

**Home screen.** From top to bottom: shortcuts, today's figures, the last 5 visits, appointments, customers to contact, and this month's sales, figures, top services, packages and payment methods. Parts that a parlour has hidden are left out.

- *Pending payments* counts every bill that isn't fully paid, of any date.
- *Last 5 Visits* are the latest by visit date, newest first, without cancelled ones. A tap opens the bill.
- An appointment stays on the list after its time has passed, until it is completed, cancelled or marked as missed. When there are none today, the next three are shown.
- *Products running low* appears only when there are some.

**Navigation.** The bottom bar has Home, Bookings, New Visit, Customers and More. Reports is in More, and takes the place of Bookings when appointments are hidden. Back on these screens returns to Home first.

**Reports** start with a summary in words, then show the details. Sales are drawn for every day of the period, including days without any, or for every month when it is longer than two months. Lists compare the figure they are sorted by.

**Sales target.** One target applies to every month until it is changed. The home screen and the Financial report for this month compare it with net sales and show how much a day is still needed, counting today.

| Figure | Meaning |
| --- | --- |
| Gross sales | Subtotals before discount |
| Net sales | Final totals after discount |
| Collected | Payments received in the period |
| Profit | Collected − expenses |
| Came back | Customers who visited in the period and also before it |

**Collected and profit use the payment date.** If a customer pays today for last month's visit, the money counts today. Sales, pending and written-off amounts stay with the visit date, so collected plus pending may not equal net sales for a period. The Customers report is about each customer's visits in the period, so its collected amount is what has been paid for those visits.

**Comparison.** The Financial report shows net sales, collected money and expenses next to those of the period before. This month and this year so far are compared with the same days of the one before, and this week with the same weekdays of last week. Other periods are compared with as many days just before them. When the earlier figure is zero, the change is shown as an amount instead of a percentage.

**Busy times.** Visits are counted by day of the week, with the average for each such day in the period. Hours come from the start times of appointments, because a visit's time is when its bill was entered. Cancelled appointments aren't counted.

**Export.** The open report can be shared as an Excel file for the chosen period, with one sheet per list. Exported lists are complete, while the screen shows only the top services and customers. Birthdays are always those of the current month, and package usage covers all dates. The file isn't protected by a password and can contain customers' names and phone numbers.

## Search

The box at the top of the home screen searches customers, bills and services together.

- Customers are found by name or phone number. Spaces and dashes in numbers are ignored.
- Bills are found by customer, by a service on the bill, or by bill number, with or without `#`. The latest come first.
- Services are found by their own name, their type or their category.
- Up to 20 of each are shown. Inactive customers and services and cancelled bills are included and marked.

## Customer reminders

Finds active customers who are due for another visit. There are two rules:

- **A service with a return time**: the customer is due once that many days have passed since they last had that service, even if they visited for something else since. The service is named on the list, under Customers to contact and in the message.
- **The general rule**, for customers who have never had such a service: their latest visit is older than a chosen number of days.

Details:

- General rule defaults: more than 25 days ago, with a latest bill of at least ₹300.
- Results can be filtered by category and package use. The days and amount don't apply to services with a return time. Customers who have never visited have a separate list.
- Several customers can be selected and messaged one after another. **Skip** goes on to the next one, and closing the message stops.
- Customers with any reminder activity in the last 15 days are hidden. This period can be changed.
- Payment reminders, birthday and festival messages and review requests count as contact too.
- Customers to contact, on the home screen, also lists customers whose latest visit was exactly one month ago.

The message template supports `{customer_name}`, `{days_since_visit}`, `{last_visit_date}`, `{visit_amount}`, `{services}` and `{parlour_name}`. The message for a due service has its own wording, with `{customer_name}`, `{due_services}`, `{last_visit_date}` and `{parlour_name}`.

### Lost regular customers

Lists customers who used to come regularly and have stopped. It opens from the Customers report and from the menu on the reminders screen.

- **Regular** means visits on at least 4 days, with at least two in three gaps no longer than one and a half times the usual gap. The usual gap is the median.
- **Stopped** means away for more than twice the usual gap, and for more than 30 days.
- Customers with an appointment booked aren't listed.
- **Send** prepares a "we miss you" message to edit and share, and records it as a come-back reminder. The pencil changes the wording. It supports `{customer_name}`, `{last_visit_date}` and `{parlour_name}`.

### Payment reminders

**Remind** on Pending Payments prepares one message for everything the customer owes, over all their unpaid bills. It can be edited before sharing. The date is recorded once it has been shared, and shown on the list and the customer's profile.

The pencil at the top of the screen changes the standard wording. It supports `{customer_name}`, `{amount_due}`, `{visit_date}` and `{parlour_name}`. With several bills, `{visit_date}` lists every date.

### Birthday messages

The **Birthdays** card on the home screen lists active customers whose birthday is today or in the next 7 days. **Greet** prepares a message to edit and share, and the customer leaves the list once it has been shared. They come back for their next birthday.

- A birthday on 29 February is shown on 28 February in other years.
- The pencil on the card sets the wording and an optional offer, such as "20% off any facial", which can be valid for a number of days from the birthday.
- The wording supports `{customer_name}`, `{offer}`, `{offer_expiry}` and `{parlour_name}`. Lines with `{offer}` or `{offer_expiry}` are left out when there is nothing to show.
- The app doesn't apply the offer to a bill. Enter it as a discount.

### Festival messages

**Festival Messages** in the menu of the Reminders screen opens messages for Diwali, Karva Chauth, New Year and the wedding season. They are sent to one customer at a time, after a preview that can be edited. A customer who was sent one in the last 90 days is marked and moves to the end of the list, but can be sent it again. The pencil changes the wording, which supports `{customer_name}` and `{parlour_name}`.

### Review requests

Once a Google review link is saved in Settings, **Ask for a Review** appears after a visit is saved. Each customer is asked only once: it isn't offered again after the message has been shared. The app can't tell whether they left a review.

**Share Bill** opens the PDF in WhatsApp at once. WhatsApp drops text that comes with a PDF, so a message with emojis waits in the app and is sent after it, or skipped with **Not Now**. Other apps in the share sheet, such as email, get both together. The message screen also offers to add the parlour's Instagram, its Google profile and a review request, each only when it is filled in. At first the message footer decides which are ticked; after that every tick is remembered at once, even if nothing is sent. The PDF has the links remembered from the bill before. For a bill, these ticks replace the same details of the message footer. A review request counts as made once the bill was shared, and is not offered again for that customer.

### Sending

Nothing is sent automatically. A message for a customer with a full phone number opens their chat with the text typed in. **WhatsApp to Use** in Settings chooses between WhatsApp, which is used at first, and WhatsApp Business. When the chosen one isn't installed, the other is used. A PDF bill opens there too; if WhatsApp doesn't know the number, it asks who the file is for. Without a full number or WhatsApp, and for anything not meant for one customer, such as a price list, the phone's share sheet opens. A message counts as sent once the chat opens, because the app can't tell whether it was delivered.

## Turning features off

**Settings → Features** hides what a parlour doesn't use: appointments, bridal bookings, packages, prepaid packages and gift vouchers, products, staff, coupons, photos, reminders, expenses or cash closing. Everything is shown at first.

- A hidden feature leaves the More menu, the home screen, billing and the reports. Hiding expenses also hides profit, and hiding reminders also hides birthdays.
- Nothing is deleted. Records still count, old bills still show their package or coupon, and appointment notifications already set still arrive.
- An Excel export of a report still contains every figure, including expenses.

## Settings and PIN lock

- Settings hold the parlour name, owner, phone, address, the default payment method (cash until changed) and a payment QR image.
- With a **UPI ID** set, choosing UPI while billing or receiving a payment shows a QR code with the payee, amount and bill reference filled in. The amount is what was entered, or the rest of the bill. Without a UPI ID, the uploaded image is shown.
- The app can't tell whether a UPI payment arrived, and says so beside the code. Staff check their UPI app and record the payment.
- Instagram, a website and a Google profile (a Google Maps link) are optional. **Message Footer** chooses which contact details end every shared message; it is empty at first. It can still be edited in each preview. A detail that the message already contains isn't repeated.
- PDF bills and price lists always show the address and phone, and also Instagram and the website when chosen for the footer.
- **Settings → Branding** sets the parlour's name, tagline, logo and colour, with a preview. **Reset** goes back to the app's own look but keeps the name. The logo appears when the app opens, on the home and PIN screens, on appointment reminders, on the home screen widget and in PDFs.
- **Add Logo** opens **Fit Your Logo**, to zoom in on a picture and move it. It warns about a picture that is small, blurry, very light or very wide, but doesn't refuse it. **See Examples** explains what makes a good logo.
- After a logo is saved, the app offers to put it on the phone's home screen as an icon with the parlour's name. **Settings → Branding** can do it later. The icon changes with the logo and name. This needs Android 8 and a home screen app that allows it.
- Android doesn't let an app change its own icon, so "Elite Parlour" with its flower stays in the list of apps. Some phones add a small copy of it to the corner of the parlour's icon.
- "Powered By Elite Code Technologies" is below the logo when the app opens, in the set-up and on the PIN screen, and at the end of Settings. It is never on bills, messages, price lists or anything else a customer receives; `test/parlour_logo_test.dart` checks this.
- **Settings → Light or Dark** sets how the app looks: light, which it is until changed, dark, or the same as the phone. In the dark, the parlour's colour is shown in a lighter shade. Payment codes and logos stay on white so they can be scanned and seen. PDFs and the home screen widget don't change. The choice is part of a backup, but not of a setup file.
- **Settings → Language** shows the app in English, Hindi or Gujarati, and changes it at once. It can also be chosen on the first set-up screen. It belongs to the phone: it isn't in backups or setup files, so two phones of a parlour can differ.
- The ready-made messages, shared bills, dates and the home screen widget follow the language. A message that was reworded stays as it was written, and so does everything staff type, such as the names of services.
- PDF and Excel files are always in English, because the PDF tool can't draw Hindi or Gujarati letters. The date picker and the copy and paste menu are part of the Android toolkit and stay in English too.
- The logo is stored at up to 512 pixels each way and the payment QR image at up to 800, so both fit in a backup.
- The colour can be one of 8 ready-made ones or any other. One that is too light for white text is shown in a darker shade, in the app and in printed documents. The colours for paid, pending and problems never change.
- A new install has neutral branding: "My Beauty Parlour" and a plain icon. Phones that used the app before branding was added keep the Priyanka Beauty Parlour name, logo and colours, and so do backups made then.
- The optional PIN has 4 digits. It is requested when the app starts and whenever it returns from the background, but not right after it is chosen.
- While the app is locked, screen readers and the keyboard can't reach the screen behind the lock, and Back leaves the app. After unlocking, that screen is as it was, with any unsaved text.
- After 5 wrong PINs, each further attempt has to wait: 30 seconds at first, doubling up to 15 minutes. Closing the app doesn't reset this.
- **Unlock With Fingerprint** appears under the PIN once one is set. The app then asks for a fingerprint when it opens, or a face where the phone allows apps to use it, and the PIN always works instead. Any fingerprint saved on the phone opens the app, and Android does the checking: the app never gets the fingerprint. Turning the PIN off turns this off too, and it isn't in backups.
- There is no PIN recovery. The PIN belongs to the phone: it isn't in backups, and a restore never changes it.
- App content is hidden in the recent apps view. Screenshots still work while the app is open.
