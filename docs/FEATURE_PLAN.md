# Feature Plan

New features planned for after the bug fixes, using the same format and rules as the [README](../README.md). Finished tasks are marked ✅ DONE.

**When to start:** after the first release (Task 5.2). Phase 6 can start sooner, once Phase 1 and each task's dependencies are done.

**Suggested order:** Phases 12, 13 and 14 come right after the first release, because they make the app sellable. Do Tasks 14.1 and 14.2 before Task 12.2, so each screen is restyled only once. Finish Phase 14 before publishing on Google Play. Then Phase 6, followed by Phases 7–11 based on what parlours ask for. Phase numbers show when a phase was added, not its priority.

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
| 11.4 | Dark theme | Low | M | 12.2 |
| 11.5 | Another language | Low | L | 5.1 |
| 12.1 | Brand settings foundation | High | M | 1.1 |
| 12.2 | Changeable theme | High | L | 12.1, 14.2 |
| 12.3 | Branding screen | High | M | 12.2 |
| 12.4 | Branded messages & documents | Medium | S | 12.1 |
| 12.5 | Currency & regional settings | Medium | M | 1.3, Q18 |
| 12.6 | Turn features on or off | Medium | M | 5.1 |
| 12.7 | Neutral app name & icon | High | S | 12.1, Q17 |
| 12.8 | Admin-issued licences | High | L | 12.1, Q15 |
| 12.9 | Ready to sell | High | L | 2.2, 12.3, 12.7, 12.8, 14.9, Q19 |
| 12.10 | Each parlour's own logo | High | M | 12.3, 12.7 |
| 13.1 | First-run flow | High | M | 12.1 |
| 13.2 | Setup steps | High | L | 13.1, 12.3 |
| 13.3 | Starter service catalogue | High | M | 13.1 |
| 13.4 | Import existing records | Medium | M | 4.2, 13.1 |
| 13.5 | Guided first use | Medium | M | 13.2 |
| 13.6 | Seller setup file | Low | M | 12.3, 13.3 |
| 14.1 | Design direction | High | M | Q20 |
| 14.2 | Design system | High | L | 5.1, 14.1 |
| 14.3 | Navigation & home | High | M | 14.2 |
| 14.4 | Faster billing | High | L | 1.2, 1.3, 14.2 |
| 14.5 | Redesign the other screens | High | L | 14.2 |
| 14.6 | Feedback & motion | Medium | M | 4.3, 14.2 |
| 14.7 | Readability & screen sizes | High | M | 12.2, 14.2 |
| 14.8 | Wording & icons | Medium | S | 14.2 |
| 14.9 | Test with real users | High | M | 14.4, 14.5, 14.7 |
| 15.1 | Open the customer's WhatsApp chat | High | S | 8.3 |
| 15.2 | Earlier home page, with the last 5 visits | High | M | 14.3 |
| 15.3 | Customer groups | High | M | — |
| 15.4 | Choose WhatsApp or WhatsApp Business | High | S | 15.1 |
| 17.1 | Groups in customer search, and contacts when editing | High | S | 15.3 |
| 17.2 | Links with a bill | High | M | 15.1 |
| 17.3 | Save a bill's price for the customer | High | S | 16.5 |
| 17.4 | Always share the PDF of a bill | High | S | 17.2 |
| 17.5 | Send the message after the PDF | High | S | 17.4 |
| 17.6 | PDF at once, and a warmer message | High | S | 17.5 |
| 17.7 | Choose first, then PDF and message | High | S | 17.6 |

---

## Phase 6: Quick Wins — ✅ DONE
Small features that save time on every bill or bring in money.

**Phase AI Prompt:** "Read README.md and docs/FEATURE_PLAN.md. Execute Phase 6 task by task (6.1 → 6.5) on branches per README Section 9. Skip tasks whose dependencies or decisions are open, and say which. Pause after each task for review, run verification commands, and update statuses in both files."

* **Task 6.1: UPI QR with the amount filled in** *(Depends on: 1.3)* — ✅ DONE
  **Task Prompt:** "Complete Task 6.1 (subtasks 6.1.1–6.1.2) in docs/FEATURE_PLAN.md, following README Sections 9 and 10. Run the README Section 3 commands and update docs/FEATURE_PLAN.md."
  * [x] ✅ DONE 6.1.1: Add a UPI ID setting
    * *Prompt:* "Add the parlour's UPI ID to Settings with format checks. Keep the uploaded QR image as a fallback. Update 6.1.1 status."
  * [x] ✅ DONE 6.1.2: Show a QR code for the bill
    * *Prompt:* "Create a UPI payment link with payee, amount and bill reference, and show it as a QR code while billing and when receiving a payment. Get approval before adding a package. Make clear the app can't confirm payment; staff still record it. Update 6.1.2 status."

* **Task 6.2: Payment due reminders** *(Depends on: 1.2, 1.4)* — ✅ DONE
  **Task Prompt:** "Complete Task 6.2 (subtasks 6.2.1–6.2.2) in docs/FEATURE_PLAN.md, following README Sections 9 and 10. Run the README Section 3 commands and update docs/FEATURE_PLAN.md."
  * [x] ✅ DONE 6.2.1: Create the message
    * *Prompt:* "Add an editable template with customer name, amount due, visit date and parlour name. Reuse the existing reminder template code. Update 6.2.1 status."
  * [x] ✅ DONE 6.2.2: Send from Pending Payments
    * *Prompt:* "Add a remind action per customer, combining all their unpaid bills. Preview before sharing, and record when they were last reminded. Update 6.2.2 status."

* **Task 6.3: Repeat last visit** *(Depends on: 1.2)* — ✅ DONE
  **Task Prompt:** "Complete Task 6.3 (subtask 6.3.1) in docs/FEATURE_PLAN.md, following README Sections 9 and 10. Run the README Section 3 commands and update docs/FEATURE_PLAN.md."
  * [x] ✅ DONE 6.3.1: Fill a new bill from the last visit
    * *Prompt:* "Add 'Repeat last visit' to the customer profile and New Visit. Use current prices, skip inactive services with a message, and don't copy discounts, packages or payments. Add tests. Update 6.3.1 status."

* **Task 6.4: Birthday offers** — ✅ DONE
  **Task Prompt:** "Complete Task 6.4 (subtasks 6.4.1–6.4.2) in docs/FEATURE_PLAN.md, following README Sections 9 and 10. Run the README Section 3 commands and update docs/FEATURE_PLAN.md."
  * [x] ✅ DONE 6.4.1: Create the birthday message
    * *Prompt:* "Add an editable template with an optional offer and expiry date. Update 6.4.1 status."
  * [x] ✅ DONE 6.4.2: Prompt on the home screen
    * *Prompt:* "Show today's and upcoming birthdays with a share action, and hide customers already greeted this year. Handle 29 February and birthdays around New Year. Update 6.4.2 status."

* **Task 6.5: Service-based reminders** *(Depends on: 3.2)* — ✅ DONE
  **Task Prompt:** "Complete Task 6.5 (subtasks 6.5.1–6.5.3) in docs/FEATURE_PLAN.md, following README Sections 9 and 10. Run the README Section 3 commands and update docs/FEATURE_PLAN.md."
  * [x] ✅ DONE 6.5.1: Add a return time to services
    * *Prompt:* "Add an optional 'return after' number of days to services, with a migration, backup support and a field in the service form. Update 6.5.1 status."
  * [x] ✅ DONE 6.5.2: Find customers who are due
    * *Prompt:* "Find customers by the last date they had each service, falling back to the current general rule when none is set. Keep the recently contacted rule. Add tests. Update 6.5.2 status."
  * [x] ✅ DONE 6.5.3: Show who is due and for what
    * *Prompt:* "Update the Reminders screen and home screen to show the due service, and mention it in the message. Update 6.5.3 status."

---

## Phase 7: Billing & Payments — 🔄 IN PROGRESS
More ways to take money, with accurate records of what is owed.

**Phase AI Prompt:** "Read README.md and docs/FEATURE_PLAN.md. Execute Phase 7 task by task (7.1 → 7.7) on branches per README Section 9. Skip tasks whose dependencies or decisions are open, and say which. Pause after each task for review, run verification commands, and update statuses in both files."

* **Task 7.1: Split payment & default method** *(Depends on: 1.4)* — ✅ DONE
  **Task Prompt:** "Complete Task 7.1 (subtasks 7.1.1–7.1.2) in docs/FEATURE_PLAN.md, following README Sections 9 and 10. Run the README Section 3 commands and update docs/FEATURE_PLAN.md."
  * [x] ✅ DONE 7.1.1: Accept several payment methods on one bill
    * *Prompt:* "Let a new bill take, for example, part cash and part UPI, saved as separate payments in one transaction. Add tests. Update 7.1.1 status."
  * [x] ✅ DONE 7.1.2: Add a default payment method setting
    * *Prompt:* "The setting is already read in code but has no screen and isn't used. Add it to Settings and preselect it when billing. Update 7.1.2 status."

* **Task 7.2: Day-end cash closing** *(Depends on: 1.4, 3.3)* — ✅ DONE
  **Task Prompt:** "Complete Task 7.2 (subtasks 7.2.1–7.2.3) in docs/FEATURE_PLAN.md, following README Sections 9 and 10. Run the README Section 3 commands and update docs/FEATURE_PLAN.md."
  * [x] ✅ DONE 7.2.1: Store daily closings
    * *Prompt:* "Add a table for opening cash, expected cash, counted cash, difference and note, with a migration and backup support. Expected cash is opening cash plus cash payments minus cash expenses. Update 7.2.1 status."
  * [x] ✅ DONE 7.2.2: Build the closing screen
    * *Prompt:* "Show the calculation, take the counted amount and require a note when it differs. Warn when a closed day's records change later. Update 7.2.2 status."
  * [x] ✅ DONE 7.2.3: Show closing history
    * *Prompt:* "List past closings with differences highlighted. Update 7.2.3 status."

* **Task 7.3: Advance payments** *(Depends on: 1.4, 3.3, Q11, Q12)* — ✅ DONE
  **Task Prompt:** "Complete Task 7.3 (subtasks 7.3.1–7.3.3) in docs/FEATURE_PLAN.md, following README Sections 9 and 10. Run the README Section 3 commands and update docs/FEATURE_PLAN.md."
  * [x] ✅ DONE 7.3.1: Record an advance on an appointment
    * *Prompt:* "Store the amount, date and method, with a migration and backup support. Update 7.3.1 status."
  * [x] ✅ DONE 7.3.2: Use the advance on the final bill
    * *Prompt:* "Deduct it when the appointment becomes a visit, without counting the money twice. Add tests. Update 7.3.2 status."
  * [x] ✅ DONE 7.3.3: Handle cancelled appointments
    * *Prompt:* "Let the user refund or keep the advance, or move it to customer credit if Task 7.4 is done. Follow Q12. Update 7.3.3 status."

* **Task 7.4: Customer credit** *(Depends on: 1.4, 3.3, Q11, Q12)* — ✅ DONE
  **Task Prompt:** "Complete Task 7.4 (subtasks 7.4.1–7.4.3) in docs/FEATURE_PLAN.md, following README Sections 9 and 10. Run the README Section 3 commands and update docs/FEATURE_PLAN.md."
  * [x] ✅ DONE 7.4.1: Store credit as a list of entries
    * *Prompt:* "Record every addition and use of credit, and calculate the balance from the entries. Include a migration, backup support and tests. Update 7.4.1 status."
  * [x] ✅ DONE 7.4.2: Use credit when billing
    * *Prompt:* "Allow overpayment to become credit and credit to pay a bill. Never let the balance go below zero. Update 7.4.2 status."
  * [x] ✅ DONE 7.4.3: Show credit on the profile
    * *Prompt:* "Show the balance and history on the customer profile. Update 7.4.3 status."

* **Task 7.5: Prepaid packages** *(Depends on: 7.4, Q11, Q12)* — ✅ DONE
  **Task Prompt:** "Complete Task 7.5 (subtasks 7.5.1–7.5.4) in docs/FEATURE_PLAN.md, following README Sections 9 and 10. Run the README Section 3 commands and update docs/FEATURE_PLAN.md."
  * [x] ✅ DONE 7.5.1: Design and store prepaid packages
    * *Prompt:* "Propose a schema for sessions sold, used and remaining, price and expiry. Get approval, then add a migration and backup support. Keep existing single-visit packages working. Update 7.5.1 status."
  * [x] ✅ DONE 7.5.2: Sell a prepaid package
    * *Prompt:* "Record the sale and payment, including part payment. Update 7.5.2 status."
  * [x] ✅ DONE 7.5.3: Use sessions on a visit
    * *Prompt:* "Deduct a session when billing, block expired or used-up packages, and return the session if the visit is cancelled. Add tests. Update 7.5.3 status."
  * [x] ✅ DONE 7.5.4: Show remaining sessions
    * *Prompt:* "Show balances on the customer profile and list packages that expire soon. Update 7.5.4 status."

* **Task 7.6: Bill sharing & PDF receipts** *(Depends on: 1.3)* — ✅ DONE
  **Task Prompt:** "Complete Task 7.6 (subtasks 7.6.1–7.6.2) in docs/FEATURE_PLAN.md, following README Sections 9 and 10. Run the README Section 3 commands and update docs/FEATURE_PLAN.md."
  * [x] ✅ DONE 7.6.1: Share a bill at any time
    * *Prompt:* "Add sharing to the visit detail screen. Review the unmerged branch copilot/generate-invoice-receipt for reusable work. Update 7.6.1 status."
  * [x] ✅ DONE 7.6.2: Create a PDF receipt
    * *Prompt:* "Propose a design, then build it with parlour details, bill lines, discount, payments and balance. Get approval before adding a package. Update 7.6.2 status."

* **Task 7.7: GST invoices** *(Depends on: 7.6, Q13)* — 🔄 IN PROGRESS
  **Task Prompt:** "Complete Task 7.7 (subtasks 7.7.1–7.7.2) in docs/FEATURE_PLAN.md, following README Sections 9 and 10. Run the README Section 3 commands and update docs/FEATURE_PLAN.md."
  * [ ] 🔄 IN PROGRESS 7.7.1: Confirm the invoice rules — listed in [GST.md](GST.md), waiting for the accountant. GST is off until then
    * *Prompt:* "List the required fields, rates and numbering, and have the owner's accountant confirm them before coding. Update 7.7.1 status."
  * [x] ✅ DONE 7.7.2: Add GST to bills and receipts
    * *Prompt:* "Add GST settings, tax lines and invoice numbers without changing old bills. Add tests. Update 7.7.2 status."

---

## Phase 8: Customers & Appointments — ✅ DONE
Know customers better and run a fuller diary.

**Phase AI Prompt:** "Read README.md and docs/FEATURE_PLAN.md. Execute Phase 8 task by task (8.1 → 8.6) on branches per README Section 9. Skip tasks whose dependencies or decisions are open, and say which. Pause after each task for review, run verification commands, and update statuses in both files."

* **Task 8.1: Beauty notes & referrals** — ✅ DONE
  **Task Prompt:** "Complete Task 8.1 (subtasks 8.1.1–8.1.2) in docs/FEATURE_PLAN.md, following README Sections 9 and 10. Run the README Section 3 commands and update docs/FEATURE_PLAN.md."
  * [x] ✅ DONE 8.1.1: Add beauty details to customers
    * *Prompt:* "Add allergies, skin type, hair colour formula and preferences, with a migration and backup support. Show allergies clearly when billing. Update 8.1.1 status."
  * [x] ✅ DONE 8.1.2: Track referrals
    * *Prompt:* "Record who referred a customer, prevent self-referral, and add a top referrers list. Update 8.1.2 status."

* **Task 8.2: Before & after photos** *(Depends on: 1.1, 3.1)* — ✅ DONE
  **Task Prompt:** "Complete Task 8.2 (subtasks 8.2.1–8.2.3) in docs/FEATURE_PLAN.md, following README Sections 9 and 10. Run the README Section 3 commands and update docs/FEATURE_PLAN.md."
  * [x] ✅ DONE 8.2.1: Store photos with consent
    * *Prompt:* "Record the customer's consent first, keep photos in private app storage, and link them to a visit. Allow deletion. Update 8.2.1 status."
  * [x] ✅ DONE 8.2.2: Include photos in backups
    * *Prompt:* "Propose a backup format that holds files as well as data, and keep old JSON backups working. Update 8.2.2 status."
  * [x] ✅ DONE 8.2.3: Compare photos
    * *Prompt:* "Show before and after side by side on the customer profile. Update 8.2.3 status."

* **Task 8.3: Contacts & quick actions** *(Depends on: 4.2)* — ✅ DONE
  **Task Prompt:** "Complete Task 8.3 (subtasks 8.3.1–8.3.2) in docs/FEATURE_PLAN.md, following README Sections 9 and 10. Run the README Section 3 commands and update docs/FEATURE_PLAN.md."
  * [x] ✅ DONE 8.3.1: Import from phone contacts
    * *Prompt:* "Let the user pick a contact to fill in the name and phone, and use the duplicate check. Avoid asking for full contacts access if possible. Get approval before adding a package. Update 8.3.1 status."
  * [x] ✅ DONE 8.3.2: Call or WhatsApp from the profile
    * *Prompt:* "Open the dialler or the customer's WhatsApp chat directly, with a clear message when there is no phone number or WhatsApp. Get approval before adding a package. Update 8.3.2 status."

* **Task 8.4: Calendar & service duration** *(Depends on: 3.2)* — ✅ DONE
  **Task Prompt:** "Complete Task 8.4 (subtasks 8.4.1–8.4.3) in docs/FEATURE_PLAN.md, following README Sections 9 and 10. Run the README Section 3 commands and update docs/FEATURE_PLAN.md."
  * [x] ✅ DONE 8.4.1: Add durations and end times
    * *Prompt:* "Add an optional duration to services and calculate appointment end times. Include a migration and backup support. Update 8.4.1 status."
  * [x] ✅ DONE 8.4.2: Detect overlapping bookings
    * *Prompt:* "Warn when times overlap, not only when start times match. Follow the number of staff if Task 10.7 is done. Add tests. Update 8.4.2 status."
  * [x] ✅ DONE 8.4.3: Build day and week views
    * *Prompt:* "Show appointments on a calendar, with tap to open and tap an empty time to book. Get approval before adding a package. Update 8.4.3 status."

* **Task 8.5: Repeat bookings & confirmations** *(Depends on: 8.4)* — ✅ DONE
  **Task Prompt:** "Complete Task 8.5 (subtasks 8.5.1–8.5.2) in docs/FEATURE_PLAN.md, following README Sections 9 and 10. Run the README Section 3 commands and update docs/FEATURE_PLAN.md."
  * [x] ✅ DONE 8.5.1: Create repeat bookings
    * *Prompt:* "Book every few weeks for a set number of times, warning about clashes. Let the user change one booking or all future ones. Update 8.5.1 status."
  * [x] ✅ DONE 8.5.2: Share a confirmation
    * *Prompt:* "Prepare an editable message with date, time and services after booking or rescheduling. Update 8.5.2 status."

* **Task 8.6: Waiting list & no-shows** *(Depends on: 8.4)* — ✅ DONE
  **Task Prompt:** "Complete Task 8.6 (subtasks 8.6.1–8.6.2) in docs/FEATURE_PLAN.md, following README Sections 9 and 10. Run the README Section 3 commands and update docs/FEATURE_PLAN.md."
  * [x] ✅ DONE 8.6.1: Add a waiting list
    * *Prompt:* "Record the customer, services and preferred dates, with a migration and backup support. Suggest matches when an appointment is cancelled. Update 8.6.1 status."
  * [x] ✅ DONE 8.6.2: Show no-show history
    * *Prompt:* "Show how many appointments the customer missed on their profile and when booking. Update 8.6.2 status."

---

## Phase 9: Marketing & Loyalty — ✅ DONE
Bring customers back and win new ones.

**Phase AI Prompt:** "Read README.md and docs/FEATURE_PLAN.md. Execute Phase 9 task by task (9.1 → 9.5) on branches per README Section 9. Skip tasks whose dependencies or decisions are open, and say which. Pause after each task for review, run verification commands, and update statuses in both files."

* **Task 9.1: Discount coupons** *(Depends on: 1.3)* — ✅ DONE
  **Task Prompt:** "Complete Task 9.1 (subtasks 9.1.1–9.1.2) in docs/FEATURE_PLAN.md, following README Sections 9 and 10. Run the README Section 3 commands and update docs/FEATURE_PLAN.md."
  * [x] ✅ DONE 9.1.1: Create coupons
    * *Prompt:* "Add code, discount, dates, minimum bill and usage limit, with a migration and backup support. Update 9.1.1 status."
  * [x] ✅ DONE 9.1.2: Use coupons when billing
    * *Prompt:* "Check the rules when applying and again when saving, and store the coupon details on the bill. Add tests. Update 9.1.2 status."

* **Task 9.2: Gift vouchers** *(Depends on: 7.4, Q11, Q12)* — ✅ DONE
  **Task Prompt:** "Complete Task 9.2 (subtasks 9.2.1–9.2.2) in docs/FEATURE_PLAN.md, following README Sections 9 and 10. Run the README Section 3 commands and update docs/FEATURE_PLAN.md."
  * [x] ✅ DONE 9.2.1: Sell vouchers
    * *Prompt:* "Create a unique code with value, buyer and expiry, and record the payment. Include a migration and backup support. Update 9.2.1 status."
  * [x] ✅ DONE 9.2.2: Redeem vouchers
    * *Prompt:* "Allow full or part use on a bill, and block expired or used-up vouchers. Add tests. Update 9.2.2 status."

* **Task 9.3: Loyalty rewards** *(Depends on: 4.1)* — ✅ DONE
  **Task Prompt:** "Complete Task 9.3 (subtasks 9.3.1–9.3.2) in docs/FEATURE_PLAN.md, following README Sections 9 and 10. Run the README Section 3 commands and update docs/FEATURE_PLAN.md."
  * [x] ✅ DONE 9.3.1: Agree the reward rule
    * *Prompt:* "Propose points or a visit card, such as every 10th visit discounted, and get approval before coding. Update 9.3.1 status."
  * [x] ✅ DONE 9.3.2: Earn and use rewards
    * *Prompt:* "Calculate rewards from entries, use them on bills, and reverse them when a visit is cancelled. Include a migration, backup support and tests. Update 9.3.2 status."

* **Task 9.4: Campaigns & review requests** — ✅ DONE
  **Task Prompt:** "Complete Task 9.4 (subtasks 9.4.1–9.4.2) in docs/FEATURE_PLAN.md, following README Sections 9 and 10. Run the README Section 3 commands and update docs/FEATURE_PLAN.md."
  * [x] ✅ DONE 9.4.1: Add festival messages
    * *Prompt:* "Add editable templates, such as Diwali, Karva Chauth and wedding season, sent one customer at a time through the existing preview. Update 9.4.1 status."
  * [x] ✅ DONE 9.4.2: Ask for a Google review
    * *Prompt:* "Add a review link setting and a share action after a visit. Ask each customer only once. Update 9.4.2 status."

* **Task 9.5: Shareable price list** — ✅ DONE
  **Task Prompt:** "Complete Task 9.5 (subtask 9.5.1) in docs/FEATURE_PLAN.md, following README Sections 9 and 10. Run the README Section 3 commands and update docs/FEATURE_PLAN.md."
  * [x] ✅ DONE 9.5.1: Create the price list
    * *Prompt:* "Build an image or PDF of active services by category, with parlour details, and let the user choose categories. Get approval before adding a package. Update 9.5.1 status."

---

## Phase 10: Business & Reports — ✅ DONE
Understand and grow the business.

**Phase AI Prompt:** "Read README.md and docs/FEATURE_PLAN.md. Execute Phase 10 task by task (10.1 → 10.9) on branches per README Section 9. Skip tasks whose dependencies or decisions are open, and say which. Pause after each task for review, run verification commands, and update statuses in both files."

* **Task 10.1: Report comparison & export** *(Depends on: 3.3)* — ✅ DONE
  **Task Prompt:** "Complete Task 10.1 (subtasks 10.1.1–10.1.2) in docs/FEATURE_PLAN.md, following README Sections 9 and 10. Run the README Section 3 commands and update docs/FEATURE_PLAN.md."
  * [x] ✅ DONE 10.1.1: Compare periods
    * *Prompt:* "Show this period against the previous one for sales, collected money and expenses. Handle a previous value of zero. Update 10.1.1 status."
  * [x] ✅ DONE 10.1.2: Export reports to Excel
    * *Prompt:* "Export the selected report and period using the excel package that is already installed. Update 10.1.2 status."

* **Task 10.2: Customer & demand insights** — ✅ DONE
  **Task Prompt:** "Complete Task 10.2 (subtasks 10.2.1–10.2.2) in docs/FEATURE_PLAN.md, following README Sections 9 and 10. Run the README Section 3 commands and update docs/FEATURE_PLAN.md."
  * [x] ✅ DONE 10.2.1: Show busiest days and hours
    * *Prompt:* "Use appointment start times for hours, because visit times record when a bill was entered. Show visits by day of the week. Update 10.2.1 status."
  * [x] ✅ DONE 10.2.2: List lost regular customers
    * *Prompt:* "Find customers with a regular visiting pattern who have stopped coming, and link to reminders. Add tests. Update 10.2.2 status."

* **Task 10.3: Targets & recurring expenses** *(Depends on: 3.3)* — ✅ DONE
  **Task Prompt:** "Complete Task 10.3 (subtasks 10.3.1–10.3.2) in docs/FEATURE_PLAN.md, following README Sections 9 and 10. Run the README Section 3 commands and update docs/FEATURE_PLAN.md."
  * [x] ✅ DONE 10.3.1: Add monthly targets
    * *Prompt:* "Set a monthly sales target and show progress on the home screen. Update 10.3.1 status."
  * [x] ✅ DONE 10.3.2: Add recurring expenses
    * *Prompt:* "Store repeating expenses such as rent, and ask before adding each one so nothing is entered twice. Include a migration and backup support. Update 10.3.2 status."

* **Task 10.4: Expense bill photos** *(Depends on: 8.2)* — ✅ DONE
  **Task Prompt:** "Complete Task 10.4 (subtask 10.4.1) in docs/FEATURE_PLAN.md, following README Sections 9 and 10. Run the README Section 3 commands and update docs/FEATURE_PLAN.md."
  * [x] ✅ DONE 10.4.1: Attach photos to expenses
    * *Prompt:* "Reuse the photo storage and backup from Task 8.2, and allow viewing and deletion. Update 10.4.1 status."

* **Task 10.5: Product stock** *(Depends on: 3.2, Q10)* — ✅ DONE
  **Task Prompt:** "Complete Task 10.5 (subtasks 10.5.1–10.5.3) in docs/FEATURE_PLAN.md, following README Sections 9 and 10. Run the README Section 3 commands and update docs/FEATURE_PLAN.md."
  * [x] ✅ DONE 10.5.1: Store products and stock changes
    * *Prompt:* "Add products with cost, price and low-stock level, and record every stock change. Include a migration, backup support and tests. Update 10.5.1 status."
  * [x] ✅ DONE 10.5.2: Build product screens
    * *Prompt:* "Add the product list, form, stock adjustment with a reason, and history. Update 10.5.2 status."
  * [x] ✅ DONE 10.5.3: Warn about low stock
    * *Prompt:* "Show low-stock products on the home screen. Update 10.5.3 status."

* **Task 10.6: Product sales** *(Depends on: 10.5, 1.3)* — ✅ DONE
  **Task Prompt:** "Complete Task 10.6 (subtasks 10.6.1–10.6.2) in docs/FEATURE_PLAN.md, following README Sections 9 and 10. Run the README Section 3 commands and update docs/FEATURE_PLAN.md."
  * [x] ✅ DONE 10.6.1: Sell products on a bill
    * *Prompt:* "Add product lines to a visit, reduce stock in the same transaction, and return stock when a line is removed or the visit is cancelled. Add tests. Update 10.6.1 status."
  * [x] ✅ DONE 10.6.2: Report product sales
    * *Prompt:* "Show product sales separately from services. Update 10.6.2 status."

* **Task 10.7: Staff tracking** *(Depends on: 3.2, Q10)* — ✅ DONE
  **Task Prompt:** "Complete Task 10.7 (subtasks 10.7.1–10.7.3) in docs/FEATURE_PLAN.md, following README Sections 9 and 10. Run the README Section 3 commands and update docs/FEATURE_PLAN.md."
  * [x] ✅ DONE 10.7.1: Store staff and who did each service
    * *Prompt:* "Add staff with an active flag, and link them to bill lines and appointments. Include a migration and backup support. Update 10.7.1 status."
  * [x] ✅ DONE 10.7.2: Assign staff when booking and billing
    * *Prompt:* "Let the user choose staff per service. Keep it optional so existing records still work. Update 10.7.2 status."
  * [x] ✅ DONE 10.7.3: Report by staff member
    * *Prompt:* "Show services and sales per person, with optional commission. Update 10.7.3 status."

* **Task 10.8: Profit per service** *(Depends on: 10.5)* — ✅ DONE
  **Task Prompt:** "Complete Task 10.8 (subtasks 10.8.1–10.8.2) in docs/FEATURE_PLAN.md, following README Sections 9 and 10. Run the README Section 3 commands and update docs/FEATURE_PLAN.md."
  * [x] ✅ DONE 10.8.1: Record product cost per service
    * *Prompt:* "Set which products and amounts a service uses, and store the cost on each bill line. Update 10.8.1 status."
  * [x] ✅ DONE 10.8.2: Report service profit
    * *Prompt:* "Show sales minus product cost, and label clearly that rent, salaries and other expenses aren't included. Update 10.8.2 status."

* **Task 10.9: Bridal bookings** *(Depends on: 7.3, 8.4)* — ✅ DONE
  **Task Prompt:** "Complete Task 10.9 (subtasks 10.9.1–10.9.3) in docs/FEATURE_PLAN.md, following README Sections 9 and 10. Run the README Section 3 commands and update docs/FEATURE_PLAN.md."
  * [x] ✅ DONE 10.9.1: Design and store bridal bookings
    * *Prompt:* "Propose a schema for one booking with several event dates, services and payments. Get approval, then add a migration and backup support. Update 10.9.1 status."
  * [x] ✅ DONE 10.9.2: Build the booking screens
    * *Prompt:* "Show events, agreed price, payments received and balance, with events in the calendar. Update 10.9.2 status."
  * [x] ✅ DONE 10.9.3: Create bills from a booking
    * *Prompt:* "Turn events into visits without counting advances twice. Add tests. Update 10.9.3 status."

---

## Phase 11: App Experience — ✅ DONE
Make the app faster and nicer to use.

**Phase AI Prompt:** "Read README.md and docs/FEATURE_PLAN.md. Execute Phase 11 task by task (11.1 → 11.5) on branches per README Section 9. Skip tasks whose dependencies or decisions are open, and say which. Pause after each task for review, run verification commands, and update statuses in both files."

* **Task 11.1: Search everything** — ✅ DONE
  **Task Prompt:** "Complete Task 11.1 (subtask 11.1.1) in docs/FEATURE_PLAN.md, following README Sections 9 and 10. Run the README Section 3 commands and update docs/FEATURE_PLAN.md."
  * [x] ✅ DONE 11.1.1: Build one search screen
    * *Prompt:* "Search customers, bills and services with grouped results, and keep it fast with a large history. Update 11.1.1 status."

* **Task 11.2: Fingerprint unlock** *(Depends on: 3.1)* — ✅ DONE
  **Task Prompt:** "Complete Task 11.2 (subtask 11.2.1) in docs/FEATURE_PLAN.md, following README Sections 9 and 10. Run the README Section 3 commands and update docs/FEATURE_PLAN.md."
  * [x] ✅ DONE 11.2.1: Unlock with fingerprint
    * *Prompt:* "Offer it only when a PIN is set, and always allow the PIN instead. Get approval before adding a package. Update 11.2.1 status."

* **Task 11.3: Home screen widget** *(Depends on: 3.1)* — ✅ DONE
  **Task Prompt:** "Complete Task 11.3 (subtask 11.3.1) in docs/FEATURE_PLAN.md, following README Sections 9 and 10. Run the README Section 3 commands and update docs/FEATURE_PLAN.md."
  * [x] ✅ DONE 11.3.1: Show today's appointments
    * *Prompt:* "Build an Android widget that updates when appointments change. Hide customer names by default for privacy. Get approval before adding a package. Update 11.3.1 status."

* **Task 11.4: Dark theme** *(Depends on: 12.2)* — ✅ DONE
  **Task Prompt:** "Complete Task 11.4 (subtask 11.4.1) in docs/FEATURE_PLAN.md, following README Sections 9 and 10. Run the README Section 3 commands and update docs/FEATURE_PLAN.md."
  * [x] ✅ DONE 11.4.1: Finish and switch on the dark theme
    * *Prompt:* "Extend the theme from Task 12.2 to dark mode, then add a light, dark or system setting. Check every screen with every ready-made theme. Update 11.4.1 status."

* **Task 11.5: Another language** *(Depends on: 5.1)* — ✅ DONE
  **Task Prompt:** "Complete Task 11.5 (subtasks 11.5.1–11.5.2) in docs/FEATURE_PLAN.md, following README Sections 9 and 10. Run the README Section 3 commands and update docs/FEATURE_PLAN.md."
  * [x] ✅ DONE 11.5.1: Move text into translation files
    * *Prompt:* "Move all screen text and message templates without changing the English wording. Update 11.5.1 status."
  * [x] ✅ DONE 11.5.2: Add the agreed language
    * *Prompt:* "Ask which language, add translations for the owner to review, and add a language setting. Update 11.5.2 status."
  > Note: the languages are Hindi and Gujarati. A native reader still has to check the wording in `assets/translations/`.

---

## Phase 12: White Labelling — 🔄 IN PROGRESS
Turn the app into a product that any beauty parlour can use under its own name, logo and colours.

**Phase AI Prompt:** "Read README.md and docs/FEATURE_PLAN.md. Execute Phase 12 task by task (12.1 → 12.10) on branches per README Section 9. Skip tasks whose dependencies or decisions are open, and say which. Pause after each task for review, run verification commands, and update statuses in both files."

* **Task 12.1: Brand settings foundation** *(Depends on: 1.1)* — ✅ DONE
  **Task Prompt:** "Complete Task 12.1 (subtasks 12.1.1–12.1.3) in docs/FEATURE_PLAN.md, following README Sections 9 and 10. Run the README Section 3 commands and update docs/FEATURE_PLAN.md."
  * [x] ✅ DONE 12.1.1: Create one source for branding
    * *Prompt:* "Hold the name, tagline, logo, colours and contact details in one brand model loaded from settings before the first screen shows. Use neutral defaults that belong to no parlour. Update 12.1.1 status."
  * [x] ✅ DONE 12.1.2: Protect the existing parlour's branding
    * *Prompt:* "Before changing any default, write 'Priyanka Beauty Parlour' and the current colours into settings on existing installs, because the name may only exist as a default in code. Test an upgrade from the current version and a restore of an old backup. Update 12.1.2 status."
  * [x] ✅ DONE 12.1.3: Remove hardcoded names
    * *Prompt:* "Replace the fixed name in app.dart, splash_screen.dart, settings_provider.dart and settings_screen.dart, and the fixed 'Beauty Parlour' share subjects in whatsapp_share.dart and backup_restore_screen.dart. Task 12.7 covers the Android app name. Update 12.1.3 status."

* **Task 12.2: Changeable theme** *(Depends on: 12.1, 14.2)* — ✅ DONE
  **Task Prompt:** "Complete Task 12.2 (subtasks 12.2.1–12.2.3) in docs/FEATURE_PLAN.md, following README Sections 9 and 10. Run the README Section 3 commands and update docs/FEATURE_PLAN.md."
  * [x] ✅ DONE 12.2.1: Build the theme from brand colours
    * *Prompt:* "Generate the theme from the brand's primary, secondary and accent colours. Keep paid, pending, error and other status colours the same for every brand. Update 12.2.1 status."
  * [x] ✅ DONE 12.2.2: Replace fixed colours in screens
    * *Prompt:* "Move brand colours from AppColors constants to the theme, one feature at a time. There are about 690 AppColors uses, and about 200 are inside const code that must change too. No visible change for the current colours. Update 12.2.2 status."
  * [x] ✅ DONE 12.2.3: Offer ready-made themes and custom colours
    * *Prompt:* "Add about 8 tested themes and a custom colour choice. Pick readable text colours automatically and warn about poor contrast. Add tests. Update 12.2.3 status."

* **Task 12.3: Branding screen** *(Depends on: 12.2)* — ✅ DONE
  **Task Prompt:** "Complete Task 12.3 (subtasks 12.3.1–12.3.3) in docs/FEATURE_PLAN.md, following README Sections 9 and 10. Run the README Section 3 commands and update docs/FEATURE_PLAN.md."
  * [x] ✅ DONE 12.3.1: Edit branding with a live preview
    * *Prompt:* "Add a Branding screen in Settings for name, tagline, logo and theme, with a preview before saving and a reset option. Update 12.3.1 status."
  * [x] ✅ DONE 12.3.2: Store the logo safely
    * *Prompt:* "Resize the logo and store it in the database so it is included in backups. Do the same for the payment QR image, which backups leave out today. Include a migration and tests. Update 12.3.2 status."
  * [x] ✅ DONE 12.3.3: Show the brand everywhere
    * *Prompt:* "Use the logo and colours on the splash, PIN lock, home and settings screens, with a neutral fallback when there is no logo. Update 12.3.3 status."

* **Task 12.4: Branded messages & documents** *(Depends on: 12.1)* — ✅ DONE
  **Task Prompt:** "Complete Task 12.4 (subtasks 12.4.1–12.4.2) in docs/FEATURE_PLAN.md, following README Sections 9 and 10. Run the README Section 3 commands and update docs/FEATURE_PLAN.md."
  * [x] ✅ DONE 12.4.1: Add contact and social details
    * *Prompt:* "Add address, phone, Instagram, website and map link to settings, each optional. Update 12.4.1 status."
  * [x] ✅ DONE 12.4.2: Brand everything that is shared
    * *Prompt:* "Add an optional footer with the chosen details to bills, packages, services and reminders. Use the logo and colours on PDF receipts if Task 7.6 is done. Update 12.4.2 status."

* **Task 12.5: Currency & regional settings** *(Depends on: 1.3, Q18)* — ⬜ TODO
  **Task Prompt:** "Complete Task 12.5 (subtasks 12.5.1–12.5.2) in docs/FEATURE_PLAN.md, following README Sections 9 and 10. Run the README Section 3 commands and update docs/FEATURE_PLAN.md."
  * [ ] ⬜ TODO 12.5.1: Make currency and formats configurable
    * *Prompt:* "Replace the fixed rupee symbol and Indian number format with settings for currency, number format, date format and country phone code. The unused currency setting can be reused. Update 12.5.1 status."
  * [ ] ⬜ TODO 12.5.2: Handle currencies with decimals
    * *Prompt:* "Follow the whole-unit rule for rupees, and agree a rule before supporting currencies that need decimals. UPI and GST features stay India only. Update 12.5.2 status."

* **Task 12.6: Turn features on or off** *(Depends on: 5.1)* — ✅ DONE
  **Task Prompt:** "Complete Task 12.6 (subtask 12.6.1) in docs/FEATURE_PLAN.md, following README Sections 9 and 10. Run the README Section 3 commands and update docs/FEATURE_PLAN.md."
  * [x] ✅ DONE 12.6.1: Add feature switches
    * *Prompt:* "Let a parlour hide parts it doesn't use, such as packages, reminders or expenses, from menus, the home screen and reports. Hiding must never delete data. Update 12.6.1 status."

* **Task 12.7: Neutral app name & icon** *(Depends on: 12.1, Q17)* — 🔄 IN PROGRESS
  **Task Prompt:** "Complete Task 12.7 (subtasks 12.7.1–12.7.2) in docs/FEATURE_PLAN.md, following README Sections 9 and 10. Run the README Section 3 commands and update docs/FEATURE_PLAN.md."
  * [x] ✅ DONE 12.7.1: Rename the app and replace its icon
    * *Prompt:* "Set the agreed product name and icon in the Android project and the default splash logo. Keep the application ID com.beautyparlour.beauty_parlour, so phones already moved to the permanent signing key (Task 2.2) update normally and keep their data. Update 12.7.1 status."
  > Note: "Elite Parlour" and the flower icon are the working choice until the owner decides (Q17). The name is `app_name` in `strings.xml`.
  > Changed on 2026-12-31: the application ID is now `com.elitecodetechnologies.parlour`, for Google Play. No phone had been moved to the permanent key yet. Phones with the old ID get this as a second app, so move their data with a backup; see [Move existing phones to the new key](DEVELOPMENT.md#move-existing-phones-to-the-new-key).
  * [ ] ⬜ TODO 12.7.2: Check the update on an existing install
    * *Prompt:* "Confirm that Priyanka Beauty Parlour's data and in-app branding are unchanged after updating, and tell them the icon and name on their phone will change. Update 12.7.2 status."

* **Task 12.8: Admin-issued licences** *(Depends on: 12.1, Q15)* — ⬜ TODO
  **Task Prompt:** "Complete Task 12.8 (subtasks 12.8.1–12.8.5) in docs/FEATURE_PLAN.md, following README Sections 9 and 10. Run the README Section 3 commands and update docs/FEATURE_PLAN.md."
  * [ ] ⬜ TODO 12.8.1: Agree the licence rules
    * *Prompt:* "Propose plans, trial length, device limits, renewal and what happens on expiry. The admin sells and issues every licence outside the app. State clearly that without a server, keys can't be cancelled remotely and copying can only be made harder. Update 12.8.1 status."
  * [ ] ⬜ TODO 12.8.2: Check licence keys offline
    * *Prompt:* "Verify signed keys on the phone using a public key only. Handle changed phone clocks sensibly. Add tests. Get approval before adding a package. Update 12.8.2 status."
  * [ ] ⬜ TODO 12.8.3: Create the admin's key tool
    * *Prompt:* "Build a small tool, kept in a separate private repository, that lets the admin create and renew keys and keeps a list of parlours, plans and expiry dates. Never put the private key in the app or this repository. Update 12.8.3 status."
  * [ ] ⬜ TODO 12.8.4: Build the licence screen
    * *Prompt:* "Show plan, expiry and key entry, with a notice before expiry. Show no licence prices, buy buttons, payment details or purchase links. After expiry, always keep viewing and backup available so no parlour is locked out of its own records. Update 12.8.4 status."
  * [ ] ⬜ TODO 12.8.5: Give existing users a licence
    * *Prompt:* "Make sure Priyanka Beauty Parlour's installs keep working without interruption. Update 12.8.5 status."

* **Task 12.9: Ready to sell** *(Depends on: 2.2, 12.3, 12.7, 12.8, 14.9, Q19)* — ⬜ TODO
  **Task Prompt:** "Complete Task 12.9 (subtasks 12.9.1–12.9.5) in docs/FEATURE_PLAN.md, following README Sections 9 and 10. Run the README Section 3 commands and update docs/FEATURE_PLAN.md."
  * [ ] ⬜ TODO 12.9.1: Add About, Help and Support
    * *Prompt:* "Show version, licence, support contact and the user guide inside the app. Let the user share a problem report that contains no customer data. Update 12.9.1 status."
  * [ ] ⬜ TODO 12.9.2: Prepare legal documents
    * *Prompt:* "List what is needed, such as a privacy policy, terms and refund policy, for the owner and a lawyer to review. Link them in the app. Update 12.9.2 status."
  * [ ] ⬜ TODO 12.9.3: Check Google Play rules
    * *Prompt:* "Re-read the current Payments policy and confirm the app is consumption-only: nothing can be bought in it and nothing leads users to pay elsewhere. Ask Google Play support whether unlocking the app with a licence key bought from the admin is acceptable. Check the permission declarations, including exact alarms. Update 12.9.3 status."
  * [ ] ⬜ TODO 12.9.4: Prepare the Google Play listing
    * *Prompt:* "Prepare the name, icon, screenshots, description, privacy policy link and data safety form. Give reviewers a working licence key and instructions. Update 12.9.4 status."
  * [ ] ⬜ TODO 12.9.5: Run the closed test and publish
    * *Prompt:* "Upload an app bundle. If the developer account is a personal one created after 13 November 2023, run a closed test with at least 12 testers for 14 days in a row before applying for production. Update 12.9.5 status."

* **Task 12.10: Each parlour's own logo** *(Depends on: 12.3, 12.7)* — ✅ DONE
  > Asked for by the owner on 2026-12-27, and the only feature allowed while the project is on hold. Android fixes the app's own icon when the app is built, so the logo becomes an extra icon on the home screen. "Powered By Elite Code Technologies" is only on the app's own screens, never on bills or anything else a customer receives.
  **Task Prompt:** "Complete Task 12.10 (subtasks 12.10.1–12.10.4) in docs/FEATURE_PLAN.md, following README Sections 9 and 10. Run the README Section 3 commands and update docs/FEATURE_PLAN.md."
  * [x] ✅ DONE 12.10.1: Guide the user to a good logo
    * *Prompt:* "Show examples of good and bad logos, warn about small, blurry, faint or very wide pictures, and let the user cut the picture to the logo. Update 12.10.1 status."
  * [x] ✅ DONE 12.10.2: Show the logo outside the app
    * *Prompt:* "Put the logo on appointment reminders and the home screen widget, and offer an icon on the home screen with the parlour's logo and name. Update 12.10.2 status."
  * [x] ✅ DONE 12.10.3: Name the maker of the app
    * *Prompt:* "Show 'Powered By Elite Code Technologies' below the logo when the app opens, in the set-up and on the PIN screen, and in Settings. Keep it off everything customers receive. Update 12.10.3 status."
  * [x] ✅ DONE 12.10.4: Try it on a phone
    * *Prompt:* "With made-up data, check the home screen icon, its update after a new logo, the widget and a reminder on a real phone. Ask the owner first, because it changes their home screen. Update 12.10.4 status."
  > Result, 2026-12-27, moto g73 with Android 14: the icon, its new name, a removed logo, the widget and a reminder all work. The phone adds a small app icon to the corner. Not tried on a phone: choosing and fitting a picture.

---

## Phase 13: Parlour Onboarding — 🔄 IN PROGRESS
Take a new parlour from first open to first bill in about ten minutes.

**Phase AI Prompt:** "Read README.md and docs/FEATURE_PLAN.md. Execute Phase 13 task by task (13.1 → 13.6) on branches per README Section 9. Skip tasks whose dependencies or decisions are open, and say which. Pause after each task for review, run verification commands, and update statuses in both files."

* **Task 13.1: First-run flow** *(Depends on: 12.1)* — ✅ DONE
  **Task Prompt:** "Complete Task 13.1 (subtasks 13.1.1–13.1.3) in docs/FEATURE_PLAN.md, following README Sections 9 and 10. Run the README Section 3 commands and update docs/FEATURE_PLAN.md."
  * [x] ✅ DONE 13.1.1: Decide when onboarding shows
    * *Prompt:* "Show it only on a new, empty install. Existing installs and restored backups must skip it. Save completion in settings and add tests for each case. Update 13.1.1 status."
  * [x] ✅ DONE 13.1.2: Build the step framework
    * *Prompt:* "Add progress, Back, Skip for optional steps, and resume after the app closes. Handle the PIN lock and splash screen correctly. Update 13.1.2 status."
  * [x] ✅ DONE 13.1.3: Offer restore at the start
    * *Prompt:* "Let the user choose 'Set up a new parlour' or 'I have a backup', using the safe restore from Task 1.1. Update 13.1.3 status."

* **Task 13.2: Setup steps** *(Depends on: 13.1, 12.3)* — 🔄 IN PROGRESS
  **Task Prompt:** "Complete Task 13.2 (subtasks 13.2.1–13.2.5) in docs/FEATURE_PLAN.md, following README Sections 9 and 10. Run the README Section 3 commands and update docs/FEATURE_PLAN.md."
  * [x] ✅ DONE 13.2.1: Parlour details
    * *Prompt:* "Collect the parlour name (required), owner, phone and address, with validation. Update 13.2.1 status."
  * [x] ✅ DONE 13.2.2: Logo and theme
    * *Prompt:* "Reuse the Branding screen's parts with a live preview. Allow skipping. Update 13.2.2 status."
  * [x] ✅ DONE 13.2.3: Billing preferences (currency is left out: the app only uses ₹)
    * *Prompt:* "Set default payment method, UPI ID and QR image, and currency where those features exist. Update 13.2.3 status."
  * [x] ✅ DONE 13.2.4: Security and backup
    * *Prompt:* "Offer a PIN, warn that it can't be recovered, and explain that data is only on this phone so backups matter. Update 13.2.4 status."
  * [ ] ⬜ TODO 13.2.5: Licence step
    * *Prompt:* "Start a trial or enter the licence key given by the admin, if Task 12.8 is done. Show no prices or purchase links. Update 13.2.5 status."

* **Task 13.3: Starter service catalogue** *(Depends on: 13.1)* — 🔄 IN PROGRESS
  **Task Prompt:** "Complete Task 13.3 (subtasks 13.3.1–13.3.2) in docs/FEATURE_PLAN.md, following README Sections 9 and 10. Run the README Section 3 commands and update docs/FEATURE_PLAN.md."
  * [ ] 🔄 IN PROGRESS 13.3.1: Create service templates — draft in `lib/core/services/starter_services.dart`, waiting for the owner's review
    * *Prompt:* "Prepare common categories, service types and services such as threading, waxing, facial, hair, make-up and mehndi. Have the owner review the list. Update 13.3.1 status."
  * [x] ✅ DONE 13.3.2: Choose services and set prices
    * *Prompt:* "Let the user pick services and enter their own prices before anything is saved. Save in one transaction and avoid duplicates. Add tests. Update 13.3.2 status."

* **Task 13.4: Import existing records** *(Depends on: 4.2, 13.1)* — ✅ DONE
  **Task Prompt:** "Complete Task 13.4 (subtasks 13.4.1–13.4.2) in docs/FEATURE_PLAN.md, following README Sections 9 and 10. Run the README Section 3 commands and update docs/FEATURE_PLAN.md."
  * [x] ✅ DONE 13.4.1: Import customers from a file
    * *Prompt:* "Read Excel or CSV files using a downloadable template. Show a preview with errors and duplicates before saving, and save all or nothing. Add tests. Update 13.4.1 status."
  * [x] ✅ DONE 13.4.2: Import services from a file
    * *Prompt:* "Use the same process for categories, services and prices. Update 13.4.2 status."

* **Task 13.5: Guided first use** *(Depends on: 13.2)* — ✅ DONE
  **Task Prompt:** "Complete Task 13.5 (subtasks 13.5.1–13.5.3) in docs/FEATURE_PLAN.md, following README Sections 9 and 10. Run the README Section 3 commands and update docs/FEATURE_PLAN.md."
  * [x] ✅ DONE 13.5.1: Add a getting started checklist
    * *Prompt:* "Show add a service, add a customer, create a bill and make a backup on the home screen. Hide it when finished or dismissed. Update 13.5.1 status."
  * [x] ✅ DONE 13.5.2: Improve empty screens
    * *Prompt:* "Give each empty screen a short explanation and one clear action. Update 13.5.2 status."
  * [x] ✅ DONE 13.5.3: Add a demo mode
    * *Prompt:* "Open sample data in a separate database so sales demos never mix with real records. Label it clearly as a demo and make leaving it easy. Update 13.5.3 status."

* **Task 13.6: Seller setup file** *(Depends on: 12.3, 13.3)* — ✅ DONE
  **Task Prompt:** "Complete Task 13.6 (subtask 13.6.1) in docs/FEATURE_PLAN.md, following README Sections 9 and 10. Run the README Section 3 commands and update docs/FEATURE_PLAN.md."
  * [x] ✅ DONE 13.6.1: Create and load setup files
    * *Prompt:* "Let the seller prepare branding, services and settings in one file, which the parlour loads during onboarding. Validate it fully, and never include customer data, PINs or licence keys. Update 13.6.1 status."

---

## Phase 14: Professional UI & UX — 🔄 IN PROGRESS
Make every screen look consistent, read easily and need fewer taps.

**Phase AI Prompt:** "Read README.md and docs/FEATURE_PLAN.md. Execute Phase 14 task by task (14.1 → 14.9) on branches per README Section 9. Skip tasks whose dependencies or decisions are open, and say which. Pause after each task for review, run verification commands, and update statuses in both files."

* **Task 14.1: Design direction** *(Depends on: Q20)* — ✅ DONE
  **Task Prompt:** "Complete Task 14.1 (subtasks 14.1.1–14.1.2) in docs/FEATURE_PLAN.md, following README Sections 9 and 10. Run the README Section 3 commands and update docs/FEATURE_PLAN.md."
  * [x] ✅ DONE 14.1.1: Review the current screens
    * *Prompt:* "Capture every main screen and list problems with layout, wording, readability and number of taps. Rank them by effect on daily work. Update 14.1.1 status."
  * [x] ✅ DONE 14.1.2: Agree the new look (approved mock-ups in [DESIGN.md](DESIGN.md))
    * *Prompt:* "Prepare mock-ups of Home, New Visit and Customer Profile in one or two styles, shown with at least two brand themes. Get approval before changing any screen. Update 14.1.2 status."

* **Task 14.2: Design system** *(Depends on: 5.1, 14.1)* — ✅ DONE
  **Task Prompt:** "Complete Task 14.2 (subtasks 14.2.1–14.2.3) in docs/FEATURE_PLAN.md, following README Sections 9 and 10. Run the README Section 3 commands and update docs/FEATURE_PLAN.md."
  * [x] ✅ DONE 14.2.1: Define text, spacing and shape rules
    * *Prompt:* "Set about 6 text styles, one spacing scale and up to 3 corner sizes in the theme. The app now has 14 font sizes, 11 corner sizes and about 340 text styles written directly in screens. Update 14.2.1 status."
  * [x] ✅ DONE 14.2.2: Build one set of shared components
    * *Prompt:* "Create shared buttons, fields, cards, list rows, chips, money rows, sheets and dialogs. Replace duplicates such as _MiniStat, _StatTile, _InfoRow, _SummaryRow and _SummaryLine. Update 14.2.2 status."
  * [x] ✅ DONE 14.2.3: Add a component preview screen
    * *Prompt:* "Show every component in its different states and themes, in debug builds only. Add widget tests for the main ones. Update 14.2.3 status."

* **Task 14.3: Navigation & home** *(Depends on: 14.2)* — ✅ DONE
  **Task Prompt:** "Complete Task 14.3 (subtasks 14.3.1–14.3.2) in docs/FEATURE_PLAN.md, following README Sections 9 and 10. Run the README Section 3 commands and update docs/FEATURE_PLAN.md."
  * [x] ✅ DONE 14.3.1: Improve navigation
    * *Prompt:* "Review the bottom bar and More menu using the results of Task 14.1, so common actions take one or two taps. Keep Back behaving predictably. Update 14.3.1 status."
  * [x] ✅ DONE 14.3.2: Redesign the home screen
    * *Prompt:* "Put what needs attention first: today's appointments, money collected, pending payments and customers to contact. Move detailed charts to Reports. Update 14.3.2 status."

* **Task 14.4: Faster billing** *(Depends on: 1.2, 1.3, 14.2)* — ✅ DONE
  **Task Prompt:** "Complete Task 14.4 (subtasks 14.4.1–14.4.4) in docs/FEATURE_PLAN.md, following README Sections 9 and 10. Run the README Section 3 commands and update docs/FEATURE_PLAN.md."
  * [x] ✅ DONE 14.4.1: Simplify the New Visit steps
    * *Prompt:* "Keep the running total and main button always visible, show recent customers and favourite services first, and let the user add a customer without leaving the bill. Use the billing rules from Task 5.1 without changing them. Update 14.4.1 status."
  * [x] ✅ DONE 14.4.2: Make amounts easy to enter
    * *Prompt:* "Use a clear number entry, quick buttons such as full payment, and messages beside the field that has a problem. Update 14.4.2 status."
  * [x] ✅ DONE 14.4.3: Protect unfinished bills
    * *Prompt:* "Ask before discarding a bill, and restore a draft if the app closes. Add tests. Update 14.4.3 status."
  * [x] ✅ DONE 14.4.4: Improve the bill screen
    * *Prompt:* "Make the total, status and next action clear at a glance, with receive payment and share easy to reach. Update 14.4.4 status."

* **Task 14.5: Redesign the other screens** *(Depends on: 14.2)* — ✅ DONE
  **Task Prompt:** "Complete Task 14.5 (subtasks 14.5.1–14.5.5) in docs/FEATURE_PLAN.md, following README Sections 9 and 10. Run the README Section 3 commands and update docs/FEATURE_PLAN.md."
  * [x] ✅ DONE 14.5.1: Customers
    * *Prompt:* "Redesign the list, profile and form, with balance, last visit and quick actions at the top of the profile. Update 14.5.1 status."
  * [x] ✅ DONE 14.5.2: Appointments and reminders
    * *Prompt:* "Redesign the lists, forms and message preview, with status readable without relying on colour alone. Update 14.5.2 status."
  * [x] ✅ DONE 14.5.3: Services and packages
    * *Prompt:* "Make the category, type and service levels easy to browse and edit. Update 14.5.3 status."
  * [x] ✅ DONE 14.5.4: Reports
    * *Prompt:* "Show a plain summary first, then details. Use readable charts with labels and exact values. Update 14.5.4 status."
  * [x] ✅ DONE 14.5.5: Expenses, pending payments, settings and backup
    * *Prompt:* "Apply the design system and group settings clearly. Make the restore warning impossible to miss. Update 14.5.5 status."

* **Task 14.6: Feedback & motion** *(Depends on: 4.3, 14.2)* — ✅ DONE
  **Task Prompt:** "Complete Task 14.6 (subtasks 14.6.1–14.6.3) in docs/FEATURE_PLAN.md, following README Sections 9 and 10. Run the README Section 3 commands and update docs/FEATURE_PLAN.md."
  * [x] ✅ DONE 14.6.1: Improve loading, empty and error states
    * *Prompt:* "Use placeholder layouts instead of full-screen spinners where loading is noticeable, and keep old content visible during refresh. Update 14.6.1 status."
  * [x] ✅ DONE 14.6.2: Confirm actions clearly
    * *Prompt:* "Use one style of short message, offer Undo where it is safe, and keep confirmation for actions that can't be undone, especially with money. Update 14.6.2 status."
  * [x] ✅ DONE 14.6.3: Add light motion
    * *Prompt:* "Add short, consistent transitions and gentle vibration for key actions. Respect the phone's reduced motion setting and stay smooth on low-cost phones. Update 14.6.3 status."

* **Task 14.7: Readability & screen sizes** *(Depends on: 12.2, 14.2)* — ✅ DONE
  **Task Prompt:** "Complete Task 14.7 (subtasks 14.7.1–14.7.3) in docs/FEATURE_PLAN.md, following README Sections 9 and 10. Run the README Section 3 commands and update docs/FEATURE_PLAN.md."
  * [x] ✅ DONE 14.7.1: Fix contrast and small text
    * *Prompt:* "Reach at least 4.5:1 contrast for normal text in every theme and use 12 or larger for body text. Hint text is now 2.6:1 and white on the main pink is 4.18:1. Update 14.7.1 status."
  * [x] ✅ DONE 14.7.2: Support large text and screen readers
    * *Prompt:* "Check every screen at 200% text size, label icon buttons, and make touch targets at least 48 by 48. Update 14.7.2 status."
  * [x] ✅ DONE 14.7.3: Support small phones and tablets
    * *Prompt:* "Test narrow phones, landscape and tablets. Use wider layouts, such as list beside details, where they help. Update 14.7.3 status."

* **Task 14.8: Wording & icons** *(Depends on: 14.2)* — ✅ DONE
  **Task Prompt:** "Complete Task 14.8 (subtasks 14.8.1–14.8.2) in docs/FEATURE_PLAN.md, following README Sections 9 and 10. Run the README Section 3 commands and update docs/FEATURE_PLAN.md."
  * [x] ✅ DONE 14.8.1: Use clear, consistent wording
    * *Prompt:* "Review labels, messages and buttons for simple English and one name per thing. For example, choose either Bill or Visit for each meaning. Update 14.8.1 status."
  * [x] ✅ DONE 14.8.2: Use one icon style
    * *Prompt:* "Use a single icon family and simple pictures for empty screens. Get approval before adding a package. Update 14.8.2 status."

* **Task 14.9: Test with real users** *(Depends on: 14.4, 14.5, 14.7)* — ⬜ TODO
  **Task Prompt:** "Complete Task 14.9 (subtasks 14.9.1–14.9.2) in docs/FEATURE_PLAN.md, following README Sections 9 and 10. Run the README Section 3 commands and update docs/FEATURE_PLAN.md."
  * [ ] ⬜ TODO 14.9.1: Watch parlour staff use the app
    * *Prompt:* "Ask 3 to 5 staff to add a customer, bill a visit, receive a payment and book an appointment. Record time, mistakes and questions, without using real customer data. Update 14.9.1 status."
  * [ ] ⬜ TODO 14.9.2: Fix what they struggled with
    * *Prompt:* "Rank the problems, fix the important ones and test those tasks again. Update 14.9.2 status."

---

## Phase 15: Client Feedback — ✅ DONE
What the parlour asked for after trying the app, on 2026-12-28.

**Phase AI Prompt:** "Read README.md and docs/FEATURE_PLAN.md. Execute Phase 15 task by task (15.1 → 15.4) on branches per README Section 9. Run verification commands, and update statuses in both files."

* **Task 15.1: Open the customer's WhatsApp chat** *(Depends on: 8.3)* — ✅ DONE
  **Task Prompt:** "Complete Task 15.1 (subtasks 15.1.1–15.1.2) in docs/FEATURE_PLAN.md, following README Sections 9 and 10. Run the README Section 3 commands and update docs/FEATURE_PLAN.md."
  * [x] ✅ DONE 15.1.1: Messages
    * *Prompt:* "When the customer has a full phone number, open their WhatsApp chat with the message typed in, for every message to a customer. Otherwise use the share sheet. Update 15.1.1 status."
  * [x] ✅ DONE 15.1.2: PDF bills
    * *Prompt:* "Attach the PDF bill in the customer's chat, with the share sheet as a fallback. Update 15.1.2 status."
  > Not tried on a phone yet. WhatsApp has no official way to attach a file in a chosen chat, so check the PDF first.

* **Task 15.2: Earlier home page, with the last 5 visits** *(Depends on: 14.3)* — ✅ DONE
  **Task Prompt:** "Complete Task 15.2 (subtasks 15.2.1–15.2.2) in docs/FEATURE_PLAN.md, following README Sections 9 and 10. Run the README Section 3 commands and update docs/FEATURE_PLAN.md."
  * [x] ✅ DONE 15.2.1: Bring back the earlier home page
    * *Prompt:* "Show the sections the home page had before Task 14.3, in the same order, with today's design components. Keep what was added since. Update 15.2.1 status."
  * [x] ✅ DONE 15.2.2: Show the last 5 visits
    * *Prompt:* "List the 5 latest visits by visit date, newest first, without cancelled ones. A tap opens the bill. Update 15.2.2 status."

* **Task 15.3: Customer groups** — ✅ DONE
  **Task Prompt:** "Complete Task 15.3 (subtasks 15.3.1–15.3.2) in docs/FEATURE_PLAN.md, following README Sections 9 and 10. Run the README Section 3 commands and update docs/FEATURE_PLAN.md."
  * [x] ✅ DONE 15.3.1: Make groups and put customers in them
    * *Prompt:* "Let the parlour make its own groups, such as VIP or Bridal, and put a customer in any number of them. Deleting a group keeps its customers. Include a migration, backup support and tests. Update 15.3.1 status."
  * [x] ✅ DONE 15.3.2: Show one group
    * *Prompt:* "Filter the customer list by group. Update 15.3.2 status."

* **Task 15.4: Choose WhatsApp or WhatsApp Business** *(Depends on: 15.1)* — ✅ DONE
  **Task Prompt:** "Complete Task 15.4 (subtask 15.4.1) in docs/FEATURE_PLAN.md, following README Sections 9 and 10. Run the README Section 3 commands and update docs/FEATURE_PLAN.md."
  * [x] ✅ DONE 15.4.1: Add the setting
    * *Prompt:* "Let the parlour choose in Settings which WhatsApp opens for bills, messages and the profile. Use the other one when the chosen one isn't installed. Update 15.4.1 status."

---

## Phase 17: Client Feedback, Part 2 — ✅ DONE
What the parlour asked for on 2026-12-31. Phase 16 (custom pricing) is in the README.

* **Task 17.1: Groups in customer search, and contacts when editing** *(Depends on: 15.3)* — ✅ DONE
  * [x] ✅ DONE 17.1.1: Show a customer's phone number and groups wherever customers are searched or chosen
  * [x] ✅ DONE 17.1.2: Take a saved customer's phone number from the phone's contacts, without changing the name
* **Task 17.2: Links with a bill** *(Depends on: 15.1)* — ✅ DONE
  * [x] ✅ DONE 17.2.1: Offer Instagram, the Google profile and a review request when sharing a bill, as a message and as a PDF. Remember the choice. Ask each customer for a review only once
* **Task 17.3: Save a bill's price for the customer** *(Depends on: 16.5)* — ✅ DONE
  * [x] ✅ DONE 17.3.1: Offer to save prices typed on a new bill as the customer's special prices
* **Task 17.4: Always share the PDF of a bill** *(Depends on: 17.2)* — ✅ DONE
  * [x] ✅ DONE 17.4.1: Always share the PDF, with the message when it is ticked. Remember every tick at once
* **Task 17.5: Send the message after the PDF** *(Depends on: 17.4)* — ✅ DONE
  * [x] ✅ DONE 17.5.1: WhatsApp drops text that comes with a PDF. Open the PDF in the chat first, and the message when the user comes back, without copying
* **Task 17.6: PDF at once, and a warmer message** *(Depends on: 17.5)* — ✅ DONE
  * [x] ✅ DONE 17.6.1: Open the PDF as soon as Share Bill is tapped. Let the message, with the link ticks, wait in the app. Give it emojis
* **Task 17.7: Choose first, then PDF and message** *(Depends on: 17.6)* — ✅ DONE
  * [x] ✅ DONE 17.7.1: Bring back the ticks for the message and links before sharing. Then open the PDF, and the message by itself when the user comes back. The emojis of 17.6 stay

---

## Deferred

These are not planned. Don't start them unless the decision behind them changes.

Because the app is offline only for now:

* **Google Drive backup:** automatic backups to the user's own Drive
* **Use on several phones:** shared data through a server and logins

Because one app is sold to every parlour:

* **Separate builds:** a parlour's own app name and icon on the phone
