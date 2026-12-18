import 'dart:convert';

import '../models/product.dart';

import 'package:supabase_flutter/supabase_flutter.dart';

class ProductRepository {
  ProductRepository(this._client);

  final SupabaseClient _client;

  Future<List<Product>> fetchProducts() async {
    final rows = await _client
        .from('products')
        .select()
        .order('title', ascending: true);
    return rows.map((row) => Product.fromJson(row)).toList();
  }

  Future<Product> addProduct(Product product) async {
    final imageUrl = await _uploadImageIfNeeded(product.imageUrl);
    final row = await _client
        .from('products')
        .insert(product.toSupabaseJson(imageUrlOverride: imageUrl))
        .select()
        .single();
    return Product.fromJson(row);
  }

  Future<Product> updateProduct(Product product) async {
    final imageUrl = await _uploadImageIfNeeded(product.imageUrl);
    final row = await _client
        .from('products')
        .update(product.toSupabaseJson(imageUrlOverride: imageUrl))
        .eq('id', product.id)
        .select()
        .single();
    return Product.fromJson(row);
  }

  Future<void> deleteProduct(Product product) async {
    await _client.from('products').delete().eq('id', product.id);
  }

  Future<Product> restoreProduct(Product product) async {
    final imageUrl = await _uploadImageIfNeeded(product.imageUrl);
    final row = await _client
        .from('products')
        .insert({
          'id': product.id,
          ...product.toSupabaseJson(imageUrlOverride: imageUrl),
        })
        .select()
        .single();
    return Product.fromJson(row);
  }

  Future<String> _uploadImageIfNeeded(String imageUrl) async {
    if (!imageUrl.startsWith('data:image/')) return imageUrl;
    final separator = imageUrl.indexOf(',');
    if (separator < 0) {
      throw const FormatException('The selected product image is invalid.');
    }

    final metadata = imageUrl.substring(0, separator);
    final mimeType = metadata.substring('data:'.length, metadata.indexOf(';'));
    final extension = switch (mimeType) {
      'image/png' => 'png',
      'image/webp' => 'webp',
      _ => 'jpg',
    };
    final fileName =
        'products/${DateTime.now().microsecondsSinceEpoch}.$extension';
    final bytes = base64Decode(imageUrl.substring(separator + 1));

    await _client.storage
        .from('product-images')
        .uploadBinary(
          fileName,
          bytes,
          fileOptions: FileOptions(contentType: mimeType, upsert: false),
        );
    return _client.storage.from('product-images').getPublicUrl(fileName);
  }
}

const demoProducts = <Product>[
  Product(
    id: 1,
    title: 'Gold Standard Whey',
    brand: 'Optimum Nutrition',
    price: 54.99,
    description:
        'Whey protein blend for muscle recovery and daily protein intake.',
    category: 'Protein',
    imageUrl: 'assets/products/protein.png',
    rating: 4.9,
    reviewCount: 328,
    stock: 24,
    weight: '908 g',
    flavor: 'Double Rich Chocolate',
  ),
  Product(
    id: 2,
    title: 'Impact Whey Isolate',
    brand: 'MyProtein',
    price: 62.50,
    description: 'Fast-absorbing isolate protein with a high protein content.',
    category: 'Protein',
    imageUrl: 'assets/products/protein.png',
    rating: 4.8,
    reviewCount: 246,
    stock: 18,
    weight: '1 kg',
    flavor: 'Vanilla',
  ),
  Product(
    id: 3,
    title: 'Micellar Casein',
    brand: 'Dymatize',
    price: 49.99,
    description: 'Slow-digesting protein for a steady amino-acid supply.',
    category: 'Protein',
    imageUrl: 'assets/products/protein.png',
    rating: 4.7,
    reviewCount: 132,
    stock: 15,
    weight: '1.8 kg',
    flavor: 'Chocolate Peanut Butter',
  ),
  Product(
    id: 4,
    title: 'Creatine Monohydrate',
    brand: 'Kaged',
    price: 31.90,
    description: 'Pure creatine monohydrate to support strength and power.',
    category: 'Creatine',
    imageUrl: 'assets/products/creatine.png',
    rating: 4.9,
    reviewCount: 410,
    stock: 32,
    weight: '500 g',
    flavor: 'Unflavored',
  ),
  Product(
    id: 5,
    title: 'Creatine Micronized',
    brand: 'Transparent Labs',
    price: 34.50,
    description: 'Micronized creatine powder for easy mixing.',
    category: 'Creatine',
    imageUrl: 'assets/products/creatine.png',
    rating: 4.8,
    reviewCount: 220,
    stock: 20,
    weight: '300 g',
    flavor: 'Unflavored',
  ),
  Product(
    id: 6,
    title: 'BCAA Powder',
    brand: 'Xtend',
    price: 28.99,
    description: 'Essential amino acids for intra-workout recovery.',
    category: 'Amino Acids',
    imageUrl: 'assets/products/amino_acids.png',
    rating: 4.7,
    reviewCount: 305,
    stock: 26,
    weight: '450 g',
    flavor: 'Watermelon',
  ),
  Product(
    id: 7,
    title: 'EAA Elite',
    brand: 'Primabolics',
    price: 39.90,
    description: 'Complete essential amino-acid formula with electrolytes.',
    category: 'Amino Acids',
    imageUrl: 'assets/products/amino_acids.png',
    rating: 4.6,
    reviewCount: 98,
    stock: 14,
    weight: '420 g',
    flavor: 'Blue Raspberry',
  ),
  Product(
    id: 8,
    title: 'Mass Gainer 7 lb',
    brand: 'Dymatize',
    price: 57.99,
    description: 'High-calorie gainer for bulking and muscle growth.',
    category: 'Gainers',
    imageUrl: 'assets/products/gainers.png',
    rating: 4.6,
    reviewCount: 188,
    stock: 16,
    weight: '3.2 kg',
    flavor: 'Cookies and Cream',
  ),
  Product(
    id: 9,
    title: 'Serious Mass',
    brand: 'Optimum Nutrition',
    price: 64.90,
    description: 'Mass-building nutrition with protein and carbohydrates.',
    category: 'Gainers',
    imageUrl: 'assets/products/gainers.png',
    rating: 4.7,
    reviewCount: 275,
    stock: 12,
    weight: '2.7 kg',
    flavor: 'Strawberry',
  ),
  Product(
    id: 10,
    title: 'Pre-Kaged',
    brand: 'Kaged',
    price: 44.99,
    description: 'Pre-workout formula for focus, energy and endurance.',
    category: 'Pre-workout',
    imageUrl: 'assets/products/pre_workout.png',
    rating: 4.8,
    reviewCount: 342,
    stock: 21,
    weight: '388 g',
    flavor: 'Cherry Limeade',
  ),
  Product(
    id: 11,
    title: 'C4 Original',
    brand: 'Cellucor',
    price: 29.99,
    description: 'Classic pre-workout for energy and training performance.',
    category: 'Pre-workout',
    imageUrl: 'assets/products/pre_workout.png',
    rating: 4.6,
    reviewCount: 390,
    stock: 29,
    weight: '390 g',
    flavor: 'Fruit Punch',
  ),
  Product(
    id: 12,
    title: 'Omega-3 Fish Oil',
    brand: 'NOW Sports',
    price: 18.90,
    description: 'EPA and DHA omega-3 softgels for everyday wellness.',
    category: 'Vitamins',
    imageUrl: 'assets/products/vitamins.png',
    rating: 4.8,
    reviewCount: 264,
    stock: 38,
    weight: '200 capsules',
    flavor: 'Natural',
  ),
  Product(
    id: 13,
    title: 'Vitamin D3 + K2',
    brand: 'Sports Research',
    price: 21.50,
    description: 'Daily vitamin D3 and K2 combination for active lifestyles.',
    category: 'Vitamins',
    imageUrl: 'assets/products/vitamins.png',
    rating: 4.7,
    reviewCount: 176,
    stock: 30,
    weight: '60 capsules',
    flavor: 'Natural',
  ),
  Product(
    id: 14,
    title: 'IronFuel Blender Shaker',
    brand: 'IronFuel',
    price: 12.99,
    description: 'Leak-resistant 700 ml shaker with a mixing ball.',
    category: 'Accessories',
    imageUrl: 'assets/products/accessories.png',
    rating: 4.5,
    reviewCount: 142,
    stock: 45,
    weight: '700 ml',
    flavor: 'Black',
  ),
  Product(
    id: 15,
    title: 'Training Gloves',
    brand: 'Harbinger',
    price: 24.99,
    description: 'Padded grip gloves for strength and cross-training workouts.',
    category: 'Accessories',
    imageUrl: 'assets/products/accessories.png',
    rating: 4.6,
    reviewCount: 119,
    stock: 27,
    weight: 'Medium',
    flavor: 'Black',
  ),
  Product(
    id: 16,
    title: 'Leather Lifting Belt',
    brand: 'SBD',
    price: 119.00,
    description:
        'Stiff leather lifting belt for heavy squat and deadlift sessions.',
    category: 'Accessories',
    imageUrl: 'assets/products/accessories.png',
    rating: 4.9,
    reviewCount: 203,
    stock: 9,
    weight: 'Adjustable',
    flavor: 'Black',
  ),
  Product(
    id: 17,
    title: 'Multivitamin Sport',
    brand: 'Nutricost',
    price: 22.90,
    description: 'Multivitamin complex designed for daily sports nutrition.',
    category: 'Vitamins',
    imageUrl: 'assets/products/vitamins.png',
    rating: 4.5,
    reviewCount: 151,
    stock: 34,
    weight: '120 tablets',
    flavor: 'Unflavored',
  ),
  Product(
    id: 18,
    title: 'Plant Protein',
    brand: 'Garden of Life',
    price: 52.50,
    description: 'Plant-based protein powder with a smooth chocolate taste.',
    category: 'Protein',
    imageUrl: 'assets/products/protein.png',
    rating: 4.7,
    reviewCount: 187,
    stock: 17,
    weight: '920 g',
    flavor: 'Chocolate',
  ),
];
