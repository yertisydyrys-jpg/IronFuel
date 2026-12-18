import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/store_operation.dart';

class StoreOperationsProvider extends ChangeNotifier {
  StoreOperationsProvider(this._prefs) {
    _load();
  }

  static const _storageKey = 'iron_fuel_store_operations_v1';
  final SharedPreferences _prefs;
  List<StoreOperation> _operations = List.of(demoOperations);
  bool _isLoading = true;

  List<StoreOperation> get operations => List.unmodifiable(_operations);
  bool get isLoading => _isLoading;

  double get revenue => _operations
      .where((operation) => operation.isSale)
      .fold(0, (sum, operation) => sum + operation.amount);

  double get expenses => _operations
      .where((operation) => !operation.isSale)
      .fold(0, (sum, operation) => sum + operation.amount);

  double get profit => revenue - expenses;

  void _load() {
    final saved = _prefs.getString(_storageKey);
    if (saved == null || saved.isEmpty) {
      _operations = List.of(demoOperations);
    } else {
      try {
        final decoded = jsonDecode(saved) as List<dynamic>;
        _operations = decoded
            .map((item) => StoreOperation.fromJson(
                  Map<String, dynamic>.from(item as Map),
                ))
            .toList();
      } catch (_) {
        _operations = List.of(demoOperations);
      }
    }
    _isLoading = false;
  }

  Future<void> add(StoreOperation operation) async {
    _operations = [operation, ..._operations];
    await _persist();
  }

  Future<void> update(StoreOperation operation) async {
    final index =
        _operations.indexWhere((existing) => existing.id == operation.id);
    if (index < 0) return;
    final updated = [..._operations];
    updated[index] = operation;
    _operations = updated;
    await _persist();
  }

  Future<void> remove(String id) async {
    _operations =
        _operations.where((operation) => operation.id != id).toList();
    await _persist();
  }

  Future<void> resetDemoData() async {
    _operations = List.of(demoOperations);
    await _persist();
  }

  Future<void> _persist() async {
    final saved = await _prefs.setString(
      _storageKey,
      jsonEncode(_operations.map((operation) => operation.toJson()).toList()),
    );
    if (!saved) {
      throw StateError('Could not save store operations.');
    }
    notifyListeners();
  }
}

final demoOperations = <StoreOperation>[
  StoreOperation(id: 'sale-1', type: OperationType.sale, productName: 'Gold Standard Whey', category: 'Protein', quantity: 3, amount: 164.97, date: DateTime(2026, 12, 12), location: 'Almaty Central', comment: 'Customer order'),
  StoreOperation(id: 'purchase-1', type: OperationType.purchase, productName: 'Gold Standard Whey', category: 'Protein', quantity: 12, amount: 420.00, date: DateTime(2026, 12, 11), location: 'Main Warehouse', comment: 'Monthly supplier restock'),
  StoreOperation(id: 'sale-2', type: OperationType.sale, productName: 'Creatine Monohydrate', category: 'Creatine', quantity: 5, amount: 159.50, date: DateTime(2026, 12, 10), location: 'Medeu Store', comment: 'Gym package'),
  StoreOperation(id: 'sale-3', type: OperationType.sale, productName: 'BCAA Powder', category: 'Amino Acids', quantity: 4, amount: 115.96, date: DateTime(2026, 12, 8), location: 'Courier Delivery', comment: 'Online sale'),
  StoreOperation(id: 'purchase-2', type: OperationType.purchase, productName: 'Pre-Kaged', category: 'Pre-workout', quantity: 8, amount: 280.00, date: DateTime(2026, 12, 7), location: 'Main Warehouse', comment: 'Supplier delivery'),
  StoreOperation(id: 'sale-4', type: OperationType.sale, productName: 'Leather Lifting Belt', category: 'Accessories', quantity: 2, amount: 238.00, date: DateTime(2026, 12, 5), location: 'Almaty Central', comment: 'In-store sale'),
  StoreOperation(id: 'sale-5', type: OperationType.sale, productName: 'Omega-3 Fish Oil', category: 'Vitamins', quantity: 6, amount: 113.40, date: DateTime(2026, 12, 3), location: 'Esentai Pickup', comment: 'Pickup order'),
  StoreOperation(id: 'purchase-3', type: OperationType.purchase, productName: 'Shakers and Gloves', category: 'Accessories', quantity: 20, amount: 310.00, date: DateTime(2026, 12, 1), location: 'Main Warehouse', comment: 'Accessory restock'),
];
