import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/l10n/l10n.dart';
import '../../core/models/visit_models.dart';
import '../../core/providers/settings_provider.dart';
import '../../core/theme/app_theme.dart';
import '../../shared/widgets/design.dart';
import '../../shared/widgets/load_and_save.dart';
import 'branding_screen.dart';
import 'upi_id_dialog.dart';

/// How customers usually pay: the default method, the UPI ID and the parlour's
/// own QR code. Each change is saved at once.
class PaymentSettings extends StatelessWidget {
  const PaymentSettings({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsProvider>();
    return AppCard(divided: true, children: [
      Padding(
        padding: const EdgeInsets.all(AppSpace.l),
        child: DropdownButtonFormField<PaymentMethod>(
          initialValue: settings.defaultPaymentMethod,
          isExpanded: true,
          decoration: InputDecoration(
            labelText: tr('Default Payment Method'),
            helperText: tr('Already chosen when you make a bill or receive money'),
            helperMaxLines: 2,
          ),
          items: [
            for (final m in PaymentMethodX.all) DropdownMenuItem(value: m, child: Text(m.label)),
          ],
          onChanged: (m) => trySave(context, () => settings.setDefaultPaymentMethod(m!),
              failure: tr('The payment method could not be saved. Please try again.')),
        ),
      ),
      AppRow(
        leading: Icon(Icons.qr_code_2_rounded, color: context.colors.textSecondary),
        title: tr('UPI ID'),
        subtitle: settings.upiId.isEmpty
            ? tr('Set it to show customers a code with the amount filled in')
            : settings.upiId,
        onTap: () => showUpiIdDialog(context),
      ),
      _codeImage(context, settings),
    ]);
  }

  /// The parlour's own QR code, used when there is no UPI ID.
  Widget _codeImage(BuildContext context, SettingsProvider settings) {
    final image = settings.paymentCodeImage;
    return Padding(
      padding: const EdgeInsets.all(AppSpace.l),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            settings.upiId.isEmpty
                ? tr('Or add the image of your own QR code. Customers scan it and type '
                    'the amount themselves.')
                : tr('The image is used only when no UPI ID is set.'),
            style: context.text.label,
          ),
          const SizedBox(height: AppSpace.m),
          if (image != null) ...[
            // On white, so that phones can read it on a dark screen too.
            Center(
              child: ColoredBox(
                color: Colors.white,
                child: Image.memory(image,
                    semanticLabel: tr('Payment QR code'), height: 180, fit: BoxFit.contain),
              ),
            ),
            const SizedBox(height: AppSpace.m),
          ],
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _addCodeImage(context, settings),
                  icon: const Icon(Icons.qr_code_scanner_rounded, size: 18),
                  label: Text(image == null ? tr('Add Payment Code Image') : tr('Replace Image')),
                ),
              ),
              if (image != null) ...[
                const SizedBox(width: AppSpace.s),
                IconButton(
                  onPressed: () => trySave(context, settings.clearPaymentCodeImage,
                      failure: tr('The image could not be removed. Please try again.')),
                  icon: const Icon(Icons.delete_outline_rounded),
                  tooltip: tr('Remove'),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _addCodeImage(BuildContext context, SettingsProvider settings) async {
    var added = false;
    await trySave(context, () async {
      final bytes = await pickImageFile();
      if (bytes == null) return;
      await settings.setPaymentCodeImage(bytes);
      added = true;
    }, failure: tr('The image could not be added. Please try again.'));
    if (added && context.mounted) {
      showMessage(context, tr('Payment code image added'));
    }
  }
}
