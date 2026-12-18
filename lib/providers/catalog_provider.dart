import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/product.dart';
import '../repositories/product_repository.dart';

class CatalogProvider extends ChangeNotifier {
  CatalogProvider({this.repository}) {
    if (repository != null) {
      _isLoading = true;
      refreshProducts();
    }
  }

  final ProductRepository? repository;
  List<Product> _products = List.of(demoProducts);
  final Set<int> _favoriteIds = {};
  bool _isGridView = false;
  int _selectedTab = 0;
  String _query = '';
  String _category = 'All';
  bool _sortByPrice = false;
  bool _isLoading = false;
  String? _loadError;

  List<Product> get products => List.unmodifiable(_products);
  Set<int> get favoriteIds => Set.unmodifiable(_favoriteIds);
  bool get isGridView => _isGridView;
  int get selectedTab => _selectedTab;
  String get query => _query;
  String get category => _category;
  bool get sortByPrice => _sortByPrice;
  bool get isLoading => _isLoading;
  String? get loadError => _loadError;

  List<Product> get favoriteProducts =>
      _products.where((product) => _favoriteIds.contains(product.id)).toList();

  List<Product> get filteredProducts {
    final normalizedQuery = _query.trim().toLowerCase();
    var result = _products.where((product) {
      final matchesCategory =
          _category == 'All' || product.category == _category;
      final matchesQuery =
          normalizedQuery.isEmpty ||
          product.title.toLowerCase().contains(normalizedQuery) ||
          product.brand.toLowerCase().contains(normalizedQuery) ||
          product.category.toLowerCase().contains(normalizedQuery);
      return matchesCategory && matchesQuery;
    }).toList();
    if (_sortByPrice) {
      result.sort((a, b) => a.price.compareTo(b.price));
    }
    return result;
  }

  List<String> get categories => [
    'All',
    ...{for (final product in _products) product.category},
  ];

  void toggleViewMode() {
    _isGridView = !_isGridView;
    notifyListeners();
  }

  void selectTab(int index) {
    if (_selectedTab == index) return;
    _selectedTab = index;
    notifyListeners();
  }

  void toggleFavorite(Product product) {
    if (!_favoriteIds.add(product.id)) {
      _favoriteIds.remove(product.id);
    }
    notifyListeners();
  }

  Future<void> refreshProducts() async {
    final productRepository = repository;
    if (productRepository == null) {
      _products = List.of(demoProducts);
      _loadError = null;
      notifyListeners();
      return;
    }

    _isLoading = true;
    _loadError = null;
    notifyListeners();
    try {
      _products = await productRepository.fetchProducts();
    } on PostgrestException catch (error) {
      _loadError = error.message;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  void setQuery(String value) {
    _query = value;
    notifyListeners();
  }

  void setCategory(String value) {
    _category = value;
    notifyListeners();
  }

  void toggleSortByPrice() {
    _sortByPrice = !_sortByPrice;
    notifyListeners();
  }

  Future<void> addProduct(Product product) async {
    if (_products.any((existing) => existing.id == product.id)) return;
    final savedProduct = repository == null
        ? product
        : await repository!.addProduct(product);
    _products = [savedProduct, ..._products];
    notifyListeners();
  }

  Future<void> updateProduct(Product product) async {
    final index = _products.indexWhere((existing) => existing.id == product.id);
    if (index < 0) return;
    final updated = [..._products];
    updated[index] = repository == null
        ? product
        : await repository!.updateProduct(product);
    _products = updated;
    notifyListeners();
  }

  Future<void> removeProduct(int index) async {
    if (index < 0 || index >= _products.length) {
      throw RangeError.index(index, _products, 'index');
    }
    final product = _products[index];
    await repository?.deleteProduct(product);
    _products.removeAt(index);
    notifyListeners();
  }

  Future<void> restoreProduct(Product product, int originalIndex) async {
    if (_products.any((existing) => existing.id == product.id)) return;
    final restoredProduct = repository == null
        ? product
        : await repository!.restoreProduct(product);
    final insertionIndex = originalIndex.clamp(0, _products.length).toInt();
    _products.insert(insertionIndex, restoredProduct);
    notifyListeners();
  }

  int indexOfProduct(int productId) =>
      _products.indexWhere((product) => product.id == productId);

  Future<void> resetCatalog() async {
    if (repository != null) {
      await refreshProducts();
      return;
    }
    _products = List.of(demoProducts);
    _favoriteIds.removeWhere(
      (favoriteId) => !_products.any((product) => product.id == favoriteId),
    );
    notifyListeners();
  }
}
