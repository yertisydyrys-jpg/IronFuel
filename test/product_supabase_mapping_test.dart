import 'package:flutter_test/flutter_test.dart';

import 'package:iron_fuel/models/product.dart';

void main() {
  test('product maps to and from the Supabase products row shape', () {
    const product = Product(
      id: 12,
      title: 'Creatine Monohydrate',
      brand: 'Kaged',
      price: 31.9,
      description: 'Pure creatine powder.',
      category: 'Creatine',
      imageUrl: 'https://example.com/creatine.png',
      rating: 4.9,
      reviewCount: 410,
      stock: 32,
      weight: '500 g',
      flavor: 'Unflavored',
    );

    final row = product.toSupabaseJson();
    expect(row, containsPair('image_url', product.imageUrl));
    expect(row, containsPair('review_count', product.reviewCount));
    expect(row, isNot(contains('id')));
    expect(Product.fromJson({'id': product.id, ...row}), product);
  });

  test('product parses numeric and map rating formats safely', () {
    final numericRating = Product.fromJson({'rating': 4.75});
    expect(numericRating.rating, 4.75);
    expect(numericRating.reviewCount, 0);

    final mapRating = Product.fromJson({
      'rating': {'rate': 4.5, 'count': 23},
    });
    expect(mapRating.rating, 4.5);
    expect(mapRating.reviewCount, 23);

    final malformedRating = Product.fromJson({
      'rating': {'rate': '4.5', 'count': '23'},
      'review_count': '23',
    });
    expect(malformedRating.rating, 0.0);
    expect(malformedRating.reviewCount, 0);
  });
}
