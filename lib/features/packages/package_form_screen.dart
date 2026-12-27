import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import '../../core/l10n/l10n.dart';
import '../../core/theme/app_theme.dart';
import '../../core/providers/category_provider.dart';
import '../../core/providers/package_provider.dart';
import '../../core/models/customer_models.dart';
import '../../core/models/package_models.dart';
import '../../core/utils/formatters.dart';
import '../../shared/widgets/load_and_save.dart';
import '../../shared/widgets/service_picker.dart';
import '../../shared/widgets/design.dart';

class PackageFormScreen extends StatefulWidget {
  final int? packageId;
  const PackageFormScreen({super.key, this.packageId});

  @override
  State<PackageFormScreen> createState() => _PackageFormScreenState();
}

class _PackageFormScreenState extends State<PackageFormScreen> with LoadsData {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _priceCtrl = TextEditingController();

  DateTime _startDate = DateTime.now();
  DateTime _expiryDate = DateTime.now().add(const Duration(days: 30));
  bool _isActive = true;
  bool _isSaving = false;
  Package? _existing;

  final List<PackageService> _services = [];

  bool get _isEditing => widget.packageId != null;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) loadData(_load);
    });
  }

  Future<void> _load() async {
    final categories = context.read<CategoryProvider>();
    final services = context.read<ServiceProvider>();
    final packages = context.read<PackageProvider>();
    await categories.loadCategories();
    await services.loadServices();
    categories.throwIfLoadFailed();
    services.throwIfLoadFailed();
    if (widget.packageId != null) {
      final pkg = await packages.getPackage(widget.packageId!);
      if (pkg == null) throw StateError('Package not found');
      if (mounted) {
        _existing = pkg;
        _nameCtrl.text = pkg.name;
        _descCtrl.text = pkg.description ?? '';
        _priceCtrl.text = pkg.packagePrice.toStringAsFixed(0);
        _startDate = DateTime.tryParse(pkg.startDate) ?? DateTime.now();
        _expiryDate = DateTime.tryParse(pkg.expiryDate) ?? DateTime.now();
        _isActive = pkg.isActive;
        _services
          ..clear()
          ..addAll(pkg.services);
      }
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _descCtrl.dispose();
    _priceCtrl.dispose();
    super.dispose();
  }

  double get _normalTotal =>
      _services.fold(0.0, (s, x) => s + x.normalPrice * x.quantity);
  double get _packagePrice => double.tryParse(_priceCtrl.text) ?? 0;
  double get _discount => _normalTotal - _packagePrice;
  double get _servicesTotal => packageServicesTotal(_services);

  @override
  Widget build(BuildContext context) {
    if (!isReady) {
      return Scaffold(appBar: AppBar(), body: whenLoaded(() => const SizedBox()));
    }
    return Scaffold(
      backgroundColor: context.colors.background,
      appBar: AppBar(title: Text(_isEditing ? tr('Edit Package') : tr('New Package'))),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(AppSpace.l),
          children: [
            TextFormField(
              controller: _nameCtrl,
              decoration: InputDecoration(labelText: tr('Package Name *')),
              validator: (v) => v == null || v.trim().isEmpty ? tr('Required') : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _descCtrl,
              decoration: InputDecoration(labelText: tr('Description')),
              maxLines: 2,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _priceCtrl,
              decoration: InputDecoration(labelText: tr('Package Price (₹) *'), prefixText: '₹ '),
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              onChanged: (_) => setState(() {}),
              validator: (v) {
                if (v == null || v.isEmpty) return tr('Required');
                if (double.tryParse(v) == null) return tr('Enter a number');
                return null;
              },
            ),
            const SizedBox(height: 16),
            ButtonRow([
              _buildDateTile(tr('Start Date'), _startDate, (d) => setState(() => _startDate = d)),
              _buildDateTile(tr('Expiry Date'), _expiryDate, (d) => setState(() => _expiryDate = d)),
            ]),
            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(tr('Active')),
              value: _isActive,
              onChanged: (v) => setState(() => _isActive = v),
            ),
            const Divider(height: 24),
            Text(tr('Package Services'),
              style: context.text.heading),
            const SizedBox(height: 4),
            Text(tr('Tap a service below to add it to this package.'),
              style: context.text.label),
            const SizedBox(height: 12),
            _buildServicePicker(),
            const SizedBox(height: 16),
            _buildSummary(),
          ],
        ),
      ),
      bottomNavigationBar: BottomActionBar(
        label: _services.length == 1 ? tr('1 service') : tr('{services} services',
            {'services': _services.length}),
        value: AppFormatters.formatCurrency(_packagePrice),
        button: ElevatedButton(
          onPressed: _isSaving ? null : _save,
          child: Text(tr('Save Package')),
        ),
      ),
    );
  }

  Widget _buildDateTile(String label, DateTime date, ValueChanged<DateTime> onPicked) {
    return InkWell(
      onTap: () async {
        final picked = await showDatePicker(
          context: context,
          initialDate: date,
          firstDate: DateTime(2020),
          lastDate: DateTime(2100),
        );
        if (picked != null) onPicked(picked);
      },
      child: InputDecorator(
        decoration: InputDecoration(labelText: label),
        child: Text(AppFormatters.formatDate(date)),
      ),
    );
  }

  Widget _buildServicePicker() {
    return Consumer2<CategoryProvider, ServiceProvider>(
      builder: (context, catProvider, svcProvider, _) {
        // Services already in the package stay visible when they are inactive,
        // because their amounts still count.
        final categories = catProvider.categories
            .where((c) => c.isActive || _services.any((s) => s.categoryId == c.id))
            .toList();
        final hasAnyService = svcProvider.allServices.any(_isOffered);
        if (categories.isEmpty) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Text(tr('Add a category first, under Services.'),
              style: context.text.body),
          );
        }
        if (!hasAnyService) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Text(tr('No services available yet.'), style: context.text.body),
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ServicePicker(
              categories: categories,
              services: svcProvider.allServices.where(_isOffered).toList(),
              rowBuilder: _buildServiceSelectRow,
              chosen: [
                for (final s in svcProvider.allServices)
                  if (_services.any((p) => p.serviceId == s.id))
                    (serviceId: s.id, row: _buildServiceSelectRow(s)),
              ],
              chosenLabel: tr('In this package'),
            ),
          ],
        );
      },
    );
  }

  bool _isOffered(Service s) => s.isActive || _services.any((p) => p.serviceId == s.id);

  Widget _buildServiceSelectRow(Service svc) => ServiceSelectRow(
        key: ValueKey(svc.id),
        service: svc,
        amount: _services.where((s) => s.serviceId == svc.id).firstOrNull?.packageServiceAmount,
        onToggle: () => _toggleServiceSelection(svc),
        onAmountChanged: (amount) => _updatePackageAmount(svc.id!, amount),
      );

  void _toggleServiceSelection(Service svc) {
    setState(() {
      final idx = _services.indexWhere((s) => s.serviceId == svc.id);
      if (idx >= 0) {
        _services.removeAt(idx);
      } else {
        _services.add(PackageService(
          packageId: _existing?.id ?? 0,
          serviceId: svc.id,
          categoryId: svc.categoryId,
          serviceTypeId: svc.serviceTypeId,
          categoryNameSnapshot: svc.categoryName ?? '',
          serviceTypeNameSnapshot: svc.serviceTypeName,
          serviceNameSnapshot: svc.name,
          normalPrice: svc.defaultPrice,
          packageServiceAmount: svc.defaultPrice.roundToDouble(),
        ));
      }
    });
  }

  void _updatePackageAmount(int serviceId, double amount) {
    final idx = _services.indexWhere((s) => s.serviceId == serviceId);
    if (idx < 0) return;
    final s = _services[idx];
    setState(() {
      _services[idx] = PackageService(
        id: s.id,
        packageId: s.packageId,
        serviceId: s.serviceId,
        categoryId: s.categoryId,
        serviceTypeId: s.serviceTypeId,
        categoryNameSnapshot: s.categoryNameSnapshot,
        serviceTypeNameSnapshot: s.serviceTypeNameSnapshot,
        serviceNameSnapshot: s.serviceNameSnapshot,
        normalPrice: s.normalPrice,
        packageServiceAmount: amount,
        quantity: s.quantity,
        createdDate: s.createdDate,
      );
    });
  }

  void _sharePrice() {
    final amounts = sharePackagePrice(_packagePrice, _services);
    for (final (i, s) in _services.toList().indexed) {
      _updatePackageAmount(s.serviceId!, amounts[i]);
    }
  }

  String get _mismatch {
    final difference = _servicesTotal - _packagePrice;
    return tr(
        difference > 0
            ? 'The service amounts are {difference} more than the package price. They must be the same.'
            : 'The service amounts are {difference} less than the package price. They must be the same.',
        {'difference': AppFormatters.formatCurrency(difference.abs())});
  }

  Widget _buildSummary() {
    const money = AppFormatters.formatCurrency;
    final matches = _servicesTotal == _packagePrice;
    return AppCard(children: [
      ValueRow(tr('Services on their own'), money(_normalTotal)),
      ValueRow(tr('Package Price'), money(_packagePrice)),
      ValueRow(tr('Customer saves'), money(_discount), color: _discount > 0 ? context.colors.success : null),
      if (_services.isNotEmpty) ...[
        const Divider(height: AppSpace.l),
        ValueRow(tr('Service Amounts Total'), money(_servicesTotal),
            color: matches ? null : context.colors.error),
        if (!matches) ...[
          const SizedBox(height: AppSpace.s),
          Notice(_mismatch, tone: NoticeTone.problem),
          if (_packagePrice > 0 && _services.every((s) => s.quantity == 1 && s.serviceId != null))
            TextButton.icon(
              onPressed: _sharePrice,
              icon: const Icon(Icons.call_split_rounded, size: 18),
              label: Text(tr('Share Price Between Services')),
            ),
        ],
      ],
    ]);
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    if (_services.isEmpty) {
      showMessage(context, tr('Please add at least one service to the package'));
      return;
    }
    if (_servicesTotal != _packagePrice) {
      showMessage(context, _mismatch);
      return;
    }
    if (_expiryDate.isBefore(_startDate)) {
      showMessage(context, tr('The expiry date cannot be before the start date'));
      return;
    }
    setState(() => _isSaving = true);
    try {
      final now = DateTime.now().toIso8601String();
      final package = Package(
        id: _existing?.id,
        name: _nameCtrl.text.trim(),
        description: _descCtrl.text.trim().isEmpty ? null : _descCtrl.text.trim(),
        packagePrice: double.parse(_priceCtrl.text),
        startDate: _dateOnly(_startDate),
        expiryDate: _dateOnly(_expiryDate),
        isActive: _isActive,
        createdDate: _existing?.createdDate ?? now,
        services: _services,
      );
      if (_isEditing) {
        await context.read<PackageProvider>().updatePackage(package);
      } else {
        await context.read<PackageProvider>().addPackage(package);
      }
      if (mounted) context.pop(true);
    } catch (e) {
      if (mounted) {
        debugPrint('Saving a package failed: $e');
        showMessage(context, tr('The package could not be saved. Please try again.'));
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  String _dateOnly(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
}
