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
}
