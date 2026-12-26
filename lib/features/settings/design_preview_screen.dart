import 'package:flutter/material.dart';

import '../../core/models/appointment_models.dart';
import '../../core/models/visit_models.dart';
import '../../core/theme/app_theme.dart';
import '../../shared/widgets/app_widgets.dart';
import '../../shared/widgets/design.dart';

/// Every component in its different states, for checking the design. Reached
/// from Settings in debug builds only.
class DesignPreviewScreen extends StatefulWidget {
  const DesignPreviewScreen({super.key});

  @override
  State<DesignPreviewScreen> createState() => _DesignPreviewScreenState();
}

class _DesignPreviewScreenState extends State<DesignPreviewScreen> {
  var _chip = 0;
  var _on = true;

  void _nothing() {}

  @override
  Widget build(BuildContext context) {
    final sections = <String, List<Widget>>{
      'Text': const [
        Text('Amount', style: AppText.amount),
        Text('Title', style: AppText.title),
        Text('Heading', style: AppText.heading),
        Text('Row', style: AppText.row),
        Text('Body', style: AppText.body),
        Text('Label', style: AppText.label),
        Text('Strong label', style: AppText.labelStrong),
      ],
      'Buttons': [
        Wrap(spacing: 8, runSpacing: 8, children: [
          ElevatedButton(onPressed: _nothing, child: const Text('Main')),
          const ElevatedButton(onPressed: null, child: Text('Off')),
          OutlinedButton(onPressed: _nothing, child: const Text('Second')),
          TextButton(onPressed: _nothing, child: const Text('Link')),
        ]),
      ],
      'Choices': [
        Wrap(spacing: 8, children: [
          for (final (i, label) in ['Cash', 'UPI', 'Card'].indexed)
            ChoiceChip(
              label: Text(label),
              selected: _chip == i,
              onSelected: (_) => setState(() => _chip = i),
            ),
        ]),
        SwitchListTile(
          title: const Text('Switch'),
          value: _on,
          onChanged: (on) => setState(() => _on = on),
        ),
      ],
      'Fields': const [
        TextField(decoration: InputDecoration(labelText: 'Name')),
        TextField(
          decoration: InputDecoration(labelText: 'Price', errorText: 'Enter whole rupees'),
        ),
        AppSearchBar(hint: 'Search', onChanged: _ignore),
      ],
      'Cards and rows': [
        AppCard(divided: true, children: [
          AppRow(
            leading: const InitialsAvatar('Asha Verma'),
            title: 'Asha Verma',
            subtitle: 'Last visit 27 Dec',
            onTap: _nothing,
          ),
          const AppRow(title: 'Haircut', trailing: Text('₹300', style: AppText.row)),
          const Notice('Allergy: Ammonia', tone: NoticeTone.problem, rounded: false),
        ]),
        const AppCard(children: [
          ValueRow('Paid', '₹250', color: AppColors.success),
          ValueRow('Total', '₹500', isTotal: true),
          SizedBox(height: 8),
          Figures([('Visits', '4'), ('Paid', '₹2,100'), ('Pending', '₹2,800')],
              colors: {2: AppColors.error}),
        ]),
        const StatCard(
            title: 'Collected',
            value: '₹3,000',
            icon: Icons.payments_rounded,
            color: AppColors.success),
      ],
      'Notices': [for (final tone in NoticeTone.values) Notice(tone.name, tone: tone)],
      'Statuses': [
        for (final status in PaymentStatus.values) PaymentStatusBadge(status: status),
        for (final status in AppointmentStatus.values) AppointmentStatusBadge(status: status),
      ],
      'Sheets and dialogs': [
        Wrap(spacing: 8, children: [
          OutlinedButton(
            onPressed: () => showAppSheet<void>(context,
                title: 'Sheet', builder: (_) => const Text('Its content', style: AppText.body)),
            child: const Text('Open Sheet'),
          ),
          OutlinedButton(
            onPressed: () => ConfirmDialog.show(context,
                title: 'Dialog', message: 'Its message', confirmLabel: 'Confirm'),
            child: const Text('Open Dialog'),
          ),
        ]),
      ],
    };
    return Scaffold(
      appBar: AppBar(title: const Text('Design Preview')),
      bottomNavigationBar: BottomActionBar(
        label: '2 services',
        value: '₹2,100',
        button: ElevatedButton(onPressed: _nothing, child: const Text('Continue')),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          for (final MapEntry(key: name, value: parts) in sections.entries) ...[
            Text(name, style: AppText.heading),
            const SizedBox(height: 8),
            for (final part in parts) ...[part, const SizedBox(height: 8)],
            const SizedBox(height: 16),
          ],
        ],
      ),
    );
  }
}

void _ignore(String _) {}
