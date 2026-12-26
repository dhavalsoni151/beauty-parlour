import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import '../../core/services/phone_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/providers/customer_provider.dart';
import '../../core/models/customer_models.dart';
import '../../shared/widgets/app_widgets.dart';
import '../../shared/widgets/customer_dialogs.dart';
import '../../shared/widgets/load_and_save.dart';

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
  bool _isSaving = false;
  Customer? _existing;

  bool get isEditing => widget.customerId != null;

  @override
  void initState() {
    super.initState();
    if (isEditing) {
      loadData(_loadCustomer);
    } else {
      isLoading = false;
    }
  }

  Future<void> _loadCustomer() async {
    final provider = context.read<CustomerProvider>();
    _existing = await provider.getCustomer(widget.customerId!);
    if (_existing == null) throw StateError('Customer not found');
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

  Future<void> _pickContact() async {
    await trySave(context, () async {
      final contact = await PhoneService().pickContact();
      if (contact == null || !mounted) return;
      if (contact.name.isNotEmpty) _nameCtrl.text = contact.name;
      _phoneCtrl.text = contact.phone;
    }, failure: 'The contact could not be read. Please type the details.');
  }

  Future<void> _chooseReferrer() async {
    final provider = context.read<CustomerProvider>();
    await provider.loadCustomers();
    if (!mounted) return;
    final chosen = await showChooseCustomerDialog(
      context,
      provider.allCustomers.where((c) => c.id != widget.customerId).toList(),
      title: 'Who Referred Them?',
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
              ? provider.updateCustomer(customer)
              : provider.addCustomer(customer),
          failure: 'The customer could not be saved. Please try again.');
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
        useLabel: 'Open Customer');
    if (open == true && mounted) {
      // Opened on top of this form, so what was typed is still here.
      context.push('/customer/${duplicate.id}/profile');
    }
    return open == false;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(isEditing ? 'Edit Customer' : 'New Customer'),
        actions: [
          if (_existing?.isActive ?? false)
            IconButton(
              icon: const Icon(Icons.person_off_rounded),
              onPressed: _confirmDelete,
              tooltip: 'Deactivate',
            ),
        ],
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
                label: const Text('Choose from Contacts'),
              ),
              const SizedBox(height: 12),
            ],
            _buildCard([
              _buildField(
                controller: _nameCtrl,
                label: 'Customer Name *',
                icon: Icons.person_rounded,
                validator: (v) => v == null || v.trim().isEmpty ? 'Name is required' : null,
              ),
              const SizedBox(height: 12),
              _buildField(
                controller: _phoneCtrl,
                label: 'Phone Number (Optional)',
                icon: Icons.phone_rounded,
                keyboardType: TextInputType.phone,
              ),
              const SizedBox(height: 12),
              _buildBirthDateField(),
              const SizedBox(height: 12),
              _buildField(
                controller: _notesCtrl,
                label: 'Notes (Optional)',
                icon: Icons.note_rounded,
                maxLines: 3,
              ),
              const SizedBox(height: 12),
              InkWell(
                onTap: _chooseReferrer,
                child: InputDecorator(
                  isEmpty: _referrer == null,
                  decoration: InputDecoration(
                    labelText: 'Referred By (Optional)',
                    prefixIcon: const Icon(Icons.group_add_rounded, size: 20),
                    suffixIcon: _referrer == null
                        ? null
                        : IconButton(
                            icon: const Icon(Icons.clear_rounded, size: 18),
                            tooltip: 'Clear who referred them',
                            onPressed: () => setState(() => _referrer = null),
                          ),
                  ),
                  child: _referrer == null ? null : Text(_referrer!.name),
                ),
              ),
            ]),
            const SizedBox(height: 16),
            const Text('Beauty Details (Optional)',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
            const SizedBox(height: 8),
            _buildCard([
              _buildField(
                controller: _allergiesCtrl,
                label: 'Allergies, shown when billing',
                icon: Icons.warning_amber_rounded,
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String?>(
                initialValue: _skinType,
                decoration: const InputDecoration(
                    labelText: 'Skin Type', prefixIcon: Icon(Icons.face_rounded, size: 20)),
                items: [
                  const DropdownMenuItem(value: null, child: Text('Not set')),
                  // Keeps a value from a backup that isn't in the list.
                  for (final type in {...Customer.skinTypes, ?_existing?.skinType})
                    DropdownMenuItem(value: type, child: Text(type)),
                ],
                onChanged: (v) => _skinType = v,
              ),
              const SizedBox(height: 12),
              _buildField(
                controller: _hairFormulaCtrl,
                label: 'Hair Colour Formula',
                icon: Icons.color_lens_rounded,
                maxLines: 2,
              ),
              const SizedBox(height: 12),
              _buildField(
                controller: _preferencesCtrl,
                label: 'Preferences',
                icon: Icons.favorite_rounded,
                maxLines: 2,
              ),
            ]),
            const SizedBox(height: 24),
            SizedBox(
              height: 52,
              child: ElevatedButton(
                onPressed: _isSaving ? null : _save,
                child: _isSaving
                    ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : Text(isEditing ? 'Save Changes' : 'Add Customer'),
              ),
            ),
          ],
        ),
      )),
    );
  }

  Widget _buildCard(List<Widget> children) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.divider),
      ),
      child: Column(children: children),
    );
  }

  Widget _buildField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    TextInputType? keyboardType,
    int maxLines = 1,
    String? Function(String?)? validator,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      maxLines: maxLines,
      validator: validator,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon, size: 20),
      ),
    );
  }

  Widget _buildBirthDateField() {
    return GestureDetector(
      onTap: _pickBirthDate,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: const Color(0xFFF8F0F5),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.divider),
        ),
        child: Row(
          children: [
            const Icon(Icons.cake_rounded, size: 20, color: AppColors.textSecondary),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                _birthDate != null
                    ? '${_birthDate!.day} ${_monthName(_birthDate!.month)} ${_birthDate!.year}'
                    : 'Birth Date (Optional)',
                style: TextStyle(
                  fontSize: 14,
                  color: _birthDate != null ? AppColors.textPrimary : AppColors.textHint,
                ),
              ),
            ),
            if (_birthDate != null)
              GestureDetector(
                onTap: () => setState(() => _birthDate = null),
                child: const Icon(Icons.clear_rounded, size: 18, color: AppColors.textHint),
              ),
            const Icon(Icons.chevron_right_rounded, color: AppColors.textHint, size: 18),
          ],
        ),
      ),
    );
  }

  Future<void> _pickBirthDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _birthDate ?? DateTime(1990),
      firstDate: DateTime(1920),
      lastDate: DateTime.now(),
      builder: (ctx, child) => Theme(
        data: Theme.of(ctx).copyWith(
          colorScheme: Theme.of(ctx).colorScheme.copyWith(primary: AppColors.primary),
        ),
        child: child!,
      ),
    );
    if (picked != null) setState(() => _birthDate = picked);
  }

  String _monthName(int month) {
    const months = ['Jan','Feb','Mar','Apr','May','Jun','Jul','Aug','Sep','Oct','Nov','Dec'];
    return months[month - 1];
  }

  Future<void> _confirmDelete() async {
    final confirmed = await ConfirmDialog.show(
      context,
      title: 'Deactivate Customer',
      message: 'This will hide the customer from the active list. Their history will be preserved.',
      confirmLabel: 'Deactivate',
      confirmColor: AppColors.error,
    );
    if (confirmed && mounted) {
      final provider = context.read<CustomerProvider>();
      final saved = await trySave(context, () => provider.setActive(widget.customerId!, false),
          failure: 'The customer could not be deactivated. Please try again.');
      if (saved && mounted) context.pop();
    }
  }
}
