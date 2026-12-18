import 'package:flutter/foundation.dart';

import '../database/offline_cache.dart';
import '../models/delivery_models.dart';
import '../services/api_client.dart';
import '../services/api_config.dart';

class DeliveryDataProvider extends ChangeNotifier {
  DeliveryDataProvider(this._api, [DeliveryOfflineCache? cache])
    : _cache = cache ?? DeliveryOfflineCache();

  final DeliveryApiClient _api;
  final DeliveryOfflineCache _cache;
  String _deliveryPersonId = '';

  Map<String, dynamic> _dashboard = {};
  Map<String, dynamic> _reviewsSummary = {};
  List<Map<String, dynamic>> _reviews = [];
  List<DeliveryAssignmentModel> _assignments = [];
  List<DeliveryAssignmentModel> _history = [];
  bool _loading = false;
  bool _isOffline = false;
  bool _isNetworkAvailable = false;
  String? _error;

  Map<String, dynamic> get dashboard => _dashboard;
  Map<String, dynamic> get reviewsSummary => _reviewsSummary;
  List<Map<String, dynamic>> get reviews => _reviews;
  List<DeliveryAssignmentModel> get assignments => _assignments;
  List<DeliveryAssignmentModel> get history => _history;
  bool get isLoading => _loading;
  bool get isOffline => _isOffline;
  bool get isNetworkAvailable => _isNetworkAvailable;
  String? get error => _error;

  void setDeliveryPersonId(String id) {
    _deliveryPersonId = id;
  }

  List<DeliveryAssignmentModel> get activeDeliveries => _assignments
      .where(
        (a) =>
            a.assignmentStatus == 'ACCEPTED' ||
            a.assignmentStatus == 'PICKED_UP',
      )
      .toList();

  Future<void> loadAll({
    String historyFilter = 'all',
    bool silent = false,
  }) async {
    if (_loading) return;
    if (!silent) _loading = true;
    _error = null;
    notifyListeners();
    await _loadFromCache();

    _isNetworkAvailable = await ApiConfig.hasNetwork();
    if (!_isNetworkAvailable) _isOffline = true;

    try {
      await Future.wait([
        loadDashboard(),
        loadAssignments(),
        loadHistory(filter: historyFilter),
        loadReviews(),
      ]);
      _isOffline = false;
      try {
        await _saveCache();
      } catch (_) {
        // Keep the live result even when a local cache write fails.
      }
    } on ApiException catch (e) {
      _isOffline =
          e.isConnectionError ||
          e.statusCode == 0 ||
          (e.statusCode ?? 0) >= 500;
      _error = _isOffline
          ? 'Service temporarily unavailable. Showing saved information.'
          : e.message;
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  Future<void> _loadFromCache() async {
    if (_deliveryPersonId.isEmpty) return;
    try {
      final dashboard = await _cache.read(_deliveryPersonId, 'dashboard');
      if (dashboard is Map) _dashboard = dashboard.cast<String, dynamic>();
      final assignments = await _cache.read(_deliveryPersonId, 'assignments');
      if (assignments is List) {
        _assignments = assignments
            .map(
              (e) => DeliveryAssignmentModel.fromJson(
                (e as Map).cast<String, dynamic>(),
              ),
            )
            .toList();
      }
      final history = await _cache.read(_deliveryPersonId, 'history');
      if (history is List) {
        _history = history
            .map(
              (e) => DeliveryAssignmentModel.fromJson(
                (e as Map).cast<String, dynamic>(),
              ),
            )
            .toList();
      }
      final reviews = await _cache.read(_deliveryPersonId, 'reviews');
      if (reviews is List)
        _reviews = reviews
            .map((e) => (e as Map).cast<String, dynamic>())
            .toList();
      final summary = await _cache.read(_deliveryPersonId, 'reviews_summary');
      if (summary is Map) _reviewsSummary = summary.cast<String, dynamic>();
      notifyListeners();
    } catch (_) {
      // A damaged or older cache should not prevent fresh server data from loading.
    }
  }

  Future<void> _saveCache() async {
    if (_deliveryPersonId.isEmpty) return;
    await _cache.save(_deliveryPersonId, 'dashboard', _dashboard);
    await _cache.save(_deliveryPersonId, 'reviews', _reviews);
    await _cache.save(_deliveryPersonId, 'reviews_summary', _reviewsSummary);
    await _cache.save(
      _deliveryPersonId,
      'assignments',
      _assignments.map(_assignmentToJson).toList(),
    );
    await _cache.save(
      _deliveryPersonId,
      'history',
      _history.map(_assignmentToJson).toList(),
    );
  }

  Map<String, dynamic> _assignmentToJson(DeliveryAssignmentModel item) => {
    'id': item.id,
    'order_id': item.orderId,
    'order_reference': item.orderReference,
    'order_status': item.orderStatus,
    'assignment_status': item.assignmentStatus,
    'payment_status': item.paymentStatus,
    'total_cents': item.totalCents,
    'delivery_address_snapshot': item.deliveryAddress,
    'delivery_area': item.deliveryArea,
    'customer_name': item.customerName,
    'customer_phone': item.customerPhone,
    'customer_instructions': item.customerInstructions,
    'assigned_at': item.assignedAt,
    'completed_at': item.completedAt,
  };

  Future<void> loadDashboard() async {
    _dashboard = await _api.get('/delivery/dashboard');
    notifyListeners();
  }

  Future<void> loadAssignments() async {
    final res = await _api.get('/delivery/assignments');
    final raw = (res['data'] as List?) ?? const [];
    _assignments = raw
        .map(
          (e) => DeliveryAssignmentModel.fromJson(
            (e as Map).cast<String, dynamic>(),
          ),
        )
        .toList();
    notifyListeners();
  }

  Future<void> loadHistory({String filter = 'all'}) async {
    final res = await _api.get('/delivery/history?filter=$filter');
    final raw = (res['data'] as List?) ?? const [];
    _history = raw
        .map(
          (e) => DeliveryAssignmentModel.fromJson(
            (e as Map).cast<String, dynamic>(),
          ),
        )
        .toList();
    notifyListeners();
  }

  Future<void> loadReviews() async {
    final res = await _api.get('/delivery/reviews');
    final raw = (res['data'] as List?) ?? const [];
    _reviews = raw.map((e) => (e as Map).cast<String, dynamic>()).toList();
    if (res['summary'] is Map) {
      _reviewsSummary = (res['summary'] as Map).cast<String, dynamic>();
    }
    notifyListeners();
  }

  Future<Map<String, dynamic>?> getAssignmentDetail(String assignmentId) async {
    try {
      final res = await _api.get('/delivery/assignments/$assignmentId');
      return (res['data'] as Map).cast<String, dynamic>();
    } on ApiException catch (e) {
      _error = e.message;
      notifyListeners();
      return null;
    }
  }

  Future<bool> toggleAvailability(bool available) async {
    _error = null;
    try {
      await _api.put(
        '/delivery/availability',
        body: {'is_available': available},
      );
      await loadDashboard();
      return true;
    } on ApiException catch (e) {
      _error = e.message;
      notifyListeners();
      return false;
    }
  }

  Future<bool> performAction(
    String assignmentId,
    String action, {
    Map<String, dynamic>? body,
  }) async {
    _error = null;
    try {
      await _api.post(
        '/delivery/assignments/$assignmentId/$action',
        body: body,
      );
      await Future.wait([loadDashboard(), loadAssignments(), loadHistory()]);
      return true;
    } on ApiException catch (e) {
      _error = e.message;
      notifyListeners();
      return false;
    }
  }
}
