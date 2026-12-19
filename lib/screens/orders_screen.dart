import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/cart_item.dart';
import '../models/demo_order.dart';
import '../providers/cart_provider.dart';
import '../repositories/order_repository.dart';
import 'checkout_screen.dart';

class OrdersScreen extends StatefulWidget {
  const OrdersScreen({super.key});

  @override
  State<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends State<OrdersScreen> {
  late Future<List<OrderSummary>> _orders;
  late final String? _owner;

  @override
  void initState() {
    super.initState();
    _owner = context.read<CartProvider>().owner;
    _orders = _fetch();
  }

  Future<List<OrderSummary>> _fetch() async {
    final cart = context.read<CartProvider>();
    final api = cart.orders;
    final user = cart.owner;
    if (user == null || api == null || user != _owner) {
      throw const CheckoutError('Sign in to see your orders.');
    }
    return api.history(user);
  }

  void _reload() => setState(() => _orders = _fetch());

  @override
  Widget build(BuildContext context) {
    final owner = context.select<CartProvider, String?>((cart) => cart.owner);
    return Scaffold(
      appBar: AppBar(
        title: const Text('My orders'),
        actions: [
          IconButton(
            onPressed: _reload,
            tooltip: 'Refresh orders',
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: owner != _owner
                ? const Text('Account changed. Reopen your orders.')
                : FutureBuilder<List<OrderSummary>>(
                    future: _orders,
                    builder: (context, snapshot) {
                      if (snapshot.connectionState != ConnectionState.done) {
                        return const Center(child: CircularProgressIndicator());
                      }
                      if (snapshot.hasError || snapshot.requireData.isEmpty) {
                        return Padding(
                          padding: const EdgeInsets.all(24),
                          child: Text(
                            snapshot.hasError
                                ? checkoutMessage(snapshot.error!)
                                : 'No orders yet. Start with a product from Shop.',
                          ),
                        );
                      }
                      final orders = snapshot.requireData;
                      return ListView.builder(
                        padding: const EdgeInsets.all(12),
                        itemCount: orders.length,
                        itemBuilder: (context, index) {
                          final order = orders[index];
                          return Card(
                            child: ListTile(
                              title: Text(
                                '#${order.reference} · ${usd(order.totalCents)}',
                              ),
                              subtitle: Text(
                                '${order.status.label}\n${localDate(order.createdAt)}',
                              ),
                              trailing: const Icon(Icons.chevron_right),
                              onTap: () async {
                                await Navigator.push(
                                  context,
                                  MaterialPageRoute<void>(
                                    builder: (_) => CheckoutScreen(
                                      intentId: order.intentId,
                                    ),
                                  ),
                                );
                                if (mounted) _reload();
                              },
                            ),
                          );
                        },
                      );
                    },
                  ),
          ),
        ),
      ),
    );
  }
}
