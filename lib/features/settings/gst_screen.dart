import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/models/gst.dart';
import '../../core/providers/settings_provider.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/bill_math.dart';
import '../../core/utils/formatters.dart';
import '../../shared/widgets/design.dart';
import '../../shared/widgets/load_and_save.dart';

/// Turns GST invoices on, and sets the number and rates on them.
class GstScreen extends StatefulWidget {
  const GstScreen({super.key});

  @override
  State<GstScreen> createState() => _GstScreenState();
}

class _GstScreenState extends State<GstScreen> {
  final _formKey = GlobalKey<FormState>();
  late final _settings = context.read<SettingsProvider>();
  late final _old = _settings.gst;
  late var _isOn = _old.isOn;
  late final _number = TextEditingController(text: _old.number);
  late final _serviceRate = TextEditingController(text: plainNumber(_old.serviceRate));
  late final _productRate = TextEditingController(text: plainNumber(_old.productRate));
  late final _prefix = TextEditingController(text: _old.prefix);
  late final _code = TextEditingController(text: _old.serviceCode);
  bool _isSaving = false;

  @override
  void dispose() {
    for (final c in [_number, _serviceRate, _productRate, _prefix, _code]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (_isSaving || (_isOn && !_formKey.currentState!.validate())) return;
    setState(() => _isSaving = true);
    final saved = await trySave(
      context,
      () => _settings.saveGst({
        GstSettings.onKey: '$_isOn',
        if (_isOn) ...{
          GstSettings.numberKey: _number.text.trim(),
          GstSettings.serviceRateKey: _serviceRate.text,
          GstSettings.productRateKey: _productRate.text,
          GstSettings.prefixKey: _prefix.text.trim(),
          GstSettings.serviceCodeKey: _code.text.trim(),
        },
      }),
    );
    if (!mounted) return;
    setState(() => _isSaving = false);
    if (!saved) return;
    showMessage(context, _isOn ? 'New bills are GST invoices' : 'GST is off');
    Navigator.pop(context);
  }

  Widget _rate(TextEditingController controller, String label, String helper) => TextFormField(
        controller: controller,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        inputFormatters: [percentInputFormatter],
        decoration: InputDecoration(
            labelText: label, suffixText: '%', helperText: helper, helperMaxLines: 3),
        validator: (v) => double.tryParse(v!) == null ? 'Enter the rate, or 0' : null,
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('GST Invoices')),
        bottomNavigationBar: BottomActionBar(
          button: ElevatedButton(
            onPressed: _isSaving ? null : _save,
            child: Text(_isSaving ? 'Saving...' : 'Save'),
          ),
        ),
        body: Form(
          key: _formKey,
          child: ListView(padding: const EdgeInsets.all(AppSpace.l), children: [
            const Notice(
              'Only for a parlour that is registered for GST. Ask your accountant to check the '
              'rates and a sample invoice before you use it.',
              tone: NoticeTone.warning,
            ),
            const SizedBox(height: AppSpace.l),
            AppCard(divided: true, children: [
              SwitchListTile(
                title: const Text('Make GST Invoices'),
                subtitle: const Text('Older bills stay as they are'),
                value: _isOn,
                onChanged: (on) => setState(() => _isOn = on),
              ),
            ]),
            if (_isOn) ...[
              const SizedBox(height: AppSpace.xl),
              TextFormField(
                controller: _number,
                autocorrect: false,
                textCapitalization: TextCapitalization.characters,
                inputFormatters: [
                  TextInputFormatter.withFunction(
                      (_, v) => v.copyWith(text: v.text.toUpperCase())),
                  FilteringTextInputFormatter.allow(RegExp('[0-9A-Z]')),
                  LengthLimitingTextInputFormatter(15),
                ],
                decoration: const InputDecoration(labelText: 'Your GSTIN *'),
                validator: (v) => isGstNumber(v!) ? null : 'Check the number: it has 15 characters',
              ),
              const SizedBox(height: AppSpace.m),
              _rate(_serviceRate, 'GST on Services', 'Included in your prices, not added to them'),
              const SizedBox(height: AppSpace.m),
              _rate(_productRate, 'GST on Products', 'A product can have a rate of its own'),
              const SizedBox(height: AppSpace.m),
              TextFormField(
                controller: _code,
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(6),
                ],
                decoration: const InputDecoration(
                    labelText: 'SAC Code of Services (Optional)',
                    helperText: '9997 stands for beauty services'),
              ),
              const SizedBox(height: AppSpace.m),
              TextFormField(
                controller: _prefix,
                autocorrect: false,
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp('[0-9A-Za-z]')),
                  LengthLimitingTextInputFormatter(4),
                ],
                decoration: InputDecoration(
                  labelText: 'Invoice Numbers Start With *',
                  helperText: 'Such as ${invoiceNumber('INV', financialYear(DateTime.now()), 1)}. '
                      'Use other letters on each phone, and if you already made invoices '
                      'elsewhere this year, so that no number is used twice.',
                  helperMaxLines: 5,
                ),
                validator: (v) => v!.trim().isEmpty ? 'Enter 1 to 4 letters or numbers' : null,
              ),
            ],
          ]),
        ),
      );
}
