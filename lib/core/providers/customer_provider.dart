import 'package:flutter/foundation.dart';
import '../database/database.dart';
import '../models/customer_group.dart';
import '../models/customer_models.dart';
import 'load_state.dart';

class CustomerProvider extends ChangeNotifier with LoadState {
  final _customerDao = CustomerDao();
  final _groupDao = CustomerGroupDao();
  final _reportDao = ReportDao();

  List<Customer> _customers = []; // active and inactive
  Map<int, ({DateTime lastVisit, double pending})> _summaries = {};
  List<CustomerGroup> _groups = [];
  Map<int, Set<int>> _memberships = {};
  int? _groupId;
  bool _showInactive = false;
  List<Customer> _filteredCustomers = [];
  String _searchQuery = '';

  /// What the customer list shows: active or inactive customers that match the
  /// search and are in the chosen group.
  List<Customer> get customers => _filteredCustomers;
  bool get showInactive => _showInactive;

  List<CustomerGroup> get groups => _groups;

  /// The group the list is limited to, or null for everyone.
  int? get groupId => _groupId;
  Set<int> groupsOf(int customerId) => _memberships[customerId] ?? const {};

  /// The names of their groups, such as `Bridal, VIP`; empty without any.
  String groupNamesOf(int? customerId) => [
        for (final g in _groups)
          if (groupsOf(customerId ?? 0).contains(g.id)) g.name,
      ].join(', ');

  /// Tells customers with the same name apart: the phone number and the groups,
  /// such as `98250 12345 • VIP`. Null when there is neither.
  String? detailsOf(Customer customer) {
    final details = [customer.phone ?? '', groupNamesOf(customer.id)].where((d) => d.isNotEmpty);
    return details.isEmpty ? null : details.join(' • ');
  }

  /// Every active customer, for choosing one on another screen.
  List<Customer> get allCustomers => _customers.where((c) => c.isActive).toList();

  /// Their last visit and what they still owe, or null before a first visit.
  ({DateTime lastVisit, double pending})? summaryOf(int customerId) => _summaries[customerId];

  Future<void> loadCustomers() => load('customers', () async {
        _summaries = await _customerDao.getSummaries();
        _customers = await _customerDao.getAll(activeOnly: false);
        await _loadGroups();
        _applyFilter();
      });

  Future<void> _loadGroups() async {
    _groups = await _groupDao.getAll();
    _memberships = await _groupDao.getMemberships();
    // The chosen group may have been deleted.
    if (!_groups.any((g) => g.id == _groupId)) _groupId = null;
  }

  void setGroup(int? id) {
    _groupId = id;
    _applyFilter();
    notifyListeners();
  }

  Future<void> setGroupMember(int groupId, int customerId, bool isMember) async {
    await _groupDao.setMember(groupId, customerId, isMember);
    await _loadGroups();
    _applyFilter();
    notifyListeners();
  }

  void setShowInactive(bool value) {
    _showInactive = value;
    _applyFilter();
    notifyListeners();
  }

  void search(String query) {
    _searchQuery = query;
    _applyFilter();
    notifyListeners();
  }

  void _applyFilter() {
    final q = _searchQuery.toLowerCase();
    _filteredCustomers = _customers
        .where((c) =>
            c.isActive != _showInactive &&
            (_groupId == null || groupsOf(c.id!).contains(_groupId)) &&
            (c.name.toLowerCase().contains(q) || (c.phone?.contains(q) ?? false)))
        .toList();
  }

  Future<Customer?> getCustomer(int id) async {
    return _customerDao.get(id);
  }

  Future<List<Customer>> searchCustomers(String query) async {
    if (query.isEmpty) return allCustomers;
    return _customerDao.search(query);
  }

  Future<int> addCustomer(Customer customer, {Set<int> groups = const {}}) async {
    final id = await _customerDao.insert(customer, groups: groups);
    await loadCustomers();
    return id;
  }

  /// Without [groups], the customer stays in the ones they are in.
  Future<void> updateCustomer(Customer customer, {Set<int>? groups}) async {
    await _customerDao.update(customer, groups: groups);
    await loadCustomers();
  }

  /// Hides a customer from lists, or brings them back. Their history is kept.
  Future<void> setActive(int id, bool isActive) async {
    final customer = await _customerDao.get(id);
    if (customer != null) {
      await _customerDao.update(customer.copyWith(isActive: isActive));
      await loadCustomers();
    }
  }

  /// See [CustomerDao.findByPhone].
  Future<Customer?> findByPhone(String phone, {int? exceptId}) =>
      _customerDao.findByPhone(phone, exceptId: exceptId);

  Future<int> countReferred(int id) => _customerDao.countReferred(id);

  Future<Map<String, dynamic>> getCustomerStats(int id) async {
    return _reportDao.getCustomerStats(id);
  }
}
