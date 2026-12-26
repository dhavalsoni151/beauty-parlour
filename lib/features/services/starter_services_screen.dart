import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/providers/category_provider.dart';
import '../../core/services/starter_services.dart';
import '../../core/theme/app_theme.dart';
import '../../shared/widgets/app_widgets.dart';
import '../../shared/widgets/load_and_save.dart';

/// Common services to choose from. Those given a price are added. Returns true
/// once some were.
class StarterServicesScreen extends StatefulWidget {
  const StarterServicesScreen({super.key});

  @override
  State<StarterServicesScreen> createState() => _StarterServicesScreenState();
}

class _StarterServicesScreenState extends State<StarterServicesScreen> with LoadsData {
  List<StarterService> _services = [];
  final _prices = <StarterService, double>{};
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    loadData(() async => _services = await missingStarterServices());
  }

  Future<void> _save() async {
    if (_isSaving) return;
    setState(() => _isSaving = true);
    final categories = context.read<CategoryProvider>();
    final services = context.read<ServiceProvider>();
    final messenger = ScaffoldMessenger.of(context);
    var added = 0;
    final saved = await trySave(
      context,
      () async => added = await addStarterServices(_prices),
      failure: 'Nothing was added. Please try again.',
    );
    if (!mounted) return;
    if (!saved) {
      setState(() => _isSaving = false);
      return;
    }
    messenger.showSnackBar(
      SnackBar(content: Text('Added $added ${added == 1 ? 'service' : 'services'}')),
    );
    Navigator.pop(context, true);
    await Future.wait([categories.loadCategories(), services.loadServices()]);
  }

  /// Asks before typed prices are lost.
  Future<void> _leave() async {
    final leave = await ConfirmDialog.show(
      context,
      title: 'Leave Without Adding?',
      message: 'The prices you entered will be lost.',
      confirmLabel: 'Leave',
    );
    if (leave == true && mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final count = _prices.length;
    return PopScope(
      canPop: count == 0 || _isSaving,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) _leave();
      },
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(title: const Text('Common Services')),
        bottomNavigationBar: _services.isEmpty
            ? null
            : SafeArea(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    16,
                    12,
                    16,
                    12 + MediaQuery.viewInsetsOf(context).bottom,
                  ),
                  child: ElevatedButton(
                    onPressed: count == 0 || _isSaving ? null : _save,
                    child: Text(
                      count == 0
                          ? 'Enter a Price to Add'
                          : 'Add $count ${count == 1 ? 'Service' : 'Services'}',
                    ),
                  ),
                ),
              ),
        body: whenLoaded(
          () => _services.isEmpty
              ? const EmptyState(
                  title: 'Nothing to Add',
                  subtitle: 'You already have all of these services.',
                  icon: Icons.spa_rounded,
                )
              : _list(),
        ),
      ),
    );
  }

  Widget _list() => ListView.builder(
    padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
    itemCount: _services.length + 1,
    itemBuilder: (context, i) {
      if (i == 0) {
        return const Text(
          'Enter your price beside each service you offer. The others are left out.',
          style: TextStyle(fontSize: 14, color: AppColors.textSecondary),
        );
      }
      final service = _services[i - 1];
      final before = i > 1 ? _services[i - 2] : null;
      final isNewGroup = before?.category != service.category || before?.type != service.type;
      return Column(
        key: ValueKey(service),
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (isNewGroup)
            Padding(
              padding: const EdgeInsets.only(top: 20, bottom: 4),
              child: Text(
                [service.category, ?service.type].join(' · '),
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: AppColors.primary,
                ),
              ),
            ),
          _PriceRow(
            name: service.name,
            price: _prices[service],
            onChanged: (price) =>
                setState(() => price == null ? _prices.remove(service) : _prices[service] = price),
          ),
        ],
      );
    },
  );
}

class _PriceRow extends StatelessWidget {
  final String name;

  /// Shown again when the row is scrolled back into view.
  final double? price;
  final ValueChanged<double?> onChanged;
  const _PriceRow({required this.name, required this.price, required this.onChanged});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      children: [
        Expanded(
          child: Text(name, style: const TextStyle(fontSize: 14, color: AppColors.textPrimary)),
        ),
        const SizedBox(width: 12),
        SizedBox(
          width: 120,
          child: Semantics(
            label: 'Price of $name',
            child: TextFormField(
              initialValue: price?.toStringAsFixed(0),
              keyboardType: TextInputType.number,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(6),
              ],
              decoration: const InputDecoration(prefixText: '₹ ', hintText: 'Price', isDense: true),
              textInputAction: TextInputAction.next,
              onChanged: (text) {
                final price = double.tryParse(text) ?? 0;
                onChanged(price > 0 ? price : null);
              },
            ),
          ),
        ),
      ],
    ),
  );
}
