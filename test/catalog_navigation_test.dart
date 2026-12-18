import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:iron_fuel/providers/cart_provider.dart';
import 'package:iron_fuel/providers/catalog_provider.dart';
import 'package:iron_fuel/providers/theme_settings.dart';
import 'package:iron_fuel/screens/catalog_home_screen.dart';
import 'package:iron_fuel/screens/catalog_management_screen.dart';

late SharedPreferences testPrefs;

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    testPrefs = await SharedPreferences.getInstance();
  });

  test('catalog provider loads 18 demo products', () {
    final catalog = CatalogProvider();
    expect(catalog.products, hasLength(18));
    expect(catalog.products.first.title, 'Gold Standard Whey');
  });

  testWidgets('catalog opens details and returns to the shop', (tester) async {
    await _pumpCatalogHome(tester);
    await tester.tap(find.text('Gold Standard Whey').first);
    await tester.pumpAndSettle();

    expect(find.text('Product details'), findsOneWidget);
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();

    expect(find.text('Shop'), findsWidgets);
    expect(find.text('Gold Standard Whey'), findsOneWidget);
  });

  testWidgets('favorites and notes remain available', (tester) async {
    await _pumpCatalogHome(tester);
    await tester.tap(find.byTooltip('Add to favorites').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Favorites'));
    await tester.pumpAndSettle();
    expect(find.text('Gold Standard Whey'), findsOneWidget);

    await tester.tap(find.text('Notes'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Restock whey');
    await tester.tap(find.byIcon(Icons.add));
    await tester.pumpAndSettle();
    expect(find.text('Restock whey'), findsOneWidget);
  });

  testWidgets('view toggle switches to a grid', (tester) async {
    await _pumpCatalogHome(tester);
    await tester.tap(find.byTooltip('Show grid'));
    await tester.pumpAndSettle();

    expect(find.byType(GridView), findsOneWidget);
  });

  testWidgets('profile opens help and billing screens', (tester) async {
    await _pumpCatalogHome(tester);
    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Help and support'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Help and support'));
    await tester.pumpAndSettle();
    expect(find.text('Need help? Start here'), findsOneWidget);

    await tester.tap(find.text('Billing and Subscriptions'));
    await tester.pumpAndSettle();
    expect(find.text('Request a refund'), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Need help? Start here'), findsOneWidget);
  });

  testWidgets('catalog management denies access without an admin session', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: CatalogManagementScreen()));

    expect(find.text('Administrator access required.'), findsOneWidget);
    expect(find.text('Add product'), findsNothing);
  });
}

Future<void> _pumpCatalogHome(WidgetTester tester) async {
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => CatalogProvider()),
        ChangeNotifierProvider(create: (_) => CartProvider()),
        ChangeNotifierProvider(create: (_) => ThemeSettings(testPrefs, false)),
      ],
      child: const MaterialApp(home: CatalogHomeScreen()),
    ),
  );
}
