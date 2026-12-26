import 'package:flutter/foundation.dart';
import '../database/database.dart';
import '../models/customer_models.dart';
import 'load_state.dart';

class CustomerProvider extends ChangeNotifier with LoadState {
  final _customerDao = CustomerDao();
  final _reportDao = ReportDao();

  List<Customer> _customers = []; // active and inactive
  Map<int, ({DateTime lastVisit, double pending})> _summaries = {};
  bool _showInactive = false;
  List<Customer> _filteredCustomers = [];
  String _searchQuery = '';

  /// What the customer list shows: active or inactive customers that match the
  /// search.
  List<Customer> get customers => _filteredCustomers;
  bool get showInactive => _showInactive;

  /// Every active customer, for choosing one on another screen.
  List<Customer> get allCustomers => _customers.where((c) => c.isActive).toList();

  /// Their last visit and what they still owe, or null before a first visit.
  ({DateTime lastVisit, double pending})? summaryOf(int customerId) => _summaries[customerId];

  Future<void> loadCustomers() => load('customers', () async {
        _summaries = await _customerDao.getSummaries();
        _customers = await _customerDao.getAll(activeOnly: false);
        _applyFilter();
      });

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

  Future<int> addCustomer(Customer customer) async {
    final id = await _customerDao.insert(customer);
    await loadCustomers();
    return id;
  }

  Future<void> updateCustomer(Customer customer) async {
    await _customerDao.update(customer);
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
