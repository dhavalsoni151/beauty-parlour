import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/database/daos/reminder_dao.dart';
import '../../core/l10n/l10n.dart';
import '../../core/models/app_feature.dart';
import '../../core/models/message_template.dart';
import '../../core/models/reminder_models.dart';
import '../../core/providers/category_provider.dart';
import '../../core/providers/reminder_provider.dart';
import '../../core/providers/settings_provider.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../shared/utils/whatsapp_share.dart';
import '../../shared/widgets/app_widgets.dart';
import '../../shared/widgets/load_and_save.dart';
import '../../shared/widgets/message_template_dialog.dart';
import '../../shared/widgets/design.dart';

class RemindersScreen extends StatefulWidget {
  const RemindersScreen({super.key});

  @override
  State<RemindersScreen> createState() => _RemindersScreenState();
}

class _RemindersScreenState extends State<RemindersScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      context.read<CategoryProvider>().loadCategories();
      final provider = context.read<ReminderProvider>();
      await provider.loadSettings();
      if (mounted) await provider.search();
    });
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ReminderProvider>();
    final selected = provider.selectedCount;
    return Scaffold(
      appBar: AppBar(
        title: Text(tr('Reminders')),
        actions: [
          PopupMenuButton<void>(
              tooltip: tr('More'),
            itemBuilder: (_) => [
              PopupMenuItem(
                  onTap: () => context.push('/lost-customers'),
                  child: Text(tr('Lost Regular Customers'))),
              PopupMenuItem(
                  onTap: () => context.push('/campaigns'), child: Text(tr('Festival Messages'))),
              PopupMenuItem(onTap: _openSettingsSheet, child: Text(tr('Reminder Settings'))),
            ],
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppSpace.l),
        children: [
          _buildFilterRow(provider),
          const SizedBox(height: AppSpace.m),
          if (provider.isLoading && provider.candidates.isEmpty)
            const LoadingRows()
          else if (provider.loadFailed)
            LoadError(onRetry: provider.retry)
          else if (provider.hasSearched && provider.candidates.isEmpty)
            EmptyState(
              title: tr('No One to Remind'),
              subtitle: provider.showNeverVisited
                  ? tr('Every customer has visited at least once.')
                  : tr('No customers match right now. Change the filter to see more.'),
              icon: Icons.check_circle_rounded,
            )
          else if (provider.hasSearched) ...[
            _buildSelectAll(provider),
            for (final c in provider.candidates)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpace.s),
                child: _CustomerCard(
                  key: ValueKey(c.customer.id),
                  candidate: c,
                  selected: provider.selectedIds.contains(c.customer.id),
                  onToggle: () => provider.toggleSelect(c.customer.id),
                  onWhatsApp: () => _remind([c]),
                ),
              ),
          ],
        ],
      ),
      bottomNavigationBar: selected == 0
          ? null
          : BottomActionBar(
              label: tr('Selected'),
              value: selected == 1 ? tr('1 customer') : tr('{count} customers', {'count': selected}),
              button: ElevatedButton(
                onPressed: () => _remindSelected(provider),
                child: Text(tr('Send Reminders')),
              ),
            ),
    );
  }

  /// Says who is listed, and opens the filter.
  Widget _buildFilterRow(ReminderProvider provider) {
    final category = context
        .watch<CategoryProvider>()
        .categories
        .where((c) => c.id == provider.categoryId)
        .firstOrNull;
    return AppCard(
      padding: EdgeInsets.zero,
      onTap: _openFilterSheet,
      children: [
        AppRow(
          leading: Icon(Icons.tune_rounded, color: context.colors.textSecondary),
          title: provider.showNeverVisited
              ? tr('Customers with no visit')
              : tr('Not visited for {daysSinceVisit} days or more',
                  {'daysSinceVisit': provider.daysSinceVisit}),
          subtitle: provider.showNeverVisited
              ? null
              : [
                  if (provider.minAmount > 0)
                    tr('Last bill {minAmount} or more',
                        {'minAmount': AppFormatters.formatCurrency(provider.minAmount)}),
                  ?category?.name,
                  if (provider.packageUsed case final bool used)
                    used ? tr('Used a package') : tr('No package'),
                  tr('or due for a service'),
                ].join(', '),
          trailing: Text(tr('Change'), style: context.text.row.copyWith(color: context.brandColor)),
        ),
      ],
    );
  }

  Widget _buildSelectAll(ReminderProvider provider) {
    void toggle() => provider.allSelected ? provider.clearSelection() : provider.selectAll();
    return Row(
      children: [
        Expanded(
          child: Text(
            provider.candidates.length == 1
                ? tr('1 customer')
                : tr('{count} customers', {'count': provider.candidates.length}),
            style: context.text.heading,
          ),
        ),
        TextButton(
          onPressed: toggle,
          child: Text(provider.allSelected ? tr('Clear Selection') : tr('Select All')),
        ),
      ],
    );
  }

  Future<void> _openFilterSheet() => showAppSheet<void>(
        context,
        title: tr('Who to List'),
        builder: (_) => const _FilterSheet(),
      );

  // ── Messages ──────────────────────────────────────────────────────────────

  static String get _notRecorded => tr('This contact could not be recorded, so the customer '
      'may be suggested again.');

  Future<void> _remindSelected(ReminderProvider provider) async {
    await _remind(provider.selectedCandidates);
    if (!mounted) return;
    provider.clearSelection();
    provider.search(); // Those contacted leave the list.
  }

  /// Shows the message for each customer in turn. Skip goes on to the next;
  /// closing the sheet stops. Nothing is sent by itself.
  Future<void> _remind(List<ReminderCandidate> customers) async {
    final provider = context.read<ReminderProvider>();
    final settings = context.read<SettingsProvider>();
    Future<void> record(ReminderCandidate c, ReminderStatus status) =>
        trySave(context, () => provider.recordActivity(c, status), failure: _notRecorded);

    for (final (i, c) in customers.indexed) {
      await record(c, ReminderStatus.previewed);
      if (!mounted) return;
      var skipped = false;
      final message = await showMessageSheet(
        context,
        title: tr('Message for {customer}', {'customer': c.customer.name}),
        subtitle: [
          if (customers.length > 1) tr('Customer {i} of {customers}',
              {'i': i + 1, 'customers': customers.length}),
          if ((c.customer.phone ?? '').isNotEmpty) c.customer.phone!,
        ].join(', ').orNull,
        message: provider.renderMessage(c, settings: settings),
        cancelLabel: tr('Skip'),
        onCancel: () => skipped = true,
      );
      if (!mounted) return;
      if (skipped) {
        await record(c, ReminderStatus.dismissed);
      } else if (message == null) {
        return;
      } else {
        await record(c, ReminderStatus.opened);
        if (!mounted) return;
        await trySave(
            context,
            () => SharePlus.instance.share(ShareParams(text: message, subject: tr('Reminder'))),
            failure: tr('The message could not be shared. Please try again.'));
      }
      if (!mounted) return;
    }
  }

  // ── Settings ──────────────────────────────────────────────────────────────

  void _openSettingsSheet() {
    final provider = context.read<ReminderProvider>();
    final suppressCtrl = TextEditingController(text: '${provider.suppressWithinDays}');
    final templateCtrl = TextEditingController(text: provider.messageTemplate);
    showAppSheet<void>(
      context,
      title: tr('Reminder Settings'),
      builder: (ctx) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: suppressCtrl,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: InputDecoration(
                  labelText: tr('Hide customers reminded in the last'),
                  helperText: tr('Enter 0 to always show everyone'),
                  suffixText: tr('Days'),
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: templateCtrl,
                minLines: 6,
                maxLines: 12,
                decoration: InputDecoration(
                  labelText: tr('Message template'),
                  helperText:
                      tr('Variables: {customer_name} {days_since_visit} {last_visit_date} {visit_amount} {services} {parlour_name}'),
                  alignLabelWithHint: true,
                ),
              ),
              TextButton(
                onPressed: () => showMessageTemplateDialog(ctx, MessageTemplate.serviceDue),
                child: Text(tr('Edit Message for a Due Service')),
              ),
              const SizedBox(height: 16),
              ElevatedButton(
                  onPressed: () async {
                    final saved = await trySave(ctx, () async {
                      final days = int.tryParse(suppressCtrl.text.trim()) ?? 15;
                      await provider.setSuppressWithinDays(days);
                      final template = templateCtrl.text.trim();
                      if (template.isNotEmpty) {
                        await provider.setMessageTemplate(template);
                      }
                    });
                    if (!saved) return;
                    if (ctx.mounted) Navigator.pop(ctx);
                    provider.search();
                  },
                  child: Text(tr('Save')),
              ),
            ],
          ),
    );
  }
}


extension on String {
  String? get orNull => isEmpty ? null : this;
}

/// The days, amount and other choices. They take effect with Show Customers.
class _FilterSheet extends StatefulWidget {
  const _FilterSheet();

  @override
  State<_FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends State<_FilterSheet> {
  late final _provider = context.read<ReminderProvider>();
  late final _days = TextEditingController(text: '${_provider.daysSinceVisit}');
  late final _amount = TextEditingController(text: _provider.minAmount.toStringAsFixed(0));
  late bool _neverVisited = _provider.showNeverVisited;
  late int? _categoryId = _provider.categoryId;
  late bool? _packageUsed = _provider.packageUsed;
  late ReminderSort _sort = _provider.sort;

  @override
  void dispose() {
    _days.dispose();
    _amount.dispose();
    super.dispose();
  }

  void _show() {
    _provider
      ..setDaysSinceVisit(int.tryParse(_days.text) ?? _provider.daysSinceVisit)
      ..setMinAmount(double.tryParse(_amount.text) ?? 0)
      ..setCategory(_categoryId)
      ..setPackageUsed(_packageUsed)
      ..setSort(_sort)
      ..setShowNeverVisited(_neverVisited); // Also searches.
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final categories = context.watch<CategoryProvider>().categories;
    const gap = SizedBox(height: AppSpace.m);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SegmentedButton<bool>(
          showSelectedIcon: false,
          segments: [
            ButtonSegment(value: false, label: Text(tr('Have Visited'))),
            ButtonSegment(value: true, label: Text(tr('No Visit Yet'))),
          ],
          selected: {_neverVisited},
          onSelectionChanged: (v) => setState(() => _neverVisited = v.first),
        ),
        if (!_neverVisited) ...[
          gap,
          _number(_days, tr('Days since the last visit'), const [15, 25, 30, 45, 60, 90],
              (v) => tr('{v} days', {'v': v})),
          gap,
          _number(_amount, tr('Last bill, at least (₹)'), const [0, 300, 500, 1000],
              (v) => v == 0 ? tr('Any') : AppFormatters.formatCurrency(v.toDouble())),
          gap,
          DropdownButtonFormField<int?>(
            initialValue: _categoryId,
            isExpanded: true,
            decoration: InputDecoration(labelText: tr('Category')),
            items: [
              DropdownMenuItem<int?>(value: null, child: Text(tr('All'))),
              for (final c in categories)
                DropdownMenuItem<int?>(
                    value: c.id, child: Text(c.name, overflow: TextOverflow.ellipsis)),
            ],
            onChanged: (v) => _categoryId = v,
          ),
          if (context.shows(AppFeature.packages)) ...[
            gap,
            DropdownButtonFormField<bool?>(
              initialValue: _packageUsed,
              isExpanded: true,
              decoration: InputDecoration(labelText: tr('Package')),
              items: [
                DropdownMenuItem<bool?>(value: null, child: Text(tr('All'))),
                DropdownMenuItem<bool?>(value: true, child: Text(tr('Used a package'))),
                DropdownMenuItem<bool?>(value: false, child: Text(tr('No package'))),
              ],
              onChanged: (v) => _packageUsed = v,
            ),
          ],
          gap,
          DropdownButtonFormField<ReminderSort>(
            initialValue: _sort,
            isExpanded: true,
            decoration: InputDecoration(labelText: tr('Order')),
            items: [
              DropdownMenuItem(value: ReminderSort.daysDesc, child: Text(tr('Longest away first'))),
              DropdownMenuItem(value: ReminderSort.dateAsc, child: Text(tr('Oldest visit first'))),
              DropdownMenuItem(value: ReminderSort.amountDesc, child: Text(tr('Highest bill first'))),
              DropdownMenuItem(value: ReminderSort.nameAsc, child: Text(tr('Name (A–Z)'))),
            ],
            onChanged: (v) => _sort = v ?? _sort,
          ),
          gap,
          Text(
            tr('Services with their own return time are listed when they are due, '
            'whatever the days and amount.'),
            style: context.text.label,
          ),
        ],
        const SizedBox(height: AppSpace.l),
        ElevatedButton(onPressed: _show, child: Text(tr('Show Customers'))),
      ],
    );
  }

  Widget _number(TextEditingController controller, String label, List<int> choices,
          String Function(int) labelOf) =>
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: controller,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: InputDecoration(labelText: label),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: AppSpace.s),
          Wrap(
            spacing: AppSpace.s,
            runSpacing: AppSpace.s,
            children: [
              for (final v in choices)
                ChoiceChip(
                  label: Text(labelOf(v)),
                  selected: controller.text == '$v',
                  onSelected: (_) => setState(() => controller.text = '$v'),
                ),
            ],
          ),
        ],
      );
}

/// Who, why now, and what they had last time.
class _CustomerCard extends StatefulWidget {
  final ReminderCandidate candidate;
  final bool selected;
  final VoidCallback onToggle;
  final VoidCallback onWhatsApp;

  const _CustomerCard({
    super.key,
    required this.candidate,
    required this.selected,
    required this.onToggle,
    required this.onWhatsApp,
  });

  @override
  State<_CustomerCard> createState() => _CustomerCardState();
}

class _CustomerCardState extends State<_CustomerCard> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final c = widget.candidate;
    return AppCard(
      padding: const EdgeInsets.fromLTRB(AppSpace.xs, AppSpace.s, AppSpace.l, AppSpace.xs),
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Checkbox(
              value: widget.selected,
              semanticLabel: tr('Select {customer}', {'customer': c.customer.name}),
              onChanged: (_) => widget.onToggle(),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(top: AppSpace.m),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(c.customer.name, style: context.text.heading),
                    for (final s in c.dueServices)
                      Text(tr('Due for {s}, last had {lastDate}',
                          {'s': s.name, 'lastDate': AppFormatters.formatDate(s.lastDate)}),
                          style: context.text.row.copyWith(color: context.brandColor)),
                    Text(
                      c.hasVisit
                          ? tr('{daysSinceVisit} days since {lastVisitDate}',
                              {'daysSinceVisit': c.daysSinceVisit, 'lastVisitDate': AppFormatters.formatDate(c.lastVisitDate!)})
                          : tr('Never visited'),
                      style: context.text.body,
                    ),
                    if (c.services.isNotEmpty && !_expanded)
                      Text(c.services.map((s) => s.serviceNameSnapshot).join(', '),
                          style: context.text.label),
                    AnimatedSize(
                      duration: const Duration(milliseconds: 200),
                      alignment: Alignment.topCenter,
                      child: _expanded ? _buildDetails(c) : const SizedBox(width: double.infinity),
                    ),
                  ],
                ),
              ),
            ),
            if (c.hasVisit)
              Padding(
                padding: const EdgeInsets.only(top: AppSpace.m, left: AppSpace.s),
                child: Text(AppFormatters.formatCurrency(c.lastVisitAmount ?? 0),
                    style: context.text.row),
              ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.only(left: AppSpace.s),
          child: Wrap(
            children: [
              TextButton.icon(
                onPressed: widget.onWhatsApp,
                icon: const Icon(Icons.chat_rounded, size: 18),
                label: Text(tr('WhatsApp')),
              ),
              if (context.shows(AppFeature.appointments))
                TextButton(
                  onPressed: () => context.push('/appointment/new?customerId=${c.customer.id}'),
                  child: Text(tr('Book')),
                ),
              TextButton(
                onPressed: () => context.push('/customer/${c.customer.id}/profile'),
                child: Text(tr('Profile')),
              ),
              if (c.hasVisit)
                TextButton(
                  onPressed: () => setState(() => _expanded = !_expanded),
                  child: Text(_expanded ? tr('Less') : tr('Last Visit')),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildDetails(ReminderCandidate c) {
    String money(double? amount) => AppFormatters.formatCurrency(amount ?? 0);
    return Column(
      children: [
        const Divider(height: AppSpace.l),
        for (final s in c.services)
          ValueRow('${s.pathLabel}${s.quantity > 1 ? ' ×${s.quantity}' : ''}', money(s.total)),
        const Divider(height: AppSpace.l),
        if (c.hasPackage) ...[
          ValueRow(tr('Package'), c.packageName ?? tr('Package')),
          ValueRow(tr('Services on their own'), money(c.packageNormalTotal)),
          ValueRow(tr('Package price'), money(c.packagePrice)),
        ],
        ValueRow(tr('Total'), money(c.lastVisitAmount), isTotal: true),
        ValueRow(tr('Paid'), money(c.visitTotalPaid)),
        if ((c.visitPendingAmount ?? 0) > 0)
          ValueRow(tr('Still to pay'), money(c.visitPendingAmount), color: context.colors.error),
      ],
    );
  }
}
