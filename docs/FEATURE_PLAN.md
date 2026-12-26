# Feature Plan

New features planned for after the bug fixes, using the same format and rules as the [README](../README.md). Nothing here has been built yet.

**When to start:** after the first release (Task 5.2). Phase 6 can start sooner, once Phase 1 and each task's dependencies are done.

**Rules for every task**
* Follow README Section 9 (Git Policy) and Section 10 (Rules & DoD). Status symbols are explained in README Section 11.
* "Q" numbers are decisions listed in README Section 12. A task can't start until its decisions are made.
* A schema change needs a migration, backup support and tests; see [Changing the schema](DATABASE.md#changing-the-schema).
* When a phase's status changes, also update the Quick Status Overview in the README.

## Overview

Size is relative effort: S = small, M = medium, L = large.

| Task | Feature | Priority | Size | Depends on |
| ------ | ------ | ------ | ------ | ------ |
| 6.1 | UPI QR with the amount filled in | High | S | 1.3 |
| 6.2 | Payment due reminders | High | S | 1.2, 1.4 |
| 6.3 | Repeat last visit | High | S | 1.2 |
| 6.4 | Birthday offers | Medium | S | — |
| 6.5 | Service-based reminders | High | M | 3.2 |
| 7.1 | Split payment & default method | Medium | S | 1.4 |
| 7.2 | Day-end cash closing | High | M | 1.4, 3.3 |
| 7.3 | Advance payments | High | M | 1.4, 3.3, Q11, Q12 |
| 7.4 | Customer credit | Medium | M | 1.4, 3.3, Q11, Q12 |
| 7.5 | Prepaid packages | High | L | 7.4, Q11, Q12 |
| 7.6 | Bill sharing & PDF receipts | High | M | 1.3 |
| 7.7 | GST invoices | Low | M | 7.6, Q13 |
| 8.1 | Beauty notes & referrals | Medium | S | — |
| 8.2 | Before & after photos | Low | M | 1.1, 3.1 |
| 8.3 | Contacts & quick actions | Medium | S | 4.2 |
| 8.4 | Calendar & service duration | High | L | 3.2 |
| 8.5 | Repeat bookings & confirmations | Medium | M | 8.4 |
| 8.6 | Waiting list & no-shows | Low | M | 8.4 |
| 9.1 | Discount coupons | Medium | M | 1.3 |
| 9.2 | Gift vouchers | Low | M | 7.4, Q11, Q12 |
| 9.3 | Loyalty rewards | Medium | M | 4.1 |
| 9.4 | Campaigns & review requests | Medium | S | — |
| 9.5 | Shareable price list | Low | S | — |
| 10.1 | Report comparison & export | Medium | M | 3.3 |
| 10.2 | Customer & demand insights | Medium | S | — |
| 10.3 | Targets & recurring expenses | Medium | M | 3.3 |
| 10.4 | Expense bill photos | Low | S | 8.2 |
| 10.5 | Product stock | Medium | L | 3.2, Q10 |
| 10.6 | Product sales | Medium | M | 10.5, 1.3 |
| 10.7 | Staff tracking | Medium | L | 3.2, Q10 |
| 10.8 | Profit per service | Low | M | 10.5 |
| 10.9 | Bridal bookings | Medium | L | 7.3, 8.4 |
| 11.1 | Search everything | Medium | M | — |
| 11.2 | Fingerprint unlock | Medium | S | 3.1 |
| 11.3 | Home screen widget | Low | M | 3.1 |
| 11.4 | Dark theme | Low | M | 5.1 |
| 11.5 | Another language | Low | L | 5.1 |

---

## Phase 6: Quick Wins — ⬜ TODO
Small features that save time on every bill or bring in money.

**Phase AI Prompt:** "Read README.md and docs/FEATURE_PLAN.md. Execute Phase 6 task by task (6.1 → 6.5) on branches per README Section 9. Skip tasks whose dependencies or decisions are open, and say which. Pause after each task for review, run verification commands, and update statuses in both files."

* **Task 6.1: UPI QR with the amount filled in** *(Depends on: 1.3)* — ⬜ TODO
  **Task Prompt:** "Complete Task 6.1 (subtasks 6.1.1–6.1.2) in docs/FEATURE_PLAN.md, following README Sections 9 and 10. Run the README Section 3 commands and update docs/FEATURE_PLAN.md."
  * [ ] ⬜ TODO 6.1.1: Add a UPI ID setting
    * *Prompt:* "Add the parlour's UPI ID to Settings with format checks. Keep the uploaded QR image as a fallback. Update 6.1.1 status."
  * [ ] ⬜ TODO 6.1.2: Show a QR code for the bill
    * *Prompt:* "Create a UPI payment link with payee, amount and bill reference, and show it as a QR code while billing and when receiving a payment. Get approval before adding a package. Make clear the app can't confirm payment; staff still record it. Update 6.1.2 status."

* **Task 6.2: Payment due reminders** *(Depends on: 1.2, 1.4)* — ⬜ TODO
  **Task Prompt:** "Complete Task 6.2 (subtasks 6.2.1–6.2.2) in docs/FEATURE_PLAN.md, following README Sections 9 and 10. Run the README Section 3 commands and update docs/FEATURE_PLAN.md."
  * [ ] ⬜ TODO 6.2.1: Create the message
    * *Prompt:* "Add an editable template with customer name, amount due, visit date and parlour name. Reuse the existing reminder template code. Update 6.2.1 status."
  * [ ] ⬜ TODO 6.2.2: Send from Pending Payments
    * *Prompt:* "Add a remind action per customer, combining all their unpaid bills. Preview before sharing, and record when they were last reminded. Update 6.2.2 status."

* **Task 6.3: Repeat last visit** *(Depends on: 1.2)* — ⬜ TODO
  **Task Prompt:** "Complete Task 6.3 (subtask 6.3.1) in docs/FEATURE_PLAN.md, following README Sections 9 and 10. Run the README Section 3 commands and update docs/FEATURE_PLAN.md."
  * [ ] ⬜ TODO 6.3.1: Fill a new bill from the last visit
    * *Prompt:* "Add 'Repeat last visit' to the customer profile and New Visit. Use current prices, skip inactive services with a message, and don't copy discounts, packages or payments. Add tests. Update 6.3.1 status."

* **Task 6.4: Birthday offers** — ⬜ TODO
  **Task Prompt:** "Complete Task 6.4 (subtasks 6.4.1–6.4.2) in docs/FEATURE_PLAN.md, following README Sections 9 and 10. Run the README Section 3 commands and update docs/FEATURE_PLAN.md."
  * [ ] ⬜ TODO 6.4.1: Create the birthday message
    * *Prompt:* "Add an editable template with an optional offer and expiry date. Update 6.4.1 status."
  * [ ] ⬜ TODO 6.4.2: Prompt on the home screen
    * *Prompt:* "Show today's and upcoming birthdays with a share action, and hide customers already greeted this year. Handle 29 February and birthdays around New Year. Update 6.4.2 status."

* **Task 6.5: Service-based reminders** *(Depends on: 3.2)* — ⬜ TODO
  **Task Prompt:** "Complete Task 6.5 (subtasks 6.5.1–6.5.3) in docs/FEATURE_PLAN.md, following README Sections 9 and 10. Run the README Section 3 commands and update docs/FEATURE_PLAN.md."
  * [ ] ⬜ TODO 6.5.1: Add a return time to services
    * *Prompt:* "Add an optional 'return after' number of days to services, with a migration, backup support and a field in the service form. Update 6.5.1 status."
  * [ ] ⬜ TODO 6.5.2: Find customers who are due
    * *Prompt:* "Find customers by the last date they had each service, falling back to the current general rule when none is set. Keep the recently contacted rule. Add tests. Update 6.5.2 status."
  * [ ] ⬜ TODO 6.5.3: Show who is due and for what
    * *Prompt:* "Update the Reminders screen and home screen to show the due service, and mention it in the message. Update 6.5.3 status."

---

## Phase 7: Billing & Payments — ⬜ TODO
More ways to take money, with accurate records of what is owed.

**Phase AI Prompt:** "Read README.md and docs/FEATURE_PLAN.md. Execute Phase 7 task by task (7.1 → 7.7) on branches per README Section 9. Skip tasks whose dependencies or decisions are open, and say which. Pause after each task for review, run verification commands, and update statuses in both files."

* **Task 7.1: Split payment & default method** *(Depends on: 1.4)* — ⬜ TODO
  **Task Prompt:** "Complete Task 7.1 (subtasks 7.1.1–7.1.2) in docs/FEATURE_PLAN.md, following README Sections 9 and 10. Run the README Section 3 commands and update docs/FEATURE_PLAN.md."
  * [ ] ⬜ TODO 7.1.1: Accept several payment methods on one bill
    * *Prompt:* "Let a new bill take, for example, part cash and part UPI, saved as separate payments in one transaction. Add tests. Update 7.1.1 status."
  * [ ] ⬜ TODO 7.1.2: Add a default payment method setting
    * *Prompt:* "The setting is already read in code but has no screen and isn't used. Add it to Settings and preselect it when billing. Update 7.1.2 status."

* **Task 7.2: Day-end cash closing** *(Depends on: 1.4, 3.3)* — ⬜ TODO
  **Task Prompt:** "Complete Task 7.2 (subtasks 7.2.1–7.2.3) in docs/FEATURE_PLAN.md, following README Sections 9 and 10. Run the README Section 3 commands and update docs/FEATURE_PLAN.md."
  * [ ] ⬜ TODO 7.2.1: Store daily closings
    * *Prompt:* "Add a table for opening cash, expected cash, counted cash, difference and note, with a migration and backup support. Expected cash is opening cash plus cash payments minus cash expenses. Update 7.2.1 status."
  * [ ] ⬜ TODO 7.2.2: Build the closing screen
    * *Prompt:* "Show the calculation, take the counted amount and require a note when it differs. Warn when a closed day's records change later. Update 7.2.2 status."
  * [ ] ⬜ TODO 7.2.3: Show closing history
    * *Prompt:* "List past closings with differences highlighted. Update 7.2.3 status."

* **Task 7.3: Advance payments** *(Depends on: 1.4, 3.3, Q11, Q12)* — ⬜ TODO
  **Task Prompt:** "Complete Task 7.3 (subtasks 7.3.1–7.3.3) in docs/FEATURE_PLAN.md, following README Sections 9 and 10. Run the README Section 3 commands and update docs/FEATURE_PLAN.md."
  * [ ] ⬜ TODO 7.3.1: Record an advance on an appointment
    * *Prompt:* "Store the amount, date and method, with a migration and backup support. Update 7.3.1 status."
  * [ ] ⬜ TODO 7.3.2: Use the advance on the final bill
    * *Prompt:* "Deduct it when the appointment becomes a visit, without counting the money twice. Add tests. Update 7.3.2 status."
  * [ ] ⬜ TODO 7.3.3: Handle cancelled appointments
    * *Prompt:* "Let the user refund or keep the advance, or move it to customer credit if Task 7.4 is done. Follow Q12. Update 7.3.3 status."

* **Task 7.4: Customer credit** *(Depends on: 1.4, 3.3, Q11, Q12)* — ⬜ TODO
  **Task Prompt:** "Complete Task 7.4 (subtasks 7.4.1–7.4.3) in docs/FEATURE_PLAN.md, following README Sections 9 and 10. Run the README Section 3 commands and update docs/FEATURE_PLAN.md."
  * [ ] ⬜ TODO 7.4.1: Store credit as a list of entries
    * *Prompt:* "Record every addition and use of credit, and calculate the balance from the entries. Include a migration, backup support and tests. Update 7.4.1 status."
  * [ ] ⬜ TODO 7.4.2: Use credit when billing
    * *Prompt:* "Allow overpayment to become credit and credit to pay a bill. Never let the balance go below zero. Update 7.4.2 status."
  * [ ] ⬜ TODO 7.4.3: Show credit on the profile
    * *Prompt:* "Show the balance and history on the customer profile. Update 7.4.3 status."

* **Task 7.5: Prepaid packages** *(Depends on: 7.4, Q11, Q12)* — ⬜ TODO
  **Task Prompt:** "Complete Task 7.5 (subtasks 7.5.1–7.5.4) in docs/FEATURE_PLAN.md, following README Sections 9 and 10. Run the README Section 3 commands and update docs/FEATURE_PLAN.md."
  * [ ] ⬜ TODO 7.5.1: Design and store prepaid packages
    * *Prompt:* "Propose a schema for sessions sold, used and remaining, price and expiry. Get approval, then add a migration and backup support. Keep existing single-visit packages working. Update 7.5.1 status."
  * [ ] ⬜ TODO 7.5.2: Sell a prepaid package
    * *Prompt:* "Record the sale and payment, including part payment. Update 7.5.2 status."
  * [ ] ⬜ TODO 7.5.3: Use sessions on a visit
    * *Prompt:* "Deduct a session when billing, block expired or used-up packages, and return the session if the visit is cancelled. Add tests. Update 7.5.3 status."
  * [ ] ⬜ TODO 7.5.4: Show remaining sessions
    * *Prompt:* "Show balances on the customer profile and list packages that expire soon. Update 7.5.4 status."

* **Task 7.6: Bill sharing & PDF receipts** *(Depends on: 1.3)* — ⬜ TODO
  **Task Prompt:** "Complete Task 7.6 (subtasks 7.6.1–7.6.2) in docs/FEATURE_PLAN.md, following README Sections 9 and 10. Run the README Section 3 commands and update docs/FEATURE_PLAN.md."
  * [ ] ⬜ TODO 7.6.1: Share a bill at any time
    * *Prompt:* "Add sharing to the visit detail screen. Review the unmerged branch copilot/generate-invoice-receipt for reusable work. Update 7.6.1 status."
  * [ ] ⬜ TODO 7.6.2: Create a PDF receipt
    * *Prompt:* "Propose a design, then build it with parlour details, bill lines, discount, payments and balance. Get approval before adding a package. Update 7.6.2 status."

* **Task 7.7: GST invoices** *(Depends on: 7.6, Q13)* — ⬜ TODO
  **Task Prompt:** "Complete Task 7.7 (subtasks 7.7.1–7.7.2) in docs/FEATURE_PLAN.md, following README Sections 9 and 10. Run the README Section 3 commands and update docs/FEATURE_PLAN.md."
  * [ ] ⬜ TODO 7.7.1: Confirm the invoice rules
    * *Prompt:* "List the required fields, rates and numbering, and have the owner's accountant confirm them before coding. Update 7.7.1 status."
  * [ ] ⬜ TODO 7.7.2: Add GST to bills and receipts
    * *Prompt:* "Add GST settings, tax lines and invoice numbers without changing old bills. Add tests. Update 7.7.2 status."

---

## Phase 8: Customers & Appointments — ⬜ TODO
Know customers better and run a fuller diary.

**Phase AI Prompt:** "Read README.md and docs/FEATURE_PLAN.md. Execute Phase 8 task by task (8.1 → 8.6) on branches per README Section 9. Skip tasks whose dependencies or decisions are open, and say which. Pause after each task for review, run verification commands, and update statuses in both files."

* **Task 8.1: Beauty notes & referrals** — ⬜ TODO
  **Task Prompt:** "Complete Task 8.1 (subtasks 8.1.1–8.1.2) in docs/FEATURE_PLAN.md, following README Sections 9 and 10. Run the README Section 3 commands and update docs/FEATURE_PLAN.md."
  * [ ] ⬜ TODO 8.1.1: Add beauty details to customers
    * *Prompt:* "Add allergies, skin type, hair colour formula and preferences, with a migration and backup support. Show allergies clearly when billing. Update 8.1.1 status."
  * [ ] ⬜ TODO 8.1.2: Track referrals
    * *Prompt:* "Record who referred a customer, prevent self-referral, and add a top referrers list. Update 8.1.2 status."

* **Task 8.2: Before & after photos** *(Depends on: 1.1, 3.1)* — ⬜ TODO
  **Task Prompt:** "Complete Task 8.2 (subtasks 8.2.1–8.2.3) in docs/FEATURE_PLAN.md, following README Sections 9 and 10. Run the README Section 3 commands and update docs/FEATURE_PLAN.md."
  * [ ] ⬜ TODO 8.2.1: Store photos with consent
    * *Prompt:* "Record the customer's consent first, keep photos in private app storage, and link them to a visit. Allow deletion. Update 8.2.1 status."
  * [ ] ⬜ TODO 8.2.2: Include photos in backups
    * *Prompt:* "Propose a backup format that holds files as well as data, and keep old JSON backups working. Update 8.2.2 status."
  * [ ] ⬜ TODO 8.2.3: Compare photos
    * *Prompt:* "Show before and after side by side on the customer profile. Update 8.2.3 status."

* **Task 8.3: Contacts & quick actions** *(Depends on: 4.2)* — ⬜ TODO
  **Task Prompt:** "Complete Task 8.3 (subtasks 8.3.1–8.3.2) in docs/FEATURE_PLAN.md, following README Sections 9 and 10. Run the README Section 3 commands and update docs/FEATURE_PLAN.md."
  * [ ] ⬜ TODO 8.3.1: Import from phone contacts
    * *Prompt:* "Let the user pick a contact to fill in the name and phone, and use the duplicate check. Avoid asking for full contacts access if possible. Get approval before adding a package. Update 8.3.1 status."
  * [ ] ⬜ TODO 8.3.2: Call or WhatsApp from the profile
    * *Prompt:* "Open the dialler or the customer's WhatsApp chat directly, with a clear message when there is no phone number or WhatsApp. Get approval before adding a package. Update 8.3.2 status."

* **Task 8.4: Calendar & service duration** *(Depends on: 3.2)* — ⬜ TODO
  **Task Prompt:** "Complete Task 8.4 (subtasks 8.4.1–8.4.3) in docs/FEATURE_PLAN.md, following README Sections 9 and 10. Run the README Section 3 commands and update docs/FEATURE_PLAN.md."
  * [ ] ⬜ TODO 8.4.1: Add durations and end times
    * *Prompt:* "Add an optional duration to services and calculate appointment end times. Include a migration and backup support. Update 8.4.1 status."
  * [ ] ⬜ TODO 8.4.2: Detect overlapping bookings
    * *Prompt:* "Warn when times overlap, not only when start times match. Follow the number of staff if Task 10.7 is done. Add tests. Update 8.4.2 status."
  * [ ] ⬜ TODO 8.4.3: Build day and week views
    * *Prompt:* "Show appointments on a calendar, with tap to open and tap an empty time to book. Get approval before adding a package. Update 8.4.3 status."

* **Task 8.5: Repeat bookings & confirmations** *(Depends on: 8.4)* — ⬜ TODO
  **Task Prompt:** "Complete Task 8.5 (subtasks 8.5.1–8.5.2) in docs/FEATURE_PLAN.md, following README Sections 9 and 10. Run the README Section 3 commands and update docs/FEATURE_PLAN.md."
  * [ ] ⬜ TODO 8.5.1: Create repeat bookings
    * *Prompt:* "Book every few weeks for a set number of times, warning about clashes. Let the user change one booking or all future ones. Update 8.5.1 status."
  * [ ] ⬜ TODO 8.5.2: Share a confirmation
    * *Prompt:* "Prepare an editable message with date, time and services after booking or rescheduling. Update 8.5.2 status."

* **Task 8.6: Waiting list & no-shows** *(Depends on: 8.4)* — ⬜ TODO
  **Task Prompt:** "Complete Task 8.6 (subtasks 8.6.1–8.6.2) in docs/FEATURE_PLAN.md, following README Sections 9 and 10. Run the README Section 3 commands and update docs/FEATURE_PLAN.md."
  * [ ] ⬜ TODO 8.6.1: Add a waiting list
    * *Prompt:* "Record the customer, services and preferred dates, with a migration and backup support. Suggest matches when an appointment is cancelled. Update 8.6.1 status."
  * [ ] ⬜ TODO 8.6.2: Show no-show history
    * *Prompt:* "Show how many appointments the customer missed on their profile and when booking. Update 8.6.2 status."

---

## Phase 9: Marketing & Loyalty — ⬜ TODO
Bring customers back and win new ones.

**Phase AI Prompt:** "Read README.md and docs/FEATURE_PLAN.md. Execute Phase 9 task by task (9.1 → 9.5) on branches per README Section 9. Skip tasks whose dependencies or decisions are open, and say which. Pause after each task for review, run verification commands, and update statuses in both files."

* **Task 9.1: Discount coupons** *(Depends on: 1.3)* — ⬜ TODO
  **Task Prompt:** "Complete Task 9.1 (subtasks 9.1.1–9.1.2) in docs/FEATURE_PLAN.md, following README Sections 9 and 10. Run the README Section 3 commands and update docs/FEATURE_PLAN.md."
  * [ ] ⬜ TODO 9.1.1: Create coupons
    * *Prompt:* "Add code, discount, dates, minimum bill and usage limit, with a migration and backup support. Update 9.1.1 status."
  * [ ] ⬜ TODO 9.1.2: Use coupons when billing
    * *Prompt:* "Check the rules when applying and again when saving, and store the coupon details on the bill. Add tests. Update 9.1.2 status."

* **Task 9.2: Gift vouchers** *(Depends on: 7.4, Q11, Q12)* — ⬜ TODO
  **Task Prompt:** "Complete Task 9.2 (subtasks 9.2.1–9.2.2) in docs/FEATURE_PLAN.md, following README Sections 9 and 10. Run the README Section 3 commands and update docs/FEATURE_PLAN.md."
  * [ ] ⬜ TODO 9.2.1: Sell vouchers
    * *Prompt:* "Create a unique code with value, buyer and expiry, and record the payment. Include a migration and backup support. Update 9.2.1 status."
  * [ ] ⬜ TODO 9.2.2: Redeem vouchers
    * *Prompt:* "Allow full or part use on a bill, and block expired or used-up vouchers. Add tests. Update 9.2.2 status."

* **Task 9.3: Loyalty rewards** *(Depends on: 4.1)* — ⬜ TODO
  **Task Prompt:** "Complete Task 9.3 (subtasks 9.3.1–9.3.2) in docs/FEATURE_PLAN.md, following README Sections 9 and 10. Run the README Section 3 commands and update docs/FEATURE_PLAN.md."
  * [ ] ⬜ TODO 9.3.1: Agree the reward rule
    * *Prompt:* "Propose points or a visit card, such as every 10th visit discounted, and get approval before coding. Update 9.3.1 status."
  * [ ] ⬜ TODO 9.3.2: Earn and use rewards
    * *Prompt:* "Calculate rewards from entries, use them on bills, and reverse them when a visit is cancelled. Include a migration, backup support and tests. Update 9.3.2 status."

* **Task 9.4: Campaigns & review requests** — ⬜ TODO
  **Task Prompt:** "Complete Task 9.4 (subtasks 9.4.1–9.4.2) in docs/FEATURE_PLAN.md, following README Sections 9 and 10. Run the README Section 3 commands and update docs/FEATURE_PLAN.md."
  * [ ] ⬜ TODO 9.4.1: Add festival messages
    * *Prompt:* "Add editable templates, such as Diwali, Karva Chauth and wedding season, sent one customer at a time through the existing preview. Update 9.4.1 status."
  * [ ] ⬜ TODO 9.4.2: Ask for a Google review
    * *Prompt:* "Add a review link setting and a share action after a visit. Ask each customer only once. Update 9.4.2 status."

* **Task 9.5: Shareable price list** — ⬜ TODO
  **Task Prompt:** "Complete Task 9.5 (subtask 9.5.1) in docs/FEATURE_PLAN.md, following README Sections 9 and 10. Run the README Section 3 commands and update docs/FEATURE_PLAN.md."
  * [ ] ⬜ TODO 9.5.1: Create the price list
    * *Prompt:* "Build an image or PDF of active services by category, with parlour details, and let the user choose categories. Get approval before adding a package. Update 9.5.1 status."

---

## Phase 10: Business & Reports — ⬜ TODO
Understand and grow the business.

**Phase AI Prompt:** "Read README.md and docs/FEATURE_PLAN.md. Execute Phase 10 task by task (10.1 → 10.9) on branches per README Section 9. Skip tasks whose dependencies or decisions are open, and say which. Pause after each task for review, run verification commands, and update statuses in both files."

* **Task 10.1: Report comparison & export** *(Depends on: 3.3)* — ⬜ TODO
  **Task Prompt:** "Complete Task 10.1 (subtasks 10.1.1–10.1.2) in docs/FEATURE_PLAN.md, following README Sections 9 and 10. Run the README Section 3 commands and update docs/FEATURE_PLAN.md."
  * [ ] ⬜ TODO 10.1.1: Compare periods
    * *Prompt:* "Show this period against the previous one for sales, collected money and expenses. Handle a previous value of zero. Update 10.1.1 status."
  * [ ] ⬜ TODO 10.1.2: Export reports to Excel
    * *Prompt:* "Export the selected report and period using the excel package that is already installed. Update 10.1.2 status."

* **Task 10.2: Customer & demand insights** — ⬜ TODO
  **Task Prompt:** "Complete Task 10.2 (subtasks 10.2.1–10.2.2) in docs/FEATURE_PLAN.md, following README Sections 9 and 10. Run the README Section 3 commands and update docs/FEATURE_PLAN.md."
  * [ ] ⬜ TODO 10.2.1: Show busiest days and hours
    * *Prompt:* "Use appointment start times for hours, because visit times record when a bill was entered. Show visits by day of the week. Update 10.2.1 status."
  * [ ] ⬜ TODO 10.2.2: List lost regular customers
    * *Prompt:* "Find customers with a regular visiting pattern who have stopped coming, and link to reminders. Add tests. Update 10.2.2 status."

* **Task 10.3: Targets & recurring expenses** *(Depends on: 3.3)* — ⬜ TODO
  **Task Prompt:** "Complete Task 10.3 (subtasks 10.3.1–10.3.2) in docs/FEATURE_PLAN.md, following README Sections 9 and 10. Run the README Section 3 commands and update docs/FEATURE_PLAN.md."
  * [ ] ⬜ TODO 10.3.1: Add monthly targets
    * *Prompt:* "Set a monthly sales target and show progress on the home screen. Update 10.3.1 status."
  * [ ] ⬜ TODO 10.3.2: Add recurring expenses
    * *Prompt:* "Store repeating expenses such as rent, and ask before adding each one so nothing is entered twice. Include a migration and backup support. Update 10.3.2 status."

* **Task 10.4: Expense bill photos** *(Depends on: 8.2)* — ⬜ TODO
  **Task Prompt:** "Complete Task 10.4 (subtask 10.4.1) in docs/FEATURE_PLAN.md, following README Sections 9 and 10. Run the README Section 3 commands and update docs/FEATURE_PLAN.md."
  * [ ] ⬜ TODO 10.4.1: Attach photos to expenses
    * *Prompt:* "Reuse the photo storage and backup from Task 8.2, and allow viewing and deletion. Update 10.4.1 status."

* **Task 10.5: Product stock** *(Depends on: 3.2, Q10)* — ⬜ TODO
  **Task Prompt:** "Complete Task 10.5 (subtasks 10.5.1–10.5.3) in docs/FEATURE_PLAN.md, following README Sections 9 and 10. Run the README Section 3 commands and update docs/FEATURE_PLAN.md."
  * [ ] ⬜ TODO 10.5.1: Store products and stock changes
    * *Prompt:* "Add products with cost, price and low-stock level, and record every stock change. Include a migration, backup support and tests. Update 10.5.1 status."
  * [ ] ⬜ TODO 10.5.2: Build product screens
    * *Prompt:* "Add the product list, form, stock adjustment with a reason, and history. Update 10.5.2 status."
  * [ ] ⬜ TODO 10.5.3: Warn about low stock
    * *Prompt:* "Show low-stock products on the home screen. Update 10.5.3 status."

* **Task 10.6: Product sales** *(Depends on: 10.5, 1.3)* — ⬜ TODO
  **Task Prompt:** "Complete Task 10.6 (subtasks 10.6.1–10.6.2) in docs/FEATURE_PLAN.md, following README Sections 9 and 10. Run the README Section 3 commands and update docs/FEATURE_PLAN.md."
  * [ ] ⬜ TODO 10.6.1: Sell products on a bill
    * *Prompt:* "Add product lines to a visit, reduce stock in the same transaction, and return stock when a line is removed or the visit is cancelled. Add tests. Update 10.6.1 status."
  * [ ] ⬜ TODO 10.6.2: Report product sales
    * *Prompt:* "Show product sales separately from services. Update 10.6.2 status."

* **Task 10.7: Staff tracking** *(Depends on: 3.2, Q10)* — ⬜ TODO
  **Task Prompt:** "Complete Task 10.7 (subtasks 10.7.1–10.7.3) in docs/FEATURE_PLAN.md, following README Sections 9 and 10. Run the README Section 3 commands and update docs/FEATURE_PLAN.md."
  * [ ] ⬜ TODO 10.7.1: Store staff and who did each service
    * *Prompt:* "Add staff with an active flag, and link them to bill lines and appointments. Include a migration and backup support. Update 10.7.1 status."
  * [ ] ⬜ TODO 10.7.2: Assign staff when booking and billing
    * *Prompt:* "Let the user choose staff per service. Keep it optional so existing records still work. Update 10.7.2 status."
  * [ ] ⬜ TODO 10.7.3: Report by staff member
    * *Prompt:* "Show services and sales per person, with optional commission. Update 10.7.3 status."

* **Task 10.8: Profit per service** *(Depends on: 10.5)* — ⬜ TODO
  **Task Prompt:** "Complete Task 10.8 (subtasks 10.8.1–10.8.2) in docs/FEATURE_PLAN.md, following README Sections 9 and 10. Run the README Section 3 commands and update docs/FEATURE_PLAN.md."
  * [ ] ⬜ TODO 10.8.1: Record product cost per service
    * *Prompt:* "Set which products and amounts a service uses, and store the cost on each bill line. Update 10.8.1 status."
  * [ ] ⬜ TODO 10.8.2: Report service profit
    * *Prompt:* "Show sales minus product cost, and label clearly that rent, salaries and other expenses aren't included. Update 10.8.2 status."

* **Task 10.9: Bridal bookings** *(Depends on: 7.3, 8.4)* — ⬜ TODO
  **Task Prompt:** "Complete Task 10.9 (subtasks 10.9.1–10.9.3) in docs/FEATURE_PLAN.md, following README Sections 9 and 10. Run the README Section 3 commands and update docs/FEATURE_PLAN.md."
  * [ ] ⬜ TODO 10.9.1: Design and store bridal bookings
    * *Prompt:* "Propose a schema for one booking with several event dates, services and payments. Get approval, then add a migration and backup support. Update 10.9.1 status."
  * [ ] ⬜ TODO 10.9.2: Build the booking screens
    * *Prompt:* "Show events, agreed price, payments received and balance, with events in the calendar. Update 10.9.2 status."
  * [ ] ⬜ TODO 10.9.3: Create bills from a booking
    * *Prompt:* "Turn events into visits without counting advances twice. Add tests. Update 10.9.3 status."

---

## Phase 11: App Experience — ⬜ TODO
Make the app faster and nicer to use.

**Phase AI Prompt:** "Read README.md and docs/FEATURE_PLAN.md. Execute Phase 11 task by task (11.1 → 11.5) on branches per README Section 9. Skip tasks whose dependencies or decisions are open, and say which. Pause after each task for review, run verification commands, and update statuses in both files."

* **Task 11.1: Search everything** — ⬜ TODO
  **Task Prompt:** "Complete Task 11.1 (subtask 11.1.1) in docs/FEATURE_PLAN.md, following README Sections 9 and 10. Run the README Section 3 commands and update docs/FEATURE_PLAN.md."
  * [ ] ⬜ TODO 11.1.1: Build one search screen
    * *Prompt:* "Search customers, bills and services with grouped results, and keep it fast with a large history. Update 11.1.1 status."

* **Task 11.2: Fingerprint unlock** *(Depends on: 3.1)* — ⬜ TODO
  **Task Prompt:** "Complete Task 11.2 (subtask 11.2.1) in docs/FEATURE_PLAN.md, following README Sections 9 and 10. Run the README Section 3 commands and update docs/FEATURE_PLAN.md."
  * [ ] ⬜ TODO 11.2.1: Unlock with fingerprint
    * *Prompt:* "Offer it only when a PIN is set, and always allow the PIN instead. Get approval before adding a package. Update 11.2.1 status."

* **Task 11.3: Home screen widget** *(Depends on: 3.1)* — ⬜ TODO
  **Task Prompt:** "Complete Task 11.3 (subtask 11.3.1) in docs/FEATURE_PLAN.md, following README Sections 9 and 10. Run the README Section 3 commands and update docs/FEATURE_PLAN.md."
  * [ ] ⬜ TODO 11.3.1: Show today's appointments
    * *Prompt:* "Build an Android widget that updates when appointments change. Hide customer names by default for privacy. Get approval before adding a package. Update 11.3.1 status."

* **Task 11.4: Dark theme** *(Depends on: 5.1)* — ⬜ TODO
  **Task Prompt:** "Complete Task 11.4 (subtask 11.4.1) in docs/FEATURE_PLAN.md, following README Sections 9 and 10. Run the README Section 3 commands and update docs/FEATURE_PLAN.md."
  * [ ] ⬜ TODO 11.4.1: Finish and switch on the dark theme
    * *Prompt:* "Replace fixed colours with theme colours, then add a light, dark or system setting. Check every screen. Update 11.4.1 status."

* **Task 11.5: Another language** *(Depends on: 5.1)* — ⬜ TODO
  **Task Prompt:** "Complete Task 11.5 (subtasks 11.5.1–11.5.2) in docs/FEATURE_PLAN.md, following README Sections 9 and 10. Run the README Section 3 commands and update docs/FEATURE_PLAN.md."
  * [ ] ⬜ TODO 11.5.1: Move text into translation files
    * *Prompt:* "Move all screen text and message templates without changing the English wording. Update 11.5.1 status."
  * [ ] ⬜ TODO 11.5.2: Add the agreed language
    * *Prompt:* "Ask which language, add translations for the owner to review, and add a language setting. Update 11.5.2 status."

---

## Deferred

The app is offline only for now, so these are not planned. Don't start them unless that decision changes.

* **Google Drive backup:** automatic backups to the user's own Drive
* **Use on several phones:** shared data through a server and logins
