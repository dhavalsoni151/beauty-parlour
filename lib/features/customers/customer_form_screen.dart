import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import '../../core/database/database.dart';
import '../../core/l10n/l10n.dart';
import '../../core/models/customer_group.dart';
import '../../core/services/phone_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/providers/customer_provider.dart';
import '../../core/models/customer_models.dart';
import '../../core/utils/formatters.dart';
import '../../shared/widgets/customer_dialogs.dart';
import '../../shared/widgets/load_and_save.dart';
import '../../shared/widgets/design.dart';
import 'customer_groups_screen.dart';

class CustomerFormScreen extends StatefulWidget {
  final int? customerId;
  const CustomerFormScreen({super.key, this.customerId});

  @override
  State<CustomerFormScreen> createState() => _CustomerFormScreenState();
}

class _CustomerFormScreenState extends State<CustomerFormScreen>
    with LoadsData {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();
  final _allergiesCtrl = TextEditingController();
  final _hairFormulaCtrl = TextEditingController();
  final _preferencesCtrl = TextEditingController();
  String? _skinType;
  Customer? _referrer;
  DateTime? _birthDate;
  List<CustomerGroup> _groups = const [];
  Set<int> _chosenGroups = {};
  bool _isSaving = false;
  Customer? _existing;

  bool get isEditing => widget.customerId != null;

  @override
  void initState() {
    super.initState();
    loadData(() async {
      _groups = await CustomerGroupDao().getAll();
      if (isEditing) await _loadCustomer();
    });
  }

  Future<void> _loadCustomer() async {
    final provider = context.read<CustomerProvider>();
    _existing = await provider.getCustomer(widget.customerId!);
    if (_existing == null) throw StateError('Customer not found');
    _chosenGroups = {...?(await CustomerGroupDao().getMemberships())[widget.customerId]};
    final referredBy = _existing!.referredBy;
    _referrer = referredBy == null ? null : await provider.getCustomer(referredBy);
    if (mounted) {
      _nameCtrl.text = _existing!.name;
      _phoneCtrl.text = _existing!.phone ?? '';
      _notesCtrl.text = _existing!.notes ?? '';
      _allergiesCtrl.text = _existing!.allergies ?? '';
      _hairFormulaCtrl.text = _existing!.hairFormula ?? '';
      _preferencesCtrl.text = _existing!.preferences ?? '';
      _skinType = _existing!.skinType;
      if (_existing!.birthDate != null) {
        _birthDate = DateTime.tryParse(_existing!.birthDate!);
      }
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _notesCtrl.dispose();
    _allergiesCtrl.dispose();
    _hairFormulaCtrl.dispose();
    _preferencesCtrl.dispose();
    super.dispose();
  }

  String? _textOf(TextEditingController controller) {
    final text = controller.text.trim();
    return text.isEmpty ? null : text;
  }

  /// Takes the phone number from the phone's contacts. The name is only taken for
  /// a new customer: the parlour may have changed a saved one.
  Future<void> _pickContact() async {
    await trySave(context, () async {
      final contact = await PhoneService().pickContact();
      if (contact == null || !mounted) return;
      if (!isEditing && contact.name.isNotEmpty) _nameCtrl.text = contact.name;
      _phoneCtrl.text = contact.phone;
    }, failure: tr('The contact could not be read. Please type the details.'));
  }

  Future<void> _addGroup() async {
    final id = await showGroupNameDialog(context);
    if (id == null) return;
    final groups = await CustomerGroupDao().getAll();
    if (!mounted) return;
    setState(() {
      _groups = groups;
      _chosenGroups.add(id);
    });
  }

  Future<void> _chooseReferrer() async {
    final provider = context.read<CustomerProvider>();
    await provider.loadCustomers();
    if (!mounted) return;
    final chosen = await showChooseCustomerDialog(
      context,
      provider.allCustomers.where((c) => c.id != widget.customerId).toList(),
      title: tr('Who Referred Them?'),
    );
    if (chosen != null && mounted) setState(() => _referrer = chosen);
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isSaving = true);
    try {
      var goOn = false;
      await trySave(context, () async => goOn = await _phoneIsFine());
      if (!goOn || !mounted) return;
      final now = DateTime.now().toIso8601String();
      final customer = Customer(
        id: _existing?.id,
        name: _nameCtrl.text.trim(),
        phone: _textOf(_phoneCtrl),
        birthDate: _birthDate?.toIso8601String().substring(0, 10),
        notes: _textOf(_notesCtrl),
        allergies: _textOf(_allergiesCtrl),
        skinType: _skinType,
        hairFormula: _textOf(_hairFormulaCtrl),
        preferences: _textOf(_preferencesCtrl),
        referredBy: _referrer?.id,
        createdDate: _existing?.createdDate ?? now,
        isActive: _existing?.isActive ?? true,
      );

      final provider = context.read<CustomerProvider>();
      final saved = await trySave(
          context,
          () => isEditing
              ? provider.updateCustomer(customer, groups: _chosenGroups)
              : provider.addCustomer(customer, groups: _chosenGroups),
          failure: tr('The customer could not be saved. Please try again.'));
      if (saved && mounted) context.pop();
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  /// Warns when another customer has this phone number. Returns whether to go on
  /// saving. A number that hasn't changed is not checked again.
  Future<bool> _phoneIsFine() async {
    final phone = _phoneCtrl.text.trim();
    if (phone == (_existing?.phone ?? '')) return true;
    final duplicate = await context
        .read<CustomerProvider>()
        .findByPhone(phone, exceptId: widget.customerId);
    if (duplicate == null) return true;
    if (!mounted) return false;
    final open = await showDuplicatePhoneDialog(context, duplicate,
        useLabel: tr('Open Customer'));
    if (open == true && mounted) {
      // Opened on top of this form, so what was typed is still here.
      context.push('/customer/${duplicate.id}/profile');
    }
    return open == false;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(isEditing ? tr('Edit Customer') : tr('New Customer')),
      ),
      body: whenLoaded(() => Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (!isEditing) ...[
              OutlinedButton.icon(
                onPressed: _pickContact,
                icon: const Icon(Icons.contacts_rounded, size: 18),
                label: Text(tr('Choose from Contacts')),
              ),
              const SizedBox(height: 12),
            ],
            AppCard(children: [
              _buildField(
                controller: _nameCtrl,
                label: tr('Customer Name *'),
                icon: Icons.person_rounded,
                validator: (v) => v == null || v.trim().isEmpty ? tr('Name is required') : null,
              ),
              const SizedBox(height: 12),
              _buildField(
                controller: _phoneCtrl,
                label: tr('Phone Number (Optional)'),
                icon: Icons.phone_rounded,
                keyboardType: TextInputType.phone,
                suffixIcon: !isEditing
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.contacts_rounded, size: 20),
                        tooltip: tr('Choose from Contacts'),
                        onPressed: _pickContact,
                      ),
              ),
              const SizedBox(height: 12),
              _buildBirthDateField(),
              const SizedBox(height: 12),
              _buildField(
                controller: _notesCtrl,
                label: tr('Notes (Optional)'),
                icon: Icons.note_rounded,
                maxLines: 3,
              ),
              const SizedBox(height: 12),
              InkWell(
                onTap: _chooseReferrer,
                child: InputDecorator(
                  isEmpty: _referrer == null,
                  decoration: InputDecoration(
                    labelText: tr('Referred By (Optional)'),
                    prefixIcon: const Icon(Icons.group_add_rounded, size: 20),
                    suffixIcon: _referrer == null
                        ? null
                        : IconButton(
                            icon: const Icon(Icons.clear_rounded, size: 18),
                            tooltip: tr('Clear who referred them'),
                            onPressed: () => setState(() => _referrer = null),
                          ),
                  ),
                  child: _referrer == null ? null : Text(_referrer!.name),
                ),
              ),
            ]),
            const SizedBox(height: 16),
            Text(tr('Groups (Optional)'), style: context.text.row),
            const SizedBox(height: 8),
            Wrap(
              spacing: AppSpace.s,
              children: [
                for (final group in _groups)
                  FilterChip(
                    label: Text(group.name),
                    selected: _chosenGroups.contains(group.id),
                    onSelected: (chosen) => setState(() =>
                        chosen ? _chosenGroups.add(group.id) : _chosenGroups.remove(group.id)),
                  ),
                ActionChip(
                  avatar: const Icon(Icons.add_rounded, size: 18),
                  label: Text(tr('New Group')),
                  onPressed: _addGroup,
                ),
              ],
            ),
            const SizedBox(height: 16),
            Text(tr('Beauty Details (Optional)'),
                style: context.text.row),
            const SizedBox(height: 8),
            AppCard(children: [
              _buildField(
                controller: _allergiesCtrl,
                label: tr('Allergies, shown when billing'),
                icon: Icons.warning_amber_rounded,
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String?>(
                isExpanded: true,
                initialValue: _skinType,
                decoration: InputDecoration(
                    labelText: tr('Skin Type'), prefixIcon: const Icon(Icons.face_rounded, size: 20)),
                items: [
                  DropdownMenuItem(value: null, child: Text(tr('Not set'))),
                  // Keeps a value from a backup that isn't in the list.
                  for (final type in {...Customer.skinTypes, ?_existing?.skinType})
                    DropdownMenuItem(value: type, child: Text(tr(type))),
                ],
                onChanged: (v) => _skinType = v,
              ),
              const SizedBox(height: 12),
              _buildField(
                controller: _hairFormulaCtrl,
                label: tr('Hair Colour Formula'),
                icon: Icons.color_lens_rounded,
                maxLines: 2,
              ),
              const SizedBox(height: 12),
              _buildField(
                controller: _preferencesCtrl,
                label: tr('Preferences'),
                icon: Icons.favorite_rounded,
                maxLines: 2,
              ),
            ]),
          ],
        ),
      )),
      bottomNavigationBar: !isReady
          ? null
          : BottomActionBar(
              button: ElevatedButton(
                onPressed: _isSaving ? null : _save,
                child: Text(isEditing ? tr('Save Changes') : tr('Add Customer')),
              ),
            ),
    );
  }

  Widget _buildField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    TextInputType? keyboardType,
    int maxLines = 1,
    String? Function(String?)? validator,
    Widget? suffixIcon,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      maxLines: maxLines,
      validator: validator,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon, size: 20),
        suffixIcon: suffixIcon,
      ),
    );
  }

  Widget _buildBirthDateField() => InkWell(
        onTap: _pickBirthDate,
        child: InputDecorator(
          isEmpty: _birthDate == null,
          decoration: InputDecoration(
            labelText: tr('Birth Date (Optional)'),
            prefixIcon: const Icon(Icons.cake_rounded, size: 20),
            suffixIcon: _birthDate == null
                ? null
                : IconButton(
                    icon: const Icon(Icons.clear_rounded, size: 18),
                    tooltip: tr('Clear the birth date'),
                    onPressed: () => setState(() => _birthDate = null),
                  ),
          ),
          child: _birthDate == null ? null : Text(AppFormatters.formatDate(_birthDate!)),
        ),
      );

  Future<void> _pickBirthDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _birthDate ?? DateTime(1990),
      firstDate: DateTime(1920),
      lastDate: DateTime.now(),
      builder: (ctx, child) => Theme(
        data: Theme.of(ctx).copyWith(
          colorScheme: Theme.of(ctx).colorScheme.copyWith(primary: context.brandColor),
        ),
        child: child!,
      ),
    );
    if (picked != null) setState(() => _birthDate = picked);
  }
}
