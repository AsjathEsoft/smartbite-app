import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:sqflite/sqflite.dart';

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
  bool _hasPendingFavouriteChanges = false;
  bool _needsPriceConfirmation = false;
  bool _isNetworkAvailable = false;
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
  bool get isNetworkAvailable => _isNetworkAvailable;
  bool get hasPendingChanges => _hasPendingFavouriteChanges;
  bool get needsPriceConfirmation => _needsPriceConfirmation;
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
      _hasPendingFavouriteChanges = false;
      _needsPriceConfirmation = false;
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
    _needsPriceConfirmation = false;
    _lastRefreshedAt = null;
    _error = null;
    await _localDb.clearAllCachedData();
    notifyListeners();
  }

  Future<bool> checkBackendReachability() async {
    _isNetworkAvailable = await ApiConfig.hasNetwork();

    if (!_isNetworkAvailable) return false;

    try {
      final res = await http
          .get(Uri.parse('${ApiConfig.baseUrl}/health'))
          .timeout(const Duration(seconds: 4));
      if (res.statusCode != 200) return false;
      final body = jsonDecode(res.body);
      return body is Map &&
          body['status'] == 'UP' &&
          body['database'] == 'postgresql-connected';
    } catch (_) {
      return false;
    }
  }

  Future<void> loadAll({bool silent = false}) async {
    if (_isRefreshing || _customerId.isEmpty) return;
    if (!silent) {
      _loading = true;
    }
    _isRefreshing = true;
    _error = null;
    notifyListeners();

    try {
      await _loadFromLocalCache();

      final reachable = await checkBackendReachability();
      _isOffline = !reachable;
      _connectionFailed = !reachable;

      if (reachable) {
        await _syncPendingFavourites();
        await Future.wait([
          loadCategories(),
          loadProducts(),
          loadFavourites(),
          loadAddresses(),
          loadOrders(),
        ]);

        await loadCart();
        await _reconcileCartNoticesOnly();

        _lastRefreshedAt = DateTime.now();
        await _localDb.insertRow('cache_meta', {
          'meta_key': 'last_refresh_$_customerId',
          'meta_value': _lastRefreshedAt!.toIso8601String(),
          'updated_at': _lastRefreshedAt!.toIso8601String(),
        });
        _connectionFailed = false;
      }
    } on ApiException catch (e) {
      if (e.isConnectionError ||
          e.code == 'NETWORK' ||
          e.code == 'TIMEOUT' ||
          e.statusCode == 0) {
        _isOffline = true;
        _connectionFailed = true;
      } else {
        _error = e.message;
      }
    } catch (_) {
      _isOffline = !_isNetworkAvailable;
      _connectionFailed = true;
      _error = _isNetworkAvailable
          ? 'Service temporarily unavailable. Please try again.'
          : 'You’re offline. You can still browse saved dishes.';
    } finally {
      _loading = false;
      _isRefreshing = false;
      notifyListeners();
    }
  }

  Future<void> _loadFromLocalCache() async {
    try {
      final catRows = await _localDb.queryRows(
        'cached_categories',
        orderBy: 'name ASC',
      );
      if (catRows.isNotEmpty) {
        _categories = catRows
            .map(
              (r) => CustomerCategory(
                id: (r['id'] ?? '').toString(),
                name: (r['name'] ?? '').toString(),
                description: (r['description'] ?? '').toString(),
                imageRef: r['image_ref']?.toString(),
              ),
            )
            .toList();
      }

      final prodRows = await _localDb.queryRows(
        'cached_products',
        orderBy: 'name ASC',
      );
      if (prodRows.isNotEmpty) {
        _products = prodRows.map((r) {
          final orig =
              (r['original_price_cents'] as num?)?.toInt() ??
              (r['price_cents'] as num?)?.toInt() ??
              0;
          final eff =
              (r['effective_price_cents'] as num?)?.toInt() ??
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
            discountAmountCents:
                (r['discount_amount_cents'] as num?)?.toInt() ?? 0,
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
          _lastRefreshedAt = DateTime.tryParse(
            (metaRows.first['meta_value'] ?? '').toString(),
          );
        }

        final dirtyRows = await _localDb.queryRows(
          'cache_meta',
          where: 'meta_key = ?',
          whereArgs: ['cart_dirty_$_customerId'],
        );
        if (dirtyRows.isNotEmpty && dirtyRows.first['meta_value'] == '1') {
          await _localDb.deleteRows(
            'local_cart_items',
            where: 'customer_id = ?',
            whereArgs: [_customerId],
          );
          await _localDb.deleteRows(
            'cache_meta',
            where: 'meta_key = ?',
            whereArgs: ['cart_dirty_$_customerId'],
          );
        }

        final favRows = await _localDb.queryRows(
          'cached_favourites',
          where: 'customer_id = ?',
          whereArgs: [_customerId],
        );
        _favouriteIds = favRows
            .map((r) => (r['product_id'] ?? '').toString())
            .toSet();
        final pendingFavouriteRows = await _localDb.queryRows(
          'pending_favourite_changes',
          where: 'customer_id = ?',
          whereArgs: [_customerId],
        );
        _hasPendingFavouriteChanges = pendingFavouriteRows.isNotEmpty;
        for (final row in pendingFavouriteRows) {
          final productId = (row['product_id'] ?? '').toString();
          if ((row['is_favourite'] as num?)?.toInt() == 1) {
            _favouriteIds.add(productId);
          } else {
            _favouriteIds.remove(productId);
          }
        }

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
            discountPercentage:
                (r['discount_percentage'] as num?)?.toInt() ?? 0,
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
            .map(
              (r) => <String, dynamic>{
                'id': r['id'],
                'order_reference': r['order_reference'],
                'order_status': r['order_status'],
                'payment_status': r['payment_status'],
                'total_cents': r['total_cents'],
                'delivery_address_snapshot': r['delivery_address_snapshot'],
                'created_at': r['created_at'],
              },
            )
            .toList();
      }
      notifyListeners();
    } catch (_) {}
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

  Future<String> getOrCreateCheckoutRequestId() async {
    if (_customerId.isEmpty) {
      return 'chk_${DateTime.now().microsecondsSinceEpoch}';
    }
    final key = 'checkout_request_id_$_customerId';
    final existing = await _localDb.queryRows(
      'cache_meta',
      where: 'meta_key = ?',
      whereArgs: [key],
    );
    if (existing.isNotEmpty)
      return (existing.first['meta_value'] ?? '').toString();
    final requestId =
        'chk_${DateTime.now().microsecondsSinceEpoch}_${_customerId.hashCode.abs()}';
    await _localDb.insertRow('cache_meta', {
      'meta_key': key,
      'meta_value': requestId,
      'updated_at': DateTime.now().toIso8601String(),
    });
    return requestId;
  }

  Future<void> loadCategories() async {
    final res = await _api.get('/customer/categories');
    final raw = (res['data'] as List?) ?? const [];
    _categories = raw
        .map(
          (e) => CustomerCategory.fromJson((e as Map).cast<String, dynamic>()),
        )
        .toList();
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
    if (categoryId != null && categoryId.isNotEmpty)
      params['categoryId'] = categoryId;
    if (search != null && search.trim().isNotEmpty)
      params['search'] = search.trim();
    final res = await _api.get('/customer/products', queryParams: params);
    final raw = (res['data'] as List?) ?? const [];
    _deliveryFeeCents =
        (res['delivery_fee_cents'] as num?)?.toInt() ?? _deliveryFeeCents;
    final fetched = raw
        .map(
          (e) => CustomerProduct.fromJson((e as Map).cast<String, dynamic>()),
        )
        .toList();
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
      final pending = await _localDb.queryRows(
        'pending_favourite_changes',
        where: 'customer_id = ?',
        whereArgs: [_customerId],
      );
      _hasPendingFavouriteChanges = pending.isNotEmpty;
      for (final row in pending) {
        final productId = (row['product_id'] ?? '').toString();
        if ((row['is_favourite'] as num?)?.toInt() == 1) {
          _favouriteIds.add(productId);
        } else {
          _favouriteIds.remove(productId);
        }
      }
      final now = DateTime.now().toIso8601String();
      await _localDb.runInTransaction((txn) async {
        await txn.delete(
          'cached_favourites',
          where: 'customer_id = ?',
          whereArgs: [_customerId],
        );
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
    final wasFav = _favouriteIds.contains(productId);
    final isFavourite = !wasFav;
    _setFavouriteLocally(productId, isFavourite);
    if (_isOffline) {
      await _savePendingFavourite(productId, isFavourite);
      _error =
          'Your changes are saved. They will sync when you’re back online.';
      notifyListeners();
      return;
    }
    try {
      if (!isFavourite) {
        await _api.delete('/customer/favourites/$productId');
      } else {
        await _api.post('/customer/favourites/$productId');
      }
      await loadFavourites();
    } on ApiException catch (e) {
      if (e.isConnectionError || e.code == 'NETWORK' || e.statusCode == 0) {
        _isOffline = true;
        _connectionFailed = true;
        await _savePendingFavourite(productId, isFavourite);
        _error =
            'Your changes are saved. They will sync when you’re back online.';
        notifyListeners();
        return;
      }
      _error = e.message;
      _setFavouriteLocally(productId, wasFav);
      notifyListeners();
    }
  }

  void _setFavouriteLocally(String productId, bool isFavourite) {
    if (isFavourite) {
      _favouriteIds.add(productId);
    } else {
      _favouriteIds.remove(productId);
    }
    notifyListeners();
  }

  Future<void> _savePendingFavourite(String productId, bool isFavourite) async {
    if (_customerId.isEmpty) return;
    final now = DateTime.now().toIso8601String();
    await _localDb.runInTransaction((txn) async {
      if (isFavourite) {
        await txn.insert('cached_favourites', {
          'customer_id': _customerId,
          'product_id': productId,
          'created_at': now,
        }, conflictAlgorithm: ConflictAlgorithm.replace);
      } else {
        await txn.delete(
          'cached_favourites',
          where: 'customer_id = ? AND product_id = ?',
          whereArgs: [_customerId, productId],
        );
      }
      await txn.insert('pending_favourite_changes', {
        'customer_id': _customerId,
        'product_id': productId,
        'is_favourite': isFavourite ? 1 : 0,
        'updated_at': now,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    });
    _hasPendingFavouriteChanges = true;
  }

  Future<void> _syncPendingFavourites() async {
    if (_customerId.isEmpty) return;
    final pending = await _localDb.queryRows(
      'pending_favourite_changes',
      where: 'customer_id = ?',
      whereArgs: [_customerId],
      orderBy: 'updated_at ASC',
    );
    for (final row in pending) {
      final productId = (row['product_id'] ?? '').toString();
      final isFavourite = (row['is_favourite'] as num?)?.toInt() == 1;
      try {
        if (isFavourite) {
          await _api.post('/customer/favourites/$productId');
        } else {
          await _api.delete('/customer/favourites/$productId');
        }
        await _localDb.deleteRows(
          'pending_favourite_changes',
          where: 'customer_id = ? AND product_id = ?',
          whereArgs: [_customerId, productId],
        );
      } on ApiException catch (e) {
        if (e.isConnectionError || e.statusCode == 0) {
          _isOffline = true;
          _connectionFailed = true;
          break;
        }
        _error = e.message;
      }
    }
    final remaining = await _localDb.queryRows(
      'pending_favourite_changes',
      where: 'customer_id = ?',
      whereArgs: [_customerId],
    );
    _hasPendingFavouriteChanges = remaining.isNotEmpty;
  }

  Future<void> loadAddresses() async {
    final res = await _api.get('/customer/addresses');
    final raw = (res['data'] as List?) ?? const [];
    _addresses = raw
        .map(
          (e) => CustomerAddress.fromJson((e as Map).cast<String, dynamic>()),
        )
        .toList();
    notifyListeners();
  }

  Future<bool> saveAddress({
    String? id,
    required Map<String, dynamic> body,
  }) async {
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
    _deliveryFeeCents =
        (res['delivery_fee_cents'] as num?)?.toInt() ?? _deliveryFeeCents;
    final previousPrices = <String, int>{};
    for (final item in _cartItems) {
      previousPrices[item.productId] = item.unitPriceCents;
    }
    final updatedCart = raw
        .map((e) => CartItemModel.fromJson((e as Map).cast<String, dynamic>()))
        .toList();
    for (final item in updatedCart) {
      final oldPrice = previousPrices[item.productId];
      if (oldPrice != null && oldPrice != item.unitPriceCents) {
        _needsPriceConfirmation = true;
        if (!_cartNotices.any((notice) => notice.contains(item.productName))) {
          _cartNotices.add(
            '${item.productName} price changed. Please review your cart.',
          );
        }
      }
    }
    _cartItems = updatedCart;
    await _saveLocalCart();
    notifyListeners();
  }

  Future<void> _saveLocalCart() async {
    if (_customerId.isEmpty) return;
    final now = DateTime.now().toIso8601String();
    await _localDb.runInTransaction((txn) async {
      await txn.delete(
        'local_cart_items',
        where: 'customer_id = ?',
        whereArgs: [_customerId],
      );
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

  Future<bool> setCartQuantity(CustomerProduct product, int quantity) =>
      _updateCartQuantity(product.id, quantity);

  Future<bool> updateCartItemQuantity(String productId, int quantity) =>
      _updateCartQuantity(productId, quantity);

  Future<bool> _updateCartQuantity(String productId, int quantity) async {
    _error = null;
    if (_isOffline) {
      _error = 'Connect to the internet to update your cart.';
      notifyListeners();
      return false;
    }
    try {
      if (quantity <= 0) {
        await _api.delete('/customer/cart/$productId');
      } else {
        await _api.put(
          '/customer/cart',
          body: {'product_id': productId, 'quantity': quantity},
        );
      }
      await loadCart();
      return true;
    } on ApiException catch (e) {
      _isOffline = e.isConnectionError || e.statusCode == 0;
      _connectionFailed = _isOffline;
      _error = _isOffline
          ? 'Connect to the internet to update your cart.'
          : e.message;
      notifyListeners();
      return false;
    }
  }
  Future<void> clearCart() async {
    if (_isOffline) {
      _error = 'Connect to the internet to update your cart.';
      notifyListeners();
      return;
    }
    try {
      await _api.delete('/customer/cart');
      _cartItems = [];
      await _saveLocalCart();
      notifyListeners();
    } on ApiException catch (e) {
      _isOffline = e.isConnectionError || e.statusCode == 0;
      _connectionFailed = _isOffline;
      _error = _isOffline
          ? 'Connect to the internet to update your cart.'
          : e.message;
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
        await txn.delete(
          'cached_orders',
          where: 'customer_id = ?',
          whereArgs: [_customerId],
        );
        for (final o in _orders) {
          await txn.insert('cached_orders', {
            'id': (o['id'] ?? '').toString(),
            'customer_id': _customerId,
            'order_reference': (o['order_reference'] ?? '').toString(),
            'order_status': (o['order_status'] ?? o['status'] ?? 'PENDING')
                .toString(),
            'payment_status': (o['payment_status'] ?? '').toString(),
            'total_cents': (o['total_cents'] as num?)?.toInt() ?? 0,
            'delivery_address_snapshot': (o['delivery_address_snapshot'] ?? '')
                .toString(),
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
          .map(
            (item) => {
              'product_id': item.productId,
              'quantity': item.quantity,
              'expected_unit_price_cents': item.unitPriceCents,
            },
          )
          .toList();

      final res = await _api.post(
        '/customer/orders',
        body: {
          'address_id': addressId,
          'checkout_request_id': checkoutRequestId,
          'items': itemsPayload,
          'customer_instructions': instructions ?? '',
          'confirm_price_changes': confirmPriceChanges,
        },
      );
      _needsPriceConfirmation = false;
      _cartNotices = [];
      if (_customerId.isNotEmpty) {
        await _localDb.deleteRows(
          'cache_meta',
          where: 'meta_key = ?',
          whereArgs: ['checkout_request_id_$_customerId'],
        );
      }
      await loadCart();
      await loadOrders();
      return (res['data'] as Map).cast<String, dynamic>();
    } on ApiException catch (e) {
      if (e.code == 'PRICE_CHANGED' || e.code == 'PRODUCT_UNAVAILABLE') {
        _needsPriceConfirmation = e.code == 'PRICE_CHANGED';
        try {
          await Future.wait([loadProducts(), loadCart()]);
          _cartNotices = [
            'Product prices have changed. Please review your cart.',
          ];
          _error = 'Product prices have changed. Please review your cart.';
        } catch (_) {
          _error = 'Please review your cart and try placing your order again.';
        }
        notifyListeners();
        return null;
      }
      _error = e.message;
      notifyListeners();
      return null;
    }
  }

  Future<bool> cancelOrder(String orderId, {String? reason}) async {
    _error = null;
    try {
      await _api.post(
        '/customer/orders/$orderId/cancel',
        body: {'reason': reason ?? 'Cancelled by customer'},
      );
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
          await _api.put(
            '/customer/cart',
            body: {'product_id': pid, 'quantity': qty},
          );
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
