import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/database/database.dart';
import '../../core/l10n/l10n.dart';
import '../../core/models/customer_group.dart';
import '../../core/providers/customer_provider.dart';
import '../../core/theme/app_theme.dart';
import '../../shared/widgets/app_widgets.dart';
import '../../shared/widgets/design.dart';
import '../../shared/widgets/load_and_save.dart';

String _countLabel(int count) =>
    count == 1 ? tr('1 customer') : tr('{count} customers', {'count': count});

/// The parlour's own groups of customers.
class CustomerGroupsScreen extends StatefulWidget {
  const CustomerGroupsScreen({super.key});

  @override
  State<CustomerGroupsScreen> createState() => _CustomerGroupsScreenState();
}

class _CustomerGroupsScreenState extends State<CustomerGroupsScreen>
    with LoadsData {
  List<CustomerGroup> _groups = const [];

  @override
  void initState() {
    super.initState();
    loadData(_load);
  }

  Future<void> _load() async => _groups = await CustomerGroupDao().getAll();

  Future<void> _open(int id) async {
    await context.push('/customer-group/$id');
    if (mounted) await loadData(_load);
  }

  /// A new group is opened, to choose who is in it.
  Future<void> _add() async {
    final id = await showGroupNameDialog(context);
    if (id != null && mounted) await _open(id);
  }

  Future<void> _rename(CustomerGroup group) async {
    if (await showGroupNameDialog(context, group) != null && mounted)
      await loadData(_load);
  }

  Future<void> _delete(CustomerGroup group) async {
    final confirmed = await ConfirmDialog.show(
      context,
      title: tr('Delete {group}?', {'group': group.name}),
      message: tr(
        'Only the group is deleted. Its customers and their bills stay.',
      ),
      confirmLabel: tr('Delete'),
      confirmColor: context.colors.error,
    );
    if (!confirmed || !mounted) return;
    await saveAndReload(
      () => CustomerGroupDao().delete(group.id),
      tr('Group deleted'),
      _load,
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(tr('Customer Groups'))),
    floatingActionButton: FloatingActionButton.extended(
      onPressed: _add,
      icon: const Icon(Icons.add_rounded),
      label: Text(tr('New Group')),
    ),
    body: whenLoaded(
      () => _groups.isEmpty
          ? EmptyState(
              title: tr('No Groups Yet'),
              subtitle: tr(
                'Make groups of your own, such as VIP, Bridal or Family.',
              ),
              icon: Icons.groups_rounded,
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(
                AppSpace.l,
                AppSpace.l,
                AppSpace.l,
                96,
              ),
              children: [
                AppCard(
                  divided: true,
                  children: [
                    for (final group in _groups)
                      AppRow(
                        leading: Icon(
                          Icons.groups_rounded,
                          color: context.colors.textSecondary,
                        ),
                        title: group.name,
                        subtitle: _countLabel(group.count),
                        trailing: PopupMenuButton<void>(
                          tooltip: tr('More for {c}', {'c': group.name}),
                          itemBuilder: (_) => [
                            PopupMenuItem(
                              onTap: () => _rename(group),
                              child: Text(tr('Change Name')),
                            ),
                            PopupMenuItem(
                              onTap: () => _open(group.id),
                              child: Text(tr('Members')),
                            ),
                            PopupMenuItem(
                              onTap: () => context.push(
                                '/customer-group/${group.id}/prices',
                              ),
                              child: Text(tr('Prices')),
                            ),
                            PopupMenuItem(
                              onTap: () => _delete(group),
                              child: Text(tr('Delete')),
                            ),
                          ],
                        ),
                        onTap: () => _open(group.id),
                      ),
                  ],
                ),
              ],
            ),
    ),
  );
}

/// Asks for the name of a new group, or of [old]. Returns its id once saved.
Future<int?> showGroupNameDialog(BuildContext context, [CustomerGroup? old]) =>
    showDialog<int>(context: context, builder: (_) => _GroupNameDialog(old));

class _GroupNameDialog extends StatefulWidget {
  final CustomerGroup? old;
  const _GroupNameDialog(this.old);

  @override
  State<_GroupNameDialog> createState() => _GroupNameDialogState();
}

class _GroupNameDialogState extends State<_GroupNameDialog> {
  final _formKey = GlobalKey<FormState>();
  late var _name = widget.old?.name ?? '';
  var _isSaving = false;

  Future<void> _save() async {
    if (_isSaving || !_formKey.currentState!.validate()) return;
    setState(() => _isSaving = true);
    int? id;
    await trySave(
      context,
      () async =>
          id = await CustomerGroupDao().save(_name.trim(), id: widget.old?.id),
    );
    if (!mounted) return;
    if (id != null) {
      Navigator.pop(context, id);
    } else {
      setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.old == null ? tr('New Group') : tr('Change Name')),
    scrollable: true,
    content: Form(
      key: _formKey,
      child: TextFormField(
        initialValue: _name,
        autofocus: true,
        textCapitalization: TextCapitalization.words,
        maxLength: 30,
        decoration: InputDecoration(
          labelText: tr('Name *'),
          hintText: tr('Such as VIP or Bridal'),
          counterText: '',
        ),
        validator: (v) => v!.trim().isEmpty ? tr('Enter the name') : null,
        onChanged: (v) => _name = v,
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: Text(tr('Cancel')),
      ),
      ElevatedButton(
        onPressed: _isSaving ? null : _save,
        child: Text(tr('Save')),
      ),
    ],
  );
}

/// Every active customer with a tick for those in the group. Each tick is saved
/// at once.
class GroupMembersScreen extends StatefulWidget {
  final int groupId;
  const GroupMembersScreen({super.key, required this.groupId});

  @override
  State<GroupMembersScreen> createState() => _GroupMembersScreenState();
}

class _GroupMembersScreenState extends State<GroupMembersScreen>
    with LoadsData {
  final _saving = <int>{};
  String _query = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) loadData(_load);
    });
  }

  Future<void> _load() async {
    final provider = context.read<CustomerProvider>();
    await provider.loadCustomers();
    if (provider.loadFailed) throw StateError('Customers not loaded');
  }

  Future<void> _change(int customerId, bool isMember) async {
    if (!_saving.add(customerId)) return;
    final provider = context.read<CustomerProvider>();
    await trySave(
      context,
      () => provider.setGroupMember(widget.groupId, customerId, isMember),
    );
    _saving.remove(customerId);
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<CustomerProvider>();
    final group = provider.groups
        .where((g) => g.id == widget.groupId)
        .firstOrNull;
    final query = _query.trim().toLowerCase();
    final all = provider.allCustomers;
    final shown = [
      for (final c in all)
        if (c.name.toLowerCase().contains(query) ||
            (c.phone ?? '').contains(query))
          c,
    ];
    return Scaffold(
      appBar: AppBar(title: Text(group?.name ?? tr('Customer Groups'))),
      body: whenLoaded(
        () => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpace.l,
                AppSpace.m,
                AppSpace.l,
                AppSpace.s,
              ),
              child: AppSearchBar(
                hint: tr('Search by name or phone'),
                onChanged: (q) => setState(() => _query = q),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.l),
              child: Text(
                tr('Tick who belongs here. In this group: {customers}', {
                  'customers': _countLabel(group?.count ?? 0),
                }),
                style: context.text.label,
              ),
            ),
            Expanded(
              child: shown.isEmpty
                  ? EmptyState(
                      title: all.isEmpty
                          ? tr('No Customers Yet')
                          : tr('No Matches'),
                      subtitle: all.isEmpty
                          ? tr('Add one to make a bill or book an appointment.')
                          : tr('Try another name or phone number'),
                      icon: Icons.people_rounded,
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.symmetric(vertical: AppSpace.s),
                      itemCount: shown.length,
                      itemBuilder: (context, i) {
                        final c = shown[i];
                        return CheckboxListTile(
                          title: Text(c.name),
                          subtitle: (c.phone ?? '').isEmpty
                              ? null
                              : Text(c.phone!),
                          value: provider
                              .groupsOf(c.id!)
                              .contains(widget.groupId),
                          onChanged: (v) => _change(c.id!, v!),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
