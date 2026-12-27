import '../l10n/l10n.dart';

/// A part of the app that a parlour can hide when it doesn't use it. Hiding
/// only takes it off menus and screens; its records stay and still count.
enum AppFeature {
  appointments('Appointments', 'Bookings, the calendar and the waiting list'),
  bridal('Bridal Bookings', 'One booking with several events, such as a wedding'),
  packages('Packages', 'Sets of services at one price'),
  prepaid('Prepaid', 'Packages of sessions and gift vouchers, paid in advance'),
  products('Products', 'What you sell and use, and how much is left'),
  staff('Staff', 'Who did each service, and their commission'),
  coupons('Coupons', 'Discount codes for bills'),
  photos('Photos', 'Before and after photos, and photos of expense bills'),
  reminders('Reminders', 'Come-back reminders, birthdays and festival messages'),
  expenses('Expenses', 'Spending, recurring expenses and profit'),
  cashClosing('Cash Closing', 'Checking the cash at the end of the day');

  const AppFeature(this._label, this._description);
  final String _label;
  String get label => tr(_label);
  final String _description;
  String get description => tr(_description);
}
