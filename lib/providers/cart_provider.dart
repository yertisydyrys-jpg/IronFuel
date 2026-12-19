import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/cart_item.dart';
import '../models/checkout_draft.dart';
import '../models/demo_order.dart';
import '../models/product.dart';
import '../repositories/order_repository.dart';

class CartProvider extends ChangeNotifier {
  CartProvider({
    this._prefs,
    String? userId,
    Stream<String?>? users,
    this.orders,
  }) {
    _bind(userId);
    _subscription = users?.distinct().listen(_bind);
  }

  final SharedPreferences? _prefs;
  final OrderRepository? orders;
  StreamSubscription<String?>? _subscription;
  final _lines = <int, CartItem>{};
  CheckoutDraft? _draft;
  String? _owner;
  int _session = 0;
  bool _busy = false;
  bool _saveFailed = false;
  Future<void> _writes = Future.value();

  String? get owner => _owner;
  bool get busy => _busy;
  bool get saveFailed => _saveFailed;
  bool get hasCheckout => _draft != null;
  String? get pendingId => _draft?.intentId;
  List<CartItem> get items => List.unmodifiable(_lines.values);
  int get itemCount =>
      _lines.values.fold(0, (sum, line) => sum + line.quantity);
  int get totalCents =>
      _lines.values.fold(0, (sum, line) => sum + line.totalCents);
  double get totalPrice => totalCents / 100;
  bool get available =>
      _lines.isNotEmpty &&
      _lines.values.every((l) => l.quantity <= l.product.stock);
  bool isInCart(Product product) => _lines.containsKey(product.id);

  String get _storageKey => 'fuel_health_cart_v1_$_owner';

  void _bind(String? user) {
    if (_owner == user) return;
    _session++;
    _owner = user;
    _busy = false;
    _lines.clear();
    _draft = null;
    _saveFailed = false;
    try {
      final raw = user == null ? null : _prefs?.getString(_storageKey);
      if (raw != null) {
        final data = jsonDecode(raw) as Map<String, dynamic>;
        for (final row in data['lines'] as List) {
          final item = CartItem.fromJson(row);
          _lines[item.product.id] = item;
        }
        if (data['checkout'] != null) {
          _draft = CheckoutDraft.fromJson(data['checkout']);
        }
      }
    } catch (_) {
      _lines.clear();
      _draft = null;
      _saveFailed = true;
    }
    notifyListeners();
  }

  Future<void> _save() {
    final prefs = _prefs;
    if (prefs == null || _owner == null) return Future.value();
    final key = _storageKey;
    final session = _session;
    final value = jsonEncode({'lines': items, 'checkout': _draft});
    // Serialize rapid +/- taps. A late write must still use its original owner.
    return _writes = _writes.then((_) async {
      var failed = true;
      try {
        failed = !await prefs.setString(key, value);
      } catch (_) {
        failed = true;
      }
      if (_session == session && failed != _saveFailed) {
        _saveFailed = failed;
        notifyListeners();
      }
    });
  }

  void _set(Product product, int quantity) {
    if (_busy) return;
    if (quantity <= 0) {
      _lines.remove(product.id);
    } else {
      final old = _lines[product.id]?.quantity ?? 0;
      if (quantity > old &&
          (quantity > product.stock ||
              quantity > 99 ||
              (old == 0 && _lines.length >= 50))) {
        return;
      }
      _lines[product.id] = CartItem(product, quantity);
    }
    _draft?.limitRemaining(product.id, quantity);
    unawaited(_save());
    notifyListeners();
  }

  bool canAdd(Product product) =>
      !_busy && product.stock > 0 && (_lines.length < 50 || isInCart(product));
  void addItem(Product p) => _set(p, (_lines[p.id]?.quantity ?? 0) + 1);
  void decrease(Product p) {
    final count = _lines[p.id]?.quantity ?? 0;
    if (count > 1) _set(p, count - 1);
  }

  void removeItem(Product p) => _set(p, 0);
  void toggleItem(Product p) => isInCart(p) ? removeItem(p) : addItem(p);

  void clear() {
    if (_busy) return;
    _lines.clear();
    _draft?.remaining.updateAll((_, _) => 0);
    unawaited(_save());
    notifyListeners();
  }

  Future<DemoPayment> checkout({String? intentId}) async {
    final user = _owner;
    final api = orders;
    final session = _session;
    if (user == null || api == null) {
      throw const CheckoutError('Sign in to place an order.');
    }
    if (_busy) {
      throw const CheckoutError('An order request is already in progress.');
    }
    if (intentId == null && _draft == null && !available) {
      throw const CheckoutError('Check your cart quantities first.');
    }
    _busy = true;
    if (intentId == null) _draft ??= CheckoutDraft.start(items);
    final draft = _draft;
    final id = intentId ?? draft?.intentId;
    notifyListeners();
    try {
      if (id == null) {
        await _save();
        if (session != _session || _saveFailed) {
          throw const CheckoutError(
            'Could not save this checkout. Please retry.',
          );
        }
      }
      final result = id == null
          ? await api.create(user, draft!.quantities, draft.key)
          : await api.get(user, id);
      if (_session != session || (id != null && id != result.order.intentId)) {
        throw const CheckoutError('Reopen your orders to check the status.');
      }
      if (draft != null && (id == null || draft.intentId == id)) {
        final quantities = {
          for (final l in result.lines) l.productId: l.quantity,
        };
        if (!mapEquals(quantities, draft.quantities)) {
          throw const CheckoutError('Order items changed. Check My orders.');
        }
        draft.intentId = result.order.intentId;
        if (result.order.status == OrderStatus.paid) {
          for (final entry in draft.remaining.entries) {
            final line = _lines[entry.key];
            if (line == null) continue;
            final rest = line.quantity - entry.value;
            if (rest <= 0) {
              _lines.remove(entry.key);
            } else {
              _lines[entry.key] = CartItem(line.product, rest);
            }
          }
        }
        if (result.order.status != OrderStatus.pending) _draft = null;
        await _save();
      }
      return result;
    } on CheckoutError catch (error) {
      if (session == _session && id == null && error.rejected) {
        _draft = null;
        await _save();
      }
      rethrow;
    } finally {
      if (session == _session) {
        _busy = false;
        notifyListeners();
      }
    }
  }

  @override
  void dispose() {
    _session++;
    _subscription?.cancel();
    super.dispose();
  }
}
