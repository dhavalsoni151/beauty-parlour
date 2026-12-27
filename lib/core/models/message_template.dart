import '../l10n/l10n.dart';

/// A message the user can reword in the app. `{…}` parts are filled in for each
/// customer.
enum MessageTemplate {
  serviceDue(
    title: 'Service due message',
    settingKey: 'service_due_message_template',
    variables: ['customer_name', 'due_services', 'last_visit_date', 'parlour_name'],
    standardText: '''Hi {customer_name} 😊

It's time for your next {due_services}.

We'd love to welcome you again. ❤️ Please contact us to book your visit.

Thank you,
{parlour_name}''',
  ),
  missedYou(
    title: 'We miss you message',
    settingKey: 'missed_you_message_template',
    variables: ['customer_name', 'last_visit_date', 'parlour_name'],
    standardText: '''Hi {customer_name} 😊

We miss you! It has been a while since your last visit on {last_visit_date}.

We'd love to see you again. ❤️ Please contact us to book your visit.

Thank you,
{parlour_name}''',
  ),
  paymentDue(
    title: 'Payment reminder message',
    settingKey: 'payment_message_template',
    variables: ['customer_name', 'amount_due', 'visit_date', 'parlour_name'],
    standardText: '''Hi {customer_name} 😊

This is a gentle reminder that {amount_due} is due for your visit on {visit_date}.

If you have already paid, please ignore this message.

Thank you,
{parlour_name}''',
  ),
  birthday(
    title: 'Birthday message',
    settingKey: 'birthday_message_template',
    variables: ['customer_name', 'offer', 'offer_expiry', 'parlour_name'],
    standardText: '''Happy Birthday, {customer_name}! 🎂

Wishing you a wonderful day and a beautiful year ahead.

🎁 Your birthday gift: {offer}
Valid until {offer_expiry}

With love,
{parlour_name}''',
  ),
  diwali(
    title: 'Diwali message',
    settingKey: 'diwali_message_template',
    variables: ['customer_name', 'parlour_name'],
    standardText: '''Happy Diwali, {customer_name}! 🪔

May your year be full of light and joy.

Let us help you shine this festive season. Book early to choose your time.

With love,
{parlour_name}''',
  ),
  karvaChauth(
    title: 'Karva Chauth message',
    settingKey: 'karva_chauth_message_template',
    variables: ['customer_name', 'parlour_name'],
    standardText: '''Happy Karva Chauth, {customer_name}! 🌙

We would love to help you get ready, with mehndi, make-up and more. Book early to choose your time.

With love,
{parlour_name}''',
  ),
  newYear(
    title: 'New Year message',
    settingKey: 'new_year_message_template',
    variables: ['customer_name', 'parlour_name'],
    standardText: '''Happy New Year, {customer_name}! 🎉

Thank you for being with us. We look forward to welcoming you again soon.

With love,
{parlour_name}''',
  ),
  wedding(
    title: 'Wedding season message',
    settingKey: 'wedding_message_template',
    variables: ['customer_name', 'parlour_name'],
    standardText: '''Hi {customer_name} 😊

Wedding season is here! 💍 Whether it is your big day or you are a guest, we would love to help you look your best. Contact us to book your time.

With love,
{parlour_name}''',
  ),
  review(
    title: 'Review request',
    settingKey: 'review_message_template',
    variables: ['customer_name', 'review_link', 'parlour_name'],
    standardText: '''Hi {customer_name} 😊

Thank you for visiting us. If you have a minute, we would be grateful for a Google review:

{review_link}

Thank you,
{parlour_name}''',
  ),
  appointment(
    title: 'Appointment message',
    settingKey: 'appointment_message_template',
    variables: [
      'customer_name',
      'appointment_date',
      'appointment_time',
      'services',
      'parlour_name',
    ],
    standardText: '''Hi {customer_name} 😊

Your appointment is booked.

📅 {appointment_date}
🕒 {appointment_time}
💇 {services}

If you need to change it, please let us know.

Thank you,
{parlour_name}''',
  );

  const MessageTemplate({
    required String title,
    required this.settingKey,
    required this.variables,
    required String standardText,
  }) : recordedAs = title,
       // ignore: prefer_initializing_formals, so that it is called standardText above
       _standardText = standardText;

  /// The title in English. Sent messages are recorded with it, so it stays the
  /// same in every language.
  final String recordedAs;
  String get title => tr(recordedAs);
  final String settingKey;
  final List<String> variables;

  /// Used until the user writes their own.
  String get standardText => tr(_standardText);
  final String _standardText;

  /// Festival and season messages, sent to any customer.
  static const campaigns = [diwali, karvaChauth, newYear, wedding];

  static final _variable = RegExp(r'\{(\w+)\}');

  /// Replaces each `{name}` in [template] that has a value. Text inside the
  /// values is left as it is.
  static String fill(String template, Map<String, String> values) =>
      template.replaceAllMapped(_variable, (m) => values[m[1]] ?? m[0]!);
}
