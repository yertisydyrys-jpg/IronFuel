import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:iron_fuel/models/demo_order.dart';
import 'package:iron_fuel/providers/cart_provider.dart';
import 'package:iron_fuel/providers/catalog_provider.dart';
import 'package:iron_fuel/providers/theme_settings.dart';
import 'package:iron_fuel/repositories/order_repository.dart';
import 'package:iron_fuel/repositories/product_repository.dart';
import 'package:iron_fuel/screens/cart_screen.dart';
import 'package:iron_fuel/screens/catalog_home_screen.dart';
import 'package:iron_fuel/screens/orders_screen.dart';

const intent = '154bb0ad-cace-44aa-b000-555555555555';
const receipt = '354bb0ad-cace-44aa-b000-555555555555';

Map<String, dynamic> response(String status) => {
  'payment_intent_id': intent,
  'order_id': '254bb0ad-cace-44aa-b000-555555555555',
  'amount_cents': 10998,
  'currency': 'USD',
  'status': status,
  'merchant': 'Fuel Health',
  'created_at': '2026-12-19T03:00:00Z',
  'expires_at': '2026-12-19T03:15:00Z',
  'receipt_id': status == 'paid' ? receipt : null,
  'items': [
    {
      'product_id': 1,
      'title': 'Gold Standard Whey',
      'quantity': 2,
      'unit_price_cents': 5499,
    },
  ],
};

class _Orders implements OrderRepository {
  final keys = <String>[];
  String status = 'pending_payment';
  Object? failure;
  int checks = 0;
  Completer<void>? pause;

  @override
  Future<DemoPayment> create(
    String userId,
    Map<int, int> items,
    String key,
  ) async {
    keys.add(key);
    expect(userId, 'buyer');
    expect(items, {1: 2});
    if (pause != null) await pause!.future;
    if (failure != null) throw failure!;
    return DemoPayment.fromJson(response(status));
  }

  @override
  Future<DemoPayment> get(String userId, String intentId) async {
    expect(userId, 'buyer');
    expect(intentId, intent);
    checks++;
    if (failure != null) throw failure!;
    return DemoPayment.fromJson(response(status));
  }

  @override
  Future<List<OrderSummary>> history(String userId) async => [
    OrderSummary.fromJson({
      ...response(status),
      'payment_intents': {'id': intent, 'expires_at': '2099-12-19T03:15:00Z'},
    }),
  ];
}

void main() {
  final product = demoProducts.first;
  late SharedPreferences prefs;
  late _Orders orders;
  CartProvider makeCart([String buyer = 'buyer']) =>
      CartProvider(prefs: prefs, userId: buyer, orders: orders);
  CartProvider basket() => makeCart()
    ..addItem(product)
    ..addItem(product);
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    orders = _Orders();
  });

  test('bounded quantities, cents, removal and per-account restore', () async {
    final cart = basket();
    expect(cart.itemCount, 2);
    expect(cart.totalCents, 10998);
    for (var i = 0; i < 30; i++) {
      cart.addItem(product);
    }
    expect(cart.itemCount, product.stock);
    cart.decrease(product);
    await Future<void>.delayed(Duration.zero);
    expect(makeCart().itemCount, product.stock - 1);
    expect(makeCart('other').items, isEmpty);
    cart.removeItem(product);
    expect(cart.itemCount, 0);
  });

  test(
    'a lost response survives restart and reuses the original idempotency key',
    () async {
      final cart = basket();
      orders.failure = TimeoutException('timeout');
      await expectLater(cart.checkout(), throwsA(isA<TimeoutException>()));
      expect(cart.itemCount, 2);
      final restored = makeCart();
      expect(restored.hasCheckout, isTrue);
      orders.failure = null;
      final payment = await restored.checkout();
      expect(orders.keys, hasLength(2));
      expect(orders.keys.toSet(), hasLength(1));
      expect(payment.goPayUri.toString(), 'gopay://payment/$intent');
      expect(makeCart().pendingId, intent);
    },
  );

  test(
    'rejecting an order leaves items editable and creates no pending payment',
    () async {
      final cart = basket();
      orders.failure = const CheckoutError(
        'Demo checkout unavailable',
        rejected: true,
      );
      await expectLater(cart.checkout(), throwsA(isA<CheckoutError>()));
      expect(makeCart().hasCheckout, isFalse);
      expect(cart.itemCount, 2);
    },
  );

  test(
    'pending order clears only purchased units once after a paid lookup',
    () async {
      final cart = basket();
      await cart.checkout();
      expect(cart.itemCount, 2);
      final restored = makeCart();
      restored.addItem(product);
      restored.addItem(demoProducts[1]);
      orders.status = 'paid';
      await restored.checkout();
      expect(restored.hasCheckout, isFalse);
      expect(restored.items.map((i) => i.quantity), [1, 1]);
      await restored.checkout(intentId: intent);
      expect(makeCart().itemCount, 2);
      expect(orders.keys, hasLength(1));
    },
  );

  test(
    'removing and re-adding the same product protects the new units',
    () async {
      final cart = basket();
      await cart.checkout();
      cart.clear();
      cart.addItem(product);
      orders.status = 'paid';
      await cart.checkout();
      expect(cart.itemCount, 1);
    },
  );

  test('expiry keeps the cart and releases the checkout key', () async {
    final cart = basket();
    await cart.checkout();
    orders.status = 'expired';
    await cart.checkout();
    expect(cart.hasCheckout, isFalse);
    expect(cart.itemCount, 2);
    orders.status = 'pending_payment';
    await cart.checkout();
    expect(orders.keys.toSet(), hasLength(2));
  });

  test('double tap and account change cannot apply a delayed result to another buyer', () async {
    final users = StreamController<String?>.broadcast(sync: true);
    final cart =
        CartProvider(
            prefs: prefs,
            userId: 'buyer',
            users: users.stream,
            orders: orders,
          )
          ..addItem(product)
          ..addItem(product);
    orders.pause = Completer<void>();
    final first = cart.checkout();
    await expectLater(cart.checkout(), throwsA(isA<CheckoutError>()));
    await Future<void>.delayed(Duration.zero);
    users.add(null);
    users.add('other');
    orders.pause!.complete();
    await expectLater(first, throwsA(isA<CheckoutError>()));
    expect(cart.items, isEmpty);
    expect(cart.pendingId, isNull);
    expect(orders.keys, hasLength(1));
    users.add('buyer');
    expect(cart.itemCount, 2);
    cart.dispose();
    await users.close();
  });

  test('invalid receipt, total or currency cannot report success', () {
    for (final field in [
      {'receipt_id': null},
      {'amount_cents': 3},
      {'currency': 'EUR'},
    ]) {
      expect(
        () => DemoPayment.fromJson({...response('paid'), ...field}),
        throwsFormatException,
      );
    }
  });

  Future<void> pump(WidgetTester tester, CartProvider cart, Widget home) async {
    tester.view.physicalSize = const Size(320, 680);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: cart,
        child: MaterialApp(
          theme: ThemeData.dark(useMaterial3: true),
          home: home,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, String label) async {
    await tester.ensureVisible(find.text(label));
    await tester.pumpAndSettle();
    await tester.tap(find.text(label));
    await tester.pumpAndSettle();
  }

  testWidgets(
    'cart to checkout, manual ID and server confirmation on a small screen',
    (tester) async {
      final cart = makeCart()..addItem(product);
      await pump(tester, cart, const CartScreen());
      await tester.tap(find.byTooltip('Increase quantity'));
      await tester.pumpAndSettle();
      expect(find.text('\$109.98'), findsWidgets);
      await tap(tester, 'Checkout');
      expect(orders.keys, isEmpty);
      await tap(tester, 'Create order');
      expect(find.text('Pay with GoPay'), findsOneWidget);
      final identifier = find.byWidgetPredicate(
        (w) => w is SelectableText && w.data == intent,
      );
      await tester.scrollUntilVisible(
        identifier,
        120,
        scrollable: find.byType(Scrollable).first,
        maxScrolls: 8,
      );
      await tester.pumpAndSettle();
      expect(identifier, findsOneWidget);
      expect(find.text('Copy payment ID'), findsOneWidget);
      expect(cart.itemCount, 2);
      orders.status = 'paid';
      await tap(tester, 'Check payment status');
      expect(find.text('Payment confirmed'), findsOneWidget);
      expect(cart.itemCount, 0);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'returning to checkout rechecks the server and preserves an unpaid cart',
    (tester) async {
      final cart = basket();
      await cart.checkout();
      await pump(tester, cart, const CartScreen());
      await tap(tester, 'Continue checkout');
      expect(orders.checks, 1);
      expect(cart.itemCount, 2);
      final transition = tester.binding.handleAppLifecycleStateChanged;
      transition(AppLifecycleState.inactive);
      transition(AppLifecycleState.hidden);
      transition(AppLifecycleState.paused);
      orders.status = 'paid';
      transition(AppLifecycleState.hidden);
      transition(AppLifecycleState.inactive);
      transition(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(orders.checks, 2);
      expect(cart.itemCount, 0);
      expect(find.text('Payment confirmed'), findsOneWidget);
    },
  );

  testWidgets(
    'a missing migration shows a useful message and no payment link',
    (tester) async {
      orders.failure = const CheckoutError(
        'Demo checkout unavailable',
        rejected: true,
      );
      final cart = basket();
      await pump(tester, cart, const CartScreen());
      await tap(tester, 'Checkout');
      await tap(tester, 'Create order');
      expect(find.text('Demo checkout unavailable'), findsOneWidget);
      expect(find.text('Pay with GoPay'), findsNothing);
      expect(cart.itemCount, 2);
    },
  );

  testWidgets('shop, favorites and profile open the cart and order history', (
    tester,
  ) async {
    final cart = basket();
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: cart),
          ChangeNotifierProvider(create: (_) => CatalogProvider()),
          ChangeNotifierProvider(create: (_) => ThemeSettings(prefs, false)),
        ],
        child: const MaterialApp(home: CatalogHomeScreen()),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Open cart (2 items)'));
    await tester.pumpAndSettle();
    expect(find.text('Your cart'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Favorites'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Open cart (2 items)'), findsOneWidget);
    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    await tap(tester, 'My orders');
    expect(find.textContaining('#254BB0AD'), findsOneWidget);
  });

  testWidgets('history opens a receipt without creating another order', (
    tester,
  ) async {
    orders.status = 'paid';
    final cart = basket();
    await pump(tester, cart, const OrdersScreen());
    await tap(tester, '#254BB0AD · \$109.98');
    expect(find.textContaining(receipt), findsOneWidget);
    expect(orders.keys, isEmpty);
    expect(cart.itemCount, 2);
  });
}
