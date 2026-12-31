import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/database/database.dart';
import '../../core/l10n/l10n.dart';
import '../../core/providers/customer_provider.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../shared/widgets/app_widgets.dart';
import '../../shared/widgets/load_and_save.dart';

/// Finds customers, bills and services from one box.
class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  /// Waits for a pause in typing before searching.
  static const _pause = Duration(milliseconds: 250);

  final _text = TextEditingController();
  Timer? _timer;
  SearchResults? _results;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    // For the groups of the customers found. The results don't wait for them.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<CustomerProvider>().loadCustomers();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _text.dispose();
    super.dispose();
  }

  void _typed(String _) {
    _timer?.cancel();
    _timer = Timer(_pause, _search);
    setState(() {}); // shows or hides the clear button
  }

  Future<void> _search() async {
    final text = _text.text;
    SearchResults? results;
    var failed = false;
    try {
      if (text.trim().isNotEmpty) results = await SearchDao().search(text);
    } catch (e) {
      debugPrint('Searching failed: $e');
      failed = true;
    }
    // Something else was typed meanwhile, so these are out of date.
    if (!mounted || text != _text.text) return;
    setState(() {
      _results = results;
      _failed = failed;
    });
  }

  /// Opens a result, then searches again as it may have been changed.
  Future<void> _open(String route) async {
    await context.push(route);
    if (mounted) await _search();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: context.colors.background,
        appBar: AppBar(
          titleSpacing: 0,
          title: TextField(
            controller: _text,
            autofocus: true,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: tr('Name, phone, bill number or service'),
              filled: false,
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
            ),
            onChanged: _typed,
          ),
          actions: [
            if (_text.text.isNotEmpty)
              IconButton(
                icon: const Icon(Icons.clear_rounded),
                tooltip: tr('Clear'),
                onPressed: () {
                  _text.clear();
                  _typed('');
                },
              ),
          ],
        ),
        body: _body(),
      );

  Widget _body() {
    final customers = context.watch<CustomerProvider>();
    if (_failed) return LoadError(onRetry: _search);
    final results = _results;
    if (results == null) {
      return EmptyState(
        title: tr('Search Everything'),
        subtitle: tr('Find a customer, a bill or a service.'),
        icon: Icons.search_rounded,
      );
    }
    if (results.customers.isEmpty && results.bills.isEmpty && results.services.isEmpty) {
      return EmptyState(
        title: tr('Nothing Found'),
        subtitle: tr('Check the spelling, or type less of the word.'),
        icon: Icons.search_off_rounded,
      );
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        ..._group(tr('Customers'), [
          for (final c in results.customers)
            ListTile(
              leading: Icon(Icons.person_rounded, color: context.brandColor),
              title: Text(c.name),
              subtitle: _details([customers.detailsOf(c), if (!c.isActive) tr('Inactive')]),
              onTap: () => _open('/customer/${c.id}/profile'),
            ),
        ]),
        ..._group(tr('Bills'), [
          for (final v in results.bills)
            ListTile(
              leading: Icon(Icons.receipt_long_rounded, color: context.colors.textSecondary),
              title: Text('${v.customerName}, ${AppFormatters.formatCurrencyExact(v.finalTotal)}'),
              subtitle: _details([
                customers.groupNamesOf(v.customerId),
                tr('Bill #{v}', {'v': v.id}),
                AppFormatters.formatDate(DateTime.parse(v.visitDate)),
              ]),
              trailing: PaymentStatusBadge(status: v.paymentStatus),
              onTap: () => _open('/visit/${v.id}'),
            ),
        ]),
        ..._group(tr('Services'), [
          for (final s in results.services)
            ListTile(
              leading: Icon(Icons.spa_rounded, color: context.colors.success),
              title: Text(s.name),
              subtitle: _details([s.categoryName, s.serviceTypeName, if (!s.isActive) tr('Inactive')]),
              trailing: Text(AppFormatters.formatCurrencyExact(s.defaultPrice)),
              onTap: () => _open('/services?categoryId=${s.categoryId}'),
            ),
        ]),
      ],
    );
  }

  Widget? _details(List<String?> parts) {
    final text = parts.where((p) => p != null && p.isNotEmpty).join(' • ');
    return text.isEmpty ? null : Text(text);
  }

  List<Widget> _group(String title, List<Widget> tiles) => [
        if (tiles.isNotEmpty) ...[
          const SizedBox(height: 12),
          SectionHeader(title: title),
          const SizedBox(height: 8),
          for (final tile in tiles.take(SearchDao.limit))
            Card(margin: const EdgeInsets.only(bottom: 8), child: tile),
          if (tiles.length > SearchDao.limit)
            Text(tr('There are more. Type more to narrow them down.'),
                style: context.text.label),
        ],
      ];
}
