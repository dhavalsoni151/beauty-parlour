/// A message the user can reword in the app. `{…}` parts are filled in for each
/// customer.
enum MessageTemplate {
  paymentDue(
    title: 'Payment reminder message',
    settingKey: 'payment_message_template',
    variables: ['customer_name', 'amount_due', 'visit_date', 'parlour_name'],
    standardText: '''Hi {customer_name} 😊

This is a gentle reminder that {amount_due} is due for your visit on {visit_date}.

If you have already paid, please ignore this message.

Thank you,
{parlour_name}''',
  );

  const MessageTemplate({
    required this.title,
    required this.settingKey,
    required this.variables,
    required this.standardText,
  });

  final String title;
  final String settingKey;
  final List<String> variables;

  /// Used until the user writes their own.
  final String standardText;

  static final _variable = RegExp(r'\{(\w+)\}');

  /// Replaces each `{name}` in [template] that has a value. Text inside the
  /// values is left as it is.
  static String fill(String template, Map<String, String> values) =>
      template.replaceAllMapped(_variable, (m) => values[m[1]] ?? m[0]!);
}
