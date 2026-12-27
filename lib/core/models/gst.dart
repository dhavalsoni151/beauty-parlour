import '../utils/formatters.dart';

/// How a parlour charges GST. Prices already include it, so it never changes
/// what a customer pays; bills only show the tax inside their total.
class GstSettings {
  static const onKey = 'gst_on';
  static const numberKey = 'gst_number';
  static const serviceRateKey = 'gst_service_rate';
  static const productRateKey = 'gst_product_rate';
  static const prefixKey = 'gst_invoice_prefix';
  static const serviceCodeKey = 'gst_service_code';

  /// Off until the parlour turns it on.
  final bool isOn;

  /// The parlour's GSTIN.
  final String number;

  /// In percent. A product can have a rate of its own.
  final double serviceRate;
  final double productRate;

  /// Starts every invoice number.
  final String prefix;

  /// The SAC code of the services, or empty to leave it out.
  final String serviceCode;

  GstSettings.from(Map<String, String> settings)
      : isOn = settings[onKey] == 'true' && isGstNumber(settings[numberKey] ?? ''),
        number = settings[numberKey] ?? '',
        serviceRate = double.tryParse(settings[serviceRateKey] ?? '') ?? 5,
        productRate = double.tryParse(settings[productRateKey] ?? '') ?? 18,
        prefix = settings[prefixKey] ?? 'INV',
        serviceCode = settings[serviceCodeKey] ?? '9997';
}

/// Whether [text] is a possible GSTIN. Its last character is worked out from
/// the others, so most typing mistakes are found.
bool isGstNumber(String text) {
  if (!RegExp(r'^\d{2}[A-Z]{5}\d{4}[A-Z][1-9A-Z]Z[0-9A-Z]$').hasMatch(text)) return false;
  const digits = '0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ';
  var sum = 0;
  for (var i = 0; i < 14; i++) {
    final product = digits.indexOf(text[i]) * (i.isEven ? 1 : 2);
    sum += product ~/ 36 + product % 36;
  }
  return digits[(36 - sum % 36) % 36] == text[14];
}

/// The financial year of [date], which starts in April: 2026 for 2026-27.
int financialYear(DateTime date) => date.month >= 4 ? date.year : date.year - 1;

/// Such as `INV/26-27/0001`. GST allows 16 characters.
String invoiceNumber(String prefix, int year, int sequence) {
  String two(int y) => (y % 100).toString().padLeft(2, '0');
  return '$prefix/${two(year)}-${two(year + 1)}/${sequence.toString().padLeft(4, '0')}';
}

/// The part of a bill taxed at one [rate], and the tax inside it. Half goes to
/// the country and half to the state.
class GstPart {
  final double rate;
  final double total;

  /// Central tax; the state tax is the same.
  final double cgst;

  GstPart(this.rate, this.total) : cgst = _paise(total * rate / (100 + rate) / 2);

  double get sgst => cgst;
  double get tax => cgst + sgst;
  double get taxable => _paise(total - tax);
  String get rateLabel => '${plainNumber(rate)}%';
  String get halfLabel => '${plainNumber(rate / 2)}%';
}

double _paise(double amount) => (amount * 100).round() / 100;

/// The tax inside a bill of [finalTotal], from the rate and amount of each line.
/// Whatever was taken off the whole bill is shared out over its lines.
List<GstPart> gstParts(Iterable<(double rate, double amount)> lines, double finalTotal) {
  final byRate = <double, double>{};
  for (final (rate, amount) in lines) {
    byRate[rate] = (byRate[rate] ?? 0) + amount;
  }
  final rates = byRate.keys.toList()..sort();
  final all = byRate.values.fold(0.0, (sum, v) => sum + v);
  if (all <= 0) return const [];
  final parts = <GstPart>[];
  var left = finalTotal;
  for (final rate in rates) {
    final share = rate == rates.last ? _paise(left) : _paise(finalTotal * byRate[rate]! / all);
    left -= share;
    parts.add(GstPart(rate, share));
  }
  return parts;
}

/// One bill with an invoice number, for the GST report.
class GstInvoice {
  final int visitId;
  final String number;
  final String date;
  final String customer;

  /// Its number stays used, but it counts for nothing.
  final bool isCancelled;
  final List<GstPart> parts;
  const GstInvoice(
      this.visitId, this.number, this.date, this.customer, this.isCancelled, this.parts);
}

/// What [invoices] come to for each rate, lowest first.
List<({String rate, String half, double taxable, double cgst, double total})> gstByRate(
    List<GstInvoice> invoices) {
  final parts = [
    for (final i in invoices)
      if (!i.isCancelled) ...i.parts,
  ];
  final rates = {for (final p in parts) p.rate}.toList()..sort();
  double sum(double rate, double Function(GstPart) of) =>
      _paise(parts.where((p) => p.rate == rate).fold(0.0, (t, p) => t + of(p)));
  return [
    for (final rate in rates)
      (
        rate: '${plainNumber(rate)}%',
        half: '${plainNumber(rate / 2)}%',
        taxable: sum(rate, (p) => p.taxable),
        cgst: sum(rate, (p) => p.cgst),
        total: sum(rate, (p) => p.total),
      ),
  ];
}
