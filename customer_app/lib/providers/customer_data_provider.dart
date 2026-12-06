import 'dart:convert';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../database/local_database.dart';
import '../models/customer_models.dart';
import '../services/api_client.dart';
import '../services/api_config.dart';

class CustomerDataProvider extends ChangeNotifier {
  CustomerDataProvider(this._api, this._localDb);

  final CustomerApiClient _api;
  final CustomerLocalDatabase _localDb;

  String _customerId = '';
  bool _loading = false;
  bool _isRefreshing = false;
  bool _isOffline = false;
  bool _connectionFailed = false;
  bool _hasLocalCartChanges = false;
  DateTime? _lastRefreshedAt;
  String? _error;

  List<CustomerCategory> _categories = [];
  List<CustomerProduct> _products = [];
  Set<String> _favouriteIds = {};
  List<CustomerAddress> _addresses = [];
  List<CartItemModel> _cartItems = [];
  List<Map<String, dynamic>> _orders = [];
  List<String> _cartNotices = [];
  int _deliveryFeeCents = 25000;

  bool get isLoading => _loading;
  bool get isRefreshing => _isRefreshing;
  bool get isOffline => _isOffline;
  bool get connectionFailed => _connectionFailed;
  DateTime? get lastRefreshedAt => _lastRefreshedAt;
  String? get error => _error;
  List<CustomerCategory> get categories => _categories;
  List<CustomerProduct> get products => _products;
  Set<String> get favouriteIds => _favouriteIds;
  List<CustomerAddress> get addresses => _addresses;
  List<CartItemModel> get cartItems => _cartItems;
  List<Map<String, dynamic>> get orders => _orders;
  List<String> get cartNotices => _cartNotices;
  int get deliveryFeeCents => _deliveryFeeCents;

  int get cartItemCount {
    int total = 0;
    for (final item in _cartItems) {
      total += item.quantity;
    }
    return total;
  }

  int get cartSubtotalCents {
    int total = 0;
    for (final item in _cartItems) {
      total += item.lineTotalCents;
    }
    return total;
  }

  int get cartTotalSavingsCents {
    int total = 0;
    for (final item in _cartItems) {
      total += item.savingsCents;
    }
    return total;
  }

  List<CustomerProduct> get offerProducts =>
      _products.where((p) => p.offerActive && p.isAvailable).toList();

  List<CustomerProduct> get favouriteProducts =>
      _products.where((p) => _favouriteIds.contains(p.id)).toList();

  void setCustomerId(String id) {
    if (_customerId != id) {
      _customerId = id;
      _favouriteIds = {};
      _cartItems = [];
      _orders = [];
      _addresses = [];
      _cartNotices = [];
      _hasLocalCartChanges = false;
      if (_customerId.isNotEmpty) {
        _loadFromLocalCache();
      } else {
        notifyListeners();
      }
    }
  }

  Future<void> clearAllForServerSwitch() async {
    _customerId = '';
    _categories = [];
    _products = [];
    _favouriteIds = {};
    _addresses = [];
    _cartItems = [];
    _orders = [];
    _cartNotices = [];
    _hasLocalCartChanges = false;
    _lastRefreshedAt = null;
    _error = null;
    await _localDb.clearAllCachedData();
    notifyListeners();
  }

  Future<bool> checkBackendReachability() async {
    try {
      final conn = await Connectivity().checkConnectivity();
      if (conn.every((c) => c == ConnectivityResult.none)) {
        return false;
      }
    } catch (_) {}

    try {
      final res = await http
          .get(Uri.parse('${ApiConfig.baseUrl}/health'))
          .timeout(const Duration(seconds: 4));
      return res.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  Future<void> loadAll({bool silent = false}) async {
    if (!silent) {
      _loading = true;
    }
    _isRefreshing = true;
    _error = null;
    notifyListeners();

    await _loadFromLocalCache();

    final reachable = await checkBackendReachability();
    _isOffline = !reachable;
    _connectionFailed = !reachable;

    if (reachable) {
      try {
        await Future.wait([
          loadCategories(),
          loadProducts(),
          loadFavourites(),
          loadAddresses(),
          loadOrders(),
        ]);

        if (_hasLocalCartChanges) {
          await _reconcileLocalCartWithServer();
        } else {
          await loadCart();
          await _reconcileCartNoticesOnly();
        }

        _lastRefreshedAt = DateTime.now();
        await _localDb.insertRow('cache_meta', {
          'meta_key': 'last_refresh_$_customerId',
          'meta_value': _lastRefreshedAt!.toIso8601String(),
          'updated_at': _lastRefreshedAt!.toIso8601String(),
        });
        _connectionFailed = false;
      } on ApiException catch (e) {
        if (e.code == 'NETWORK' || e.code == 'TIMEOUT' || e.statusCode == 0) {
          _isOffline = true;
          _connectionFailed = true;
        } else {
          _error = e.message;
        }
      }
    }

    _loading = false;
    _isRefreshing = false;
    notifyListeners();
  }

  Future<void> _loadFromLocalCache() async {
    try {
      final catRows = await _localDb.queryRows('cached_categories', orderBy: 'name ASC');
      if (catRows.isNotEmpty) {
        _categories = catRows
            .map((r) => CustomerCategory(
                  id: (r['id'] ?? '').toString(),
                  name: (r['name'] ?? '').toString(),
                  description: (r['description'] ?? '').toString(),
                  imageRef: r['image_ref']?.toString(),
                ))
            .toList();
      }

      final prodRows = await _localDb.queryRows('cached_products', orderBy: 'name ASC');
      if (prodRows.isNotEmpty) {
        _products = prodRows.map((r) {
          final orig = (r['original_price_cents'] as num?)?.toInt() ??
              (r['price_cents'] as num?)?.toInt() ??
              0;
          final eff = (r['effective_price_cents'] as num?)?.toInt() ??
              (r['price_cents'] as num?)?.toInt() ??
              orig;
          final active = (r['offer_active'] as num?)?.toInt() == 1;
          final pct = (r['discount_percentage'] as num?)?.toInt() ?? 0;
          return CustomerProduct(
            id: (r['id'] ?? '').toString(),
            categoryId: (r['category_id'] ?? '').toString(),
            categoryName: (r['category_name'] ?? '').toString(),
            name: (r['name'] ?? '').toString(),
            description: (r['description'] ?? '').toString(),
            priceCents: eff,
            originalPriceCents: orig,
            imageRef: r['image_ref']?.toString(),
            isAvailable: (r['is_available'] as num?)?.toInt() == 1,
            discountEnabled: (r['discount_enabled'] as num?)?.toInt() == 1,
            discountPercentage: pct,
            offerStartDate: r['offer_start_date']?.toString(),
            offerEndDate: r['offer_end_date']?.toString(),
            offerActive: active && pct > 0 && eff < orig,
            discountAmountCents: (r['discount_amount_cents'] as num?)?.toInt() ?? 0,
            effectivePriceCents: eff,
          );
        }).toList();
      }

      if (_customerId.isNotEmpty) {
        final metaRows = await _localDb.queryRows(
          'cache_meta',
          where: 'meta_key = ?',
          whereArgs: ['last_refresh_$_customerId'],
        );
        if (metaRows.isNotEmpty) {
          _lastRefreshedAt = DateTime.tryParse((metaRows.first['meta_value'] ?? '').toString());
        }

        final dirtyRows = await _localDb.queryRows(
          'cache_meta',
          where: 'meta_key = ?',
          whereArgs: ['cart_dirty_$_customerId'],
        );
        _hasLocalCartChanges = dirtyRows.isNotEmpty && dirtyRows.first['meta_value'] == '1';

        final favRows = await _localDb.queryRows(
          'cached_favourites',
          where: 'customer_id = ?',
          whereArgs: [_customerId],
        );
        _favouriteIds = favRows.map((r) => (r['product_id'] ?? '').toString()).toSet();

        final cartRows = await _localDb.queryRows(
          'local_cart_items',
          where: 'customer_id = ?',
          whereArgs: [_customerId],
        );
        _cartItems = cartRows.map((r) {
          final unit = (r['unit_price_cents'] as num?)?.toInt() ?? 0;
          final orig = (r['original_price_cents'] as num?)?.toInt() ?? unit;
          return CartItemModel(
            productId: (r['product_id'] ?? '').toString(),
            productName: (r['product_name'] ?? '').toString(),
            unitPriceCents: unit,
            originalPriceCents: orig > 0 ? orig : unit,
            discountPercentage: (r['discount_percentage'] as num?)?.toInt() ?? 0,
            imageRef: r['image_ref']?.toString(),
            quantity: (r['quantity'] as num?)?.toInt() ?? 1,
          );
        }).toList();

        final orderRows = await _localDb.queryRows(
          'cached_orders',
          where: 'customer_id = ?',
          whereArgs: [_customerId],
          orderBy: 'created_at DESC',
        );
        _orders = orderRows
            .map((r) => <String, dynamic>{
                  'id': r['id'],
                  'order_reference': r['order_reference'],
                  'order_status': r['order_status'],
                  'payment_status': r['payment_status'],
                  'total_cents': r['total_cents'],
                  'delivery_address_snapshot': r['delivery_address_snapshot'],
                  'created_at': r['created_at'],
                })
            .toList();
      }
      notifyListeners();
    } catch (_) {}
  }

  Future<void> _reconcileLocalCartWithServer() async {
    final notices = <String>[];
    final localCopy = List<CartItemModel>.from(_cartItems);

    await _api.delete('/customer/cart');
    for (final item in localCopy) {
      CustomerProduct? match;
      for (final p in _products) {
        if (p.id == item.productId) {
          match = p;
          break;
        }
      }
      if (match == null) {
        notices.add('${item.productName} is no longer on the menu.');
        continue;
      }
      if (!match.isAvailable) {
        notices.add('${match.name} is currently unavailable. Please remove it before checkout.');
      }
      if (match.effectivePriceCents != item.unitPriceCents) {
        notices.add(
          '${match.name} price updated from ${LkrHelper.format(item.unitPriceCents)} to ${LkrHelper.format(match.effectivePriceCents)}.',
        );
      }
      await _api.put('/customer/cart', body: {'product_id': item.productId, 'quantity': item.quantity});
    }

    _cartNotices = notices;
    _hasLocalCartChanges = false;
    await _markCartDirty(false);
    await loadCart();
  }

  Future<void> _reconcileCartNoticesOnly() async {
    final notices = <String>[];
    for (final item in _cartItems) {
      for (final p in _products) {
        if (p.id == item.productId && !p.isAvailable) {
          notices.add('${p.name} is currently unavailable.');
        }
      }
    }
    _cartNotices = notices;
  }

  void clearCartNotices() {
    _cartNotices = [];
    notifyListeners();
  }

  Future<void> _markCartDirty(bool dirty) async {
    if (_customerId.isEmpty) return;
    await _localDb.insertRow('cache_meta', {
      'meta_key': 'cart_dirty_$_customerId',
      'meta_value': dirty ? '1' : '0',
      'updated_at': DateTime.now().toIso8601String(),
    });
  }

  Future<void> loadCategories() async {
    final res = await _api.get('/customer/categories');
    final raw = (res['data'] as List?) ?? const [];
    _categories = raw.map((e) => CustomerCategory.fromJson((e as Map).cast<String, dynamic>())).toList();
    _isOffline = false;
    final now = DateTime.now().toIso8601String();
    await _localDb.runInTransaction((txn) async {
      await txn.delete('cached_categories');
      for (final c in _categories) {
        await txn.insert('cached_categories', {
          'id': c.id,
          'name': c.name,
          'description': c.description,
          'image_ref': c.imageRef,
          'is_active': 1,
          'updated_at': now,
        });
      }
    });
    notifyListeners();
  }

  Future<void> loadProducts({String? categoryId, String? search}) async {
    final params = <String, String>{};
    if (categoryId != null && categoryId.isNotEmpty) params['categoryId'] = categoryId;
    if (search != null && search.trim().isNotEmpty) params['search'] = search.trim();
    final res = await _api.get('/customer/products', queryParams: params);
    final raw = (res['data'] as List?) ?? const [];
    _deliveryFeeCents = (res['delivery_fee_cents'] as num?)?.toInt() ?? _deliveryFeeCents;
    final fetched = raw.map((e) => CustomerProduct.fromJson((e as Map).cast<String, dynamic>())).toList();
    if (params.isEmpty) {
      _products = fetched;
      final now = DateTime.now().toIso8601String();
      await _localDb.runInTransaction((txn) async {
        await txn.delete('cached_products');
        for (final p in _products) {
          await txn.insert('cached_products', {
            'id': p.id,
            'category_id': p.categoryId,
            'category_name': p.categoryName,
            'name': p.name,
            'description': p.description,
            'price_cents': p.effectivePriceCents,
            'original_price_cents': p.originalPriceCents,
            'discount_enabled': p.discountEnabled ? 1 : 0,
            'discount_percentage': p.discountPercentage,
            'offer_start_date': p.offerStartDate,
            'offer_end_date': p.offerEndDate,
            'offer_active': p.offerActive ? 1 : 0,
            'discount_amount_cents': p.discountAmountCents,
            'effective_price_cents': p.effectivePriceCents,
            'image_ref': p.imageRef,
            'is_available': p.isAvailable ? 1 : 0,
            'updated_at': now,
          });
        }
      });
    } else {
      _products = fetched;
    }
    notifyListeners();
  }

  Future<void> loadFavourites() async {
    final res = await _api.get('/customer/favourites');
    final raw = (res['data'] as List?) ?? const [];
    _favouriteIds = raw
        .map((e) => ((e as Map)['product_id'] ?? e['id'] ?? '').toString())
        .where((id) => id.isNotEmpty)
        .toSet();
    if (_customerId.isNotEmpty) {
      final now = DateTime.now().toIso8601String();
      await _localDb.runInTransaction((txn) async {
        await txn.delete('cached_favourites', where: 'customer_id = ?', whereArgs: [_customerId]);
        for (final pid in _favouriteIds) {
          await txn.insert('cached_favourites', {
            'customer_id': _customerId,
            'product_id': pid,
            'created_at': now,
          });
        }
      });
    }
    notifyListeners();
  }

  Future<void> toggleFavourite(String productId) async {
    if (_isOffline) {
      _error = 'Reconnect to update favourites.';
      notifyListeners();
      return;
    }
    final wasFav = _favouriteIds.contains(productId);
    if (wasFav) {
      _favouriteIds.remove(productId);
    } else {
      _favouriteIds.add(productId);
    }
    notifyListeners();
    try {
      if (wasFav) {
        await _api.delete('/customer/favourites/$productId');
      } else {
        await _api.post('/customer/favourites/$productId');
      }
      await loadFavourites();
    } on ApiException catch (e) {
      _error = e.message;
      if (wasFav) {
        _favouriteIds.add(productId);
      } else {
        _favouriteIds.remove(productId);
      }
      notifyListeners();
    }
  }

  Future<void> loadAddresses() async {
    final res = await _api.get('/customer/addresses');
    final raw = (res['data'] as List?) ?? const [];
    _addresses = raw.map((e) => CustomerAddress.fromJson((e as Map).cast<String, dynamic>())).toList();
    notifyListeners();
  }

  Future<bool> saveAddress({String? id, required Map<String, dynamic> body}) async {
    _error = null;
    try {
      if (id == null) {
        await _api.post('/customer/addresses', body: body);
      } else {
        await _api.put('/customer/addresses/$id', body: body);
      }
      await loadAddresses();
      return true;
    } on ApiException catch (e) {
      _error = e.message;
      notifyListeners();
      return false;
    }
  }

  Future<bool> deleteAddress(String id) async {
    _error = null;
    try {
      await _api.delete('/customer/addresses/$id');
      await loadAddresses();
      return true;
    } on ApiException catch (e) {
      _error = e.message;
      notifyListeners();
      return false;
    }
  }

  Future<void> loadCart() async {
    final res = await _api.get('/customer/cart');
    final raw = (res['data'] as List?) ?? (res['items'] as List?) ?? const [];
    _deliveryFeeCents = (res['delivery_fee_cents'] as num?)?.toInt() ?? _deliveryFeeCents;
    _cartItems = raw.map((e) => CartItemModel.fromJson((e as Map).cast<String, dynamic>())).toList();
    await _saveLocalCart();
    notifyListeners();
  }

  Future<void> _saveLocalCart() async {
    if (_customerId.isEmpty) return;
    final now = DateTime.now().toIso8601String();
    await _localDb.runInTransaction((txn) async {
      await txn.delete('local_cart_items', where: 'customer_id = ?', whereArgs: [_customerId]);
      for (final item in _cartItems) {
        await txn.insert('local_cart_items', {
          'id': '${_customerId}_${item.productId}',
          'customer_id': _customerId,
          'product_id': item.productId,
          'product_name': item.productName,
          'unit_price_cents': item.unitPriceCents,
          'original_price_cents': item.originalPriceCents,
          'discount_percentage': item.discountPercentage,
          'image_ref': item.imageRef,
          'quantity': item.quantity,
          'updated_at': now,
        });
      }
    });
  }

  int quantityInCart(String productId) {
    for (final item in _cartItems) {
      if (item.productId == productId) return item.quantity;
    }
    return 0;
  }

  Future<bool> setCartQuantity(CustomerProduct product, int quantity) async {
    _error = null;
    if (_isOffline) {
      await _updateLocalCartItem(
        productId: product.id,
        productName: product.name,
        unitPriceCents: product.effectivePriceCents,
        originalPriceCents: product.originalPriceCents,
        discountPercentage: product.offerActive ? product.discountPercentage : 0,
        imageRef: product.imageRef,
        quantity: quantity,
      );
      return true;
    }
    try {
      if (quantity <= 0) {
        await _api.delete('/customer/cart/${product.id}');
      } else {
        await _api.put('/customer/cart', body: {'product_id': product.id, 'quantity': quantity});
      }
      await loadCart();
      return true;
    } on ApiException catch (e) {
      if (e.code == 'NETWORK' || e.code == 'TIMEOUT' || e.statusCode == 0) {
        _isOffline = true;
        await _updateLocalCartItem(
          productId: product.id,
          productName: product.name,
          unitPriceCents: product.effectivePriceCents,
          originalPriceCents: product.originalPriceCents,
          discountPercentage: product.offerActive ? product.discountPercentage : 0,
          imageRef: product.imageRef,
          quantity: quantity,
        );
        return true;
      }
      _error = e.message;
      notifyListeners();
      return false;
    }
  }

  Future<bool> updateCartItemQuantity(String productId, int quantity) async {
    _error = null;
    CartItemModel? existing;
    for (final item in _cartItems) {
      if (item.productId == productId) {
        existing = item;
        break;
      }
    }
    if (_isOffline && existing != null) {
      await _updateLocalCartItem(
        productId: existing.productId,
        productName: existing.productName,
        unitPriceCents: existing.unitPriceCents,
        originalPriceCents: existing.originalPriceCents,
        discountPercentage: existing.discountPercentage,
        imageRef: existing.imageRef,
        quantity: quantity,
      );
      return true;
    }
    try {
      if (quantity <= 0) {
        await _api.delete('/customer/cart/$productId');
      } else {
        await _api.put('/customer/cart', body: {'product_id': productId, 'quantity': quantity});
      }
      await loadCart();
      return true;
    } on ApiException catch (e) {
      if ((e.code == 'NETWORK' || e.code == 'TIMEOUT' || e.statusCode == 0) && existing != null) {
        _isOffline = true;
        await _updateLocalCartItem(
          productId: existing.productId,
          productName: existing.productName,
          unitPriceCents: existing.unitPriceCents,
          originalPriceCents: existing.originalPriceCents,
          discountPercentage: existing.discountPercentage,
          imageRef: existing.imageRef,
          quantity: quantity,
        );
        return true;
      }
      _error = e.message;
      notifyListeners();
      return false;
    }
  }

  Future<void> _updateLocalCartItem({
    required String productId,
    required String productName,
    required int unitPriceCents,
    int? originalPriceCents,
    int discountPercentage = 0,
    String? imageRef,
    required int quantity,
  }) async {
    final updated = <CartItemModel>[];
    bool found = false;
    for (final item in _cartItems) {
      if (item.productId == productId) {
        found = true;
        if (quantity > 0) {
          updated.add(CartItemModel(
            productId: productId,
            productName: productName,
            unitPriceCents: unitPriceCents,
            originalPriceCents: originalPriceCents ?? unitPriceCents,
            discountPercentage: discountPercentage,
            imageRef: imageRef,
            quantity: quantity,
          ));
        }
      } else {
        updated.add(item);
      }
    }
    if (!found && quantity > 0) {
      updated.add(CartItemModel(
        productId: productId,
        productName: productName,
        unitPriceCents: unitPriceCents,
        originalPriceCents: originalPriceCents ?? unitPriceCents,
        discountPercentage: discountPercentage,
        imageRef: imageRef,
        quantity: quantity,
      ));
    }
    _cartItems = updated;
    _hasLocalCartChanges = true;
    await _saveLocalCart();
    await _markCartDirty(true);
    notifyListeners();
  }

  Future<void> clearCart() async {
    if (_isOffline) {
      _cartItems = [];
      _hasLocalCartChanges = true;
      await _saveLocalCart();
      await _markCartDirty(true);
      notifyListeners();
      return;
    }
    try {
      await _api.delete('/customer/cart');
      _cartItems = [];
      await _saveLocalCart();
      await _markCartDirty(false);
      notifyListeners();
    } on ApiException catch (e) {
      _error = e.message;
      notifyListeners();
    }
  }

  Future<void> loadOrders() async {
    final res = await _api.get('/customer/orders');
    final raw = (res['data'] as List?) ?? const [];
    _orders = raw.map((e) => (e as Map).cast<String, dynamic>()).toList();
    if (_customerId.isNotEmpty) {
      final now = DateTime.now().toIso8601String();
      await _localDb.runInTransaction((txn) async {
        await txn.delete('cached_orders', where: 'customer_id = ?', whereArgs: [_customerId]);
        for (final o in _orders) {
          await txn.insert('cached_orders', {
            'id': (o['id'] ?? '').toString(),
            'customer_id': _customerId,
            'order_reference': (o['order_reference'] ?? '').toString(),
            'order_status': (o['order_status'] ?? o['status'] ?? 'PENDING').toString(),
            'payment_status': (o['payment_status'] ?? '').toString(),
            'total_cents': (o['total_cents'] as num?)?.toInt() ?? 0,
            'delivery_address_snapshot': (o['delivery_address_snapshot'] ?? '').toString(),
            'items_json': jsonEncode(o['items'] ?? const []),
            'created_at': (o['created_at'] ?? now).toString(),
            'updated_at': now,
          });
        }
      });
    }
    notifyListeners();
  }

  Future<Map<String, dynamic>?> getOrderDetail(String orderId) async {
    try {
      final res = await _api.get('/customer/orders/$orderId');
      return (res['data'] as Map).cast<String, dynamic>();
    } on ApiException catch (e) {
      _error = e.message;
      notifyListeners();
      return null;
    }
  }

  Future<Map<String, dynamic>?> placeOrder({
    required String addressId,
    required String checkoutRequestId,
    String? instructions,
    bool confirmPriceChanges = false,
  }) async {
    _error = null;
    if (_isOffline) {
      _error = 'You are offline. Reconnect to place your order.';
      notifyListeners();
      return null;
    }
    try {
      final itemsPayload = _cartItems
          .map((item) => {
                'product_id': item.productId,
                'quantity': item.quantity,
                'expected_unit_price_cents': item.unitPriceCents,
              })
          .toList();

      final res = await _api.post('/customer/orders', body: {
        'address_id': addressId,
        'checkout_request_id': checkoutRequestId,
        'items': itemsPayload,
        'customer_instructions': instructions ?? '',
        'confirm_price_changes': confirmPriceChanges,
      });

      _hasLocalCartChanges = false;
      _cartNotices = [];
      await _markCartDirty(false);
      await loadCart();
      await loadOrders();
      return (res['data'] as Map).cast<String, dynamic>();
    } on ApiException catch (e) {
      _error = e.message;
      notifyListeners();
      return null;
    }
  }

  Future<bool> cancelOrder(String orderId, {String? reason}) async {
    _error = null;
    try {
      await _api.post('/customer/orders/$orderId/cancel', body: {
        'reason': reason ?? 'Cancelled by customer',
      });
      await loadOrders();
      return true;
    } on ApiException catch (e) {
      _error = e.message;
      notifyListeners();
      return false;
    }
  }

  Future<bool> submitReview(
    String orderId,
    int rating,
    String comment, {
    int? deliveryRating,
    String? deliveryComment,
  }) async {
    _error = null;
    try {
      final payload = <String, dynamic>{
        'rating': rating,
        'comment': comment.trim(),
      };
      if (deliveryRating != null) {
        payload['delivery_rating'] = deliveryRating;
      }
      if (deliveryComment != null) {
        payload['delivery_comment'] = deliveryComment.trim();
      }
      await _api.post('/customer/orders/$orderId/review', body: payload);
      return true;
    } on ApiException catch (e) {
      _error = e.message;
      notifyListeners();
      return false;
    }
  }

  Future<bool> reorderFromDetail(Map<String, dynamic> orderDetail) async {
    final items = (orderDetail['items'] as List?) ?? const [];
    if (items.isEmpty) return false;
    try {
      for (final raw in items) {
        final m = (raw as Map).cast<String, dynamic>();
        final pid = (m['product_id'] ?? '').toString();
        final qty = (m['quantity'] as num?)?.toInt() ?? 1;
        if (pid.isNotEmpty) {
          await _api.put('/customer/cart', body: {'product_id': pid, 'quantity': qty});
        }
      }
      await loadCart();
      return true;
    } on ApiException catch (e) {
      _error = e.message;
      notifyListeners();
      return false;
    }
  }
}
