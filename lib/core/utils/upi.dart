/// Whether [id] looks like a UPI ID, such as name@okbank. Only a payment shows
/// whether it exists.
bool isUpiId(String id) => RegExp(r'^[a-zA-Z0-9._-]{2,256}@[a-zA-Z][a-zA-Z0-9.-]{1,63}$').hasMatch(id);

/// The link in a payment QR code. The customer's UPI app opens with the payee,
/// the amount and the note filled in.
String upiLink({
  required String id,
  required String payee,
  required double amount,
  required String note,
}) =>
    // Spaces must be %20: some UPI apps show a "+" as it is.
    'upi://pay?pa=$id&pn=${Uri.encodeComponent(payee)}'
    '&am=${amount.toStringAsFixed(2)}&cu=INR&tn=${Uri.encodeComponent(note)}';
