import 'dart:io';
import 'package:flutter/foundation.dart';
import '../models/admin_models.dart';
import '../services/api_client.dart';

class AdminDataProvider extends ChangeNotifier {
  AdminDataProvider(this._api);

  final AdminApiClient _api;

  Map<String, dynamic> _dashboard = {};
  Map<String, dynamic> _reports = {};
  Map<String, dynamic> _reviewsSummary = {};
  List<Map<String, dynamic>> _reviews = [];
  List<AdminCategory> _categories = [];
  List<AdminProduct> _products = [];
  List<AdminUserItem> _customers = [];
  List<AdminUserItem> _drivers = [];
  List<Map<String, dynamic>> _orders = [];

  bool _loading = false;
  String? _error;

  Map<String, dynamic> get dashboard => _dashboard;
  Map<String, dynamic> get reports => _reports;
  Map<String, dynamic> get reviewsSummary => _reviewsSummary;
  List<Map<String, dynamic>> get reviews => _reviews;
  List<AdminCategory> get categories => _categories;
  List<AdminProduct> get products => _products;
  List<AdminUserItem> get customers => _customers;
  List<AdminUserItem> get drivers => _drivers;
  List<Map<String, dynamic>> get orders => _orders;
  bool get isLoading => _loading;
  String? get error => _error;

  String? resolveImageUrl(String? imageRef) => _api.resolveImageUrl(imageRef);

  Future<String?> uploadImage(File file, {String type = 'product'}) async {
    _error = null;
    try {
      return await _api.uploadImage(file, type: type);
    } on ApiException catch (e) {
      _error = e.message;
      notifyListeners();
      return null;
    }
  }

  Future<void> loadAll() async {
    _loading = true;
    _error = null;
    notifyListeners();
    try {
      await Future.wait([
        loadDashboard(),
        loadReports(),
        loadReviews(),
        loadCategories(),
        loadProducts(),
        loadOrders(),
        loadUsers(),
      ]);
    } on ApiException catch (e) {
      _error = e.message;
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  Future<void> loadDashboard() async {
    _dashboard = await _api.get('/admin/dashboard');
    notifyListeners();
  }

  Future<void> loadReports() async {
    _reports = await _api.get('/admin/reports');
    notifyListeners();
  }

  Future<void> loadReviews({String? search, int? rating}) async {
    final params = <String, String>{};
    if (search != null && search.trim().isNotEmpty) params['search'] = search.trim();
    if (rating != null && rating >= 1 && rating <= 5) params['rating'] = '$rating';
    final res = await _api.get('/admin/reviews', queryParams: params.isEmpty ? null : params);
    final raw = (res['data'] as List?) ?? const [];
    _reviews = raw.map((e) => (e as Map).cast<String, dynamic>()).toList();
    if (res['summary'] is Map) {
      _reviewsSummary = (res['summary'] as Map).cast<String, dynamic>();
    }
    notifyListeners();
  }

  Future<void> loadCategories() async {
    final res = await _api.get('/admin/categories');
    final raw = (res['data'] as List?) ?? const [];
    _categories = raw.map((e) => AdminCategory.fromJson((e as Map).cast<String, dynamic>())).toList();
    notifyListeners();
  }

  Future<void> loadProducts({String? categoryId, String? search}) async {
    final params = <String, String>{};
    if (categoryId != null && categoryId.isNotEmpty) params['categoryId'] = categoryId;
    if (search != null && search.trim().isNotEmpty) params['search'] = search.trim();
    final res = await _api.get('/admin/products', queryParams: params);
    final raw = (res['data'] as List?) ?? const [];
    _products = raw.map((e) => AdminProduct.fromJson((e as Map).cast<String, dynamic>())).toList();
    notifyListeners();
  }

  Future<void> loadOrders({String? status}) async {
    final params = <String, String>{};
    if (status != null && status.isNotEmpty) params['status'] = status;
    final res = await _api.get('/admin/orders', queryParams: params);
    final raw = (res['data'] as List?) ?? const [];
    _orders = raw.map((e) => (e as Map).cast<String, dynamic>()).toList();
    notifyListeners();
  }

  Future<void> loadUsers({String? search}) async {
    final params = <String, String>{};
    if (search != null && search.trim().isNotEmpty) params['search'] = search.trim();
    final custRes = await _api.get('/admin/customers', queryParams: params);
    final drvRes = await _api.get('/admin/delivery-persons', queryParams: params);
    _customers = ((custRes['data'] as List?) ?? const [])
        .map((e) => AdminUserItem.fromJson((e as Map).cast<String, dynamic>()))
        .toList();
    _drivers = ((drvRes['data'] as List?) ?? const [])
        .map((e) => AdminUserItem.fromJson((e as Map).cast<String, dynamic>()))
        .toList();
    notifyListeners();
  }

  Future<bool> saveCategory({String? id, required Map<String, dynamic> body}) async {
    _error = null;
    try {
      if (id == null) {
        await _api.post('/admin/categories', body: body);
      } else {
        await _api.put('/admin/categories/$id', body: body);
      }
      await loadCategories();
      return true;
    } on ApiException catch (e) {
      _error = e.message;
      notifyListeners();
      return false;
    }
  }

  Future<bool> deleteCategory(String id) async {
    _error = null;
    try {
      await _api.delete('/admin/categories/$id');
      await loadCategories();
      return true;
    } on ApiException catch (e) {
      _error = e.message;
      notifyListeners();
      return false;
    }
  }

  Future<bool> saveProduct({String? id, required Map<String, dynamic> body}) async {
    _error = null;
    try {
      if (id == null) {
        await _api.post('/admin/products', body: body);
      } else {
        await _api.put('/admin/products/$id', body: body);
      }
      await loadProducts();
      await loadDashboard();
      return true;
    } on ApiException catch (e) {
      _error = e.message;
      notifyListeners();
      return false;
    }
  }

  Future<bool> deleteProduct(String id) async {
    _error = null;
    try {
      await _api.delete('/admin/products/$id');
      await loadProducts();
      await loadDashboard();
      return true;
    } on ApiException catch (e) {
      _error = e.message;
      notifyListeners();
      return false;
    }
  }

  Future<bool> toggleCustomerActive(String id, bool active) async {
    _error = null;
    try {
      await _api.put('/admin/customers/$id/status', body: {'is_active': active});
      await loadUsers();
      await loadDashboard();
      return true;
    } on ApiException catch (e) {
      _error = e.message;
      notifyListeners();
      return false;
    }
  }

  Future<bool> createDriver(Map<String, dynamic> body) async {
    _error = null;
    try {
      await _api.post('/admin/delivery-persons', body: body);
      await loadUsers();
      await loadDashboard();
      return true;
    } on ApiException catch (e) {
      _error = e.message;
      notifyListeners();
      return false;
    }
  }

  Future<bool> updateDriver(String id, Map<String, dynamic> body) async {
    _error = null;
    try {
      await _api.put('/admin/delivery-persons/$id', body: body);
      await loadUsers();
      await loadDashboard();
      return true;
    } on ApiException catch (e) {
      _error = e.message;
      notifyListeners();
      return false;
    }
  }

  Future<Map<String, dynamic>?> getOrderDetail(String orderId) async {
    try {
      final res = await _api.get('/admin/orders/$orderId');
      return (res['data'] as Map).cast<String, dynamic>();
    } on ApiException catch (e) {
      _error = e.message;
      notifyListeners();
      return null;
    }
  }

  Future<bool> orderAction(String orderId, String action, {Map<String, dynamic>? body}) async {
    _error = null;
    try {
      await _api.post('/admin/orders/$orderId/$action', body: body);
      await loadOrders();
      await loadDashboard();
      return true;
    } on ApiException catch (e) {
      _error = e.message;
      notifyListeners();
      return false;
    }
  }
}
