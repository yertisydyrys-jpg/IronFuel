import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:iron_fuel/widgets/product_image.dart';

void main() {
  testWidgets('network image falls back to category asset then placeholder', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: ProductImage(
          imageUrl: 'https://example.test/products/protein.png',
          category: 'Protein',
        ),
      ),
    );

    final networkImage = tester.widget<Image>(find.byType(Image));
    expect(networkImage.image, isA<NetworkImage>());

    final context = tester.element(find.byType(Image));
    final categoryFallback = networkImage.errorBuilder!(
      context,
      StateError('Network image failed'),
      StackTrace.current,
    );
    expect(categoryFallback, isA<Image>());
    final assetImage = categoryFallback as Image;
    expect(
      assetImage.image,
      isA<AssetImage>().having(
        (image) => image.assetName,
        'assetName',
        'assets/products/protein.png',
      ),
    );

    final placeholder = assetImage.errorBuilder!(
      context,
      StateError('Category asset failed'),
      StackTrace.current,
    );
    await tester.pumpWidget(MaterialApp(home: placeholder));

    expect(find.byIcon(Icons.image_outlined), findsOneWidget);
  });
}
