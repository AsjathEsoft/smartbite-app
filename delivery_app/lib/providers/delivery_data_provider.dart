import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import '../models/delivery_models.dart';
import '../services/api_client.dart';

class DeliveryDataProvider extends ChangeNotifier {
  DeliveryDataProvider(this._api);

  final DeliveryApiClient _api;

  Map<String, dynamic> _dashboard = {};
  Map<String, dynamic> _reviewsSummary = {};
  List<Map<String, dynamic>> _reviews = [];
  List<DeliveryAssignmentModel> _assignments = [];
  List<DeliveryAssignmentModel> _history = [];
  bool _loading = false;
  bool _isOffline = false;
  String? _error;

  Map<String, dynamic> get dashboard => _dashboard;
  Map<String, dynamic> get reviewsSummary => _reviewsSummary;
  List<Map<String, dynamic>> get reviews => _reviews;
  List<DeliveryAssignmentModel> get assignments => _assignments;
  List<DeliveryAssignmentModel> get history => _history;
  bool get isLoading => _loading;
  bool get isOffline => _isOffline;
  String? get error => _error;

  List<DeliveryAssignmentModel> get activeDeliveries => _assignments
      .where((a) => a.assignmentStatus == 'ACCEPTED' || a.assignmentStatus == 'PICKED_UP')
      .toList();

  Future<void> loadAll({String historyFilter = 'all'}) async {
    _loading = true;
    _error = null;
    notifyListeners();

    try {
      final conn = await Connectivity().checkConnectivity();
      _isOffline = conn.every((c) => c == ConnectivityResult.none);
    } catch (_) {
      _isOffline = false;
    }

    try {
      await Future.wait([
        loadDashboard(),
        loadAssignments(),
        loadHistory(filter: historyFilter),
        loadReviews(),
      ]);
      _isOffline = false;
    } on ApiException catch (e) {
      _error = e.message;
      if (e.statusCode == 0) _isOffline = true;
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  Future<void> loadDashboard() async {
    _dashboard = await _api.get('/delivery/dashboard');
    notifyListeners();
  }

  Future<void> loadAssignments() async {
    final res = await _api.get('/delivery/assignments');
    final raw = (res['data'] as List?) ?? const [];
    _assignments = raw
        .map((e) => DeliveryAssignmentModel.fromJson((e as Map).cast<String, dynamic>()))
        .toList();
    notifyListeners();
  }

  Future<void> loadHistory({String filter = 'all'}) async {
    final res = await _api.get('/delivery/history?filter=$filter');
    final raw = (res['data'] as List?) ?? const [];
    _history = raw
        .map((e) => DeliveryAssignmentModel.fromJson((e as Map).cast<String, dynamic>()))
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
      await _api.put('/delivery/availability', body: {'is_available': available});
      await loadDashboard();
      return true;
    } on ApiException catch (e) {
      _error = e.message;
      notifyListeners();
      return false;
    }
  }

  Future<bool> performAction(String assignmentId, String action, {Map<String, dynamic>? body}) async {
    _error = null;
    try {
      await _api.post('/delivery/assignments/$assignmentId/$action', body: body);
      await Future.wait([loadDashboard(), loadAssignments(), loadHistory()]);
      return true;
    } on ApiException catch (e) {
      _error = e.message;
      notifyListeners();
      return false;
    }
  }
}
