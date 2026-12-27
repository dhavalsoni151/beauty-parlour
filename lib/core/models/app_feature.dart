/// A part of the app that a parlour can hide when it doesn't use it. Hiding
/// only takes it off menus and screens; its records stay and still count.
enum AppFeature {
  appointments('Appointments', 'Bookings, the calendar and the waiting list'),
  packages('Packages', 'Sets of services at one price'),
  prepaid('Prepaid Packages', 'Several sessions of a service, paid in advance'),
  coupons('Coupons', 'Discount codes for bills'),
  reminders('Reminders', 'Come-back reminders, birthdays and festival messages'),
  expenses('Expenses', 'Spending, recurring expenses and profit'),
  cashClosing('Cash Closing', 'Checking the cash at the end of the day');

  const AppFeature(this.label, this.description);
  final String label;
  final String description;
}
