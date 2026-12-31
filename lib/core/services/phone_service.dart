import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Opens the phone's own contact picker, dialler and WhatsApp. The Android side
/// is in MainActivity.kt. None of it needs a permission: the picker shares only
/// the contact the user taps.
class PhoneService {
  static const _channel = MethodChannel('beauty_parlour/phone');

  /// The contact the user picked, or null if they went back.
  Future<({String name, String phone})?> pickContact() async {
    final contact = await _channel.invokeMapMethod<String, String>('pickContact');
    if (contact == null) return null;
    return (name: contact['name'] ?? '', phone: contact['phone'] ?? '');
  }

  /// Shows [phone] in the dialler, where the user starts the call. Returns false
  /// when this device can't make calls.
  Future<bool> dial(String phone) async =>
      await _channel.invokeMethod<bool>('dial', phone) ?? false;

  /// Opens the WhatsApp chat with [phone], which must come from
  /// [whatsAppNumber]. With [business], WhatsApp Business is tried first, and
  /// otherwise last. Returns false when neither is installed.
  Future<bool> openWhatsApp(String phone, {required bool business}) async =>
      await _channel.invokeMethod<bool>('openWhatsApp', {'phone': phone, 'business': business}) ??
      false;

  /// Opens the WhatsApp chat with [phone], as typed for the customer, with
  /// [text], [pdf] or both ready to send. Returns false when that isn't possible, so
  /// that it can be shared another way. For [business] see [openWhatsApp].
  Future<bool> sendOnWhatsApp(String? phone,
      {required bool business, String? text, Uint8List? pdf, String? pdfName}) async {
    final number = whatsAppNumber(phone ?? '');
    if (number == null) return false;
    try {
      return await _channel.invokeMethod<bool>('sendOnWhatsApp', {
            'phone': number,
            'business': business,
            'text': ?text,
            'pdf': ?pdf,
            'pdfName': ?pdfName,
          }) ??
          false;
    } catch (e) {
      debugPrint('Opening the WhatsApp chat failed: $e');
      return false;
    }
  }

  /// [phone] as WhatsApp needs it: digits only, with a country code. A number
  /// without one is taken as Indian. Null when it can't be a full number.
  static String? whatsAppNumber(String phone) {
    var digits = phone.replaceAll(RegExp(r'\D'), '');
    var hasCountryCode = phone.trim().startsWith('+');
    if (!hasCountryCode && digits.startsWith('00')) {
      digits = digits.substring(2);
      hasCountryCode = true;
    }
    if (hasCountryCode) return digits.length >= 8 && digits.length <= 15 ? digits : null;
    if (digits.length == 11 && digits.startsWith('0')) digits = digits.substring(1);
    if (digits.length == 10) return '91$digits';
    return digits.length == 12 && digits.startsWith('91') ? digits : null;
  }
}
