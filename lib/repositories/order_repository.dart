import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/demo_order.dart';

class CheckoutError implements Exception {
  const CheckoutError(this.message, {this.rejected = false});
  final String message;
  // Only definitive server rejection allows discarding the creation key.
  final bool rejected;
}

String checkoutMessage(Object error) => error is CheckoutError
    ? error.message
    : 'Could not reach the store. Check your connection and retry.';

abstract interface class OrderRepository {
  Future<DemoPayment> create(String userId, Map<int, int> items, String key);
  Future<DemoPayment> get(String userId, String intentId);
  Future<List<OrderSummary>> history(String userId);
}

class SupabaseOrderRepository implements OrderRepository {
  SupabaseOrderRepository(this._client);
  final SupabaseClient _client;

  Future<T> _request<T>(String owner, Future<T> Function() run) async {
    if (_client.auth.currentUser?.id != owner) {
      throw const CheckoutError('Sign in again to see your orders.');
    }
    try {
      final result = await run().timeout(const Duration(seconds: 15));
      if (_client.auth.currentUser?.id != owner) {
        throw const CheckoutError('Your account changed. Reopen your cart.');
      }
      return result;
    } on PostgrestException catch (error) {
      throw switch (error.code) {
        'PGRST202' || 'PGRST205' || '42P01' || '42883' => const CheckoutError(
          'Demo checkout is not enabled on this server yet. Your cart is safe.',
          rejected: true,
        ),
        '42501' ||
        'PGRST301' => const CheckoutError('Sign in again to see your orders.'),
        _ => switch (error.message) {
          'invalid_cart' || 'product_unavailable' => const CheckoutError(
            'Check product availability and quantities before trying again.',
            rejected: true,
          ),
          'payment_not_found' => const CheckoutError(
            'Order unavailable for this account.',
          ),
          'idempotency_conflict' => const CheckoutError(
            'Check My orders before retrying this checkout.',
          ),
          _ => const CheckoutError('Order service unavailable. Please retry.'),
        },
      };
    }
  }

  @override
  Future<DemoPayment> create(String userId, Map<int, int> items, String key) =>
      _request(userId, () async {
        final response = await _client.rpc(
          'create_demo_order',
          params: {
            'p_items': [
              for (final item in items.entries)
                {'product_id': item.key, 'quantity': item.value},
            ],
            'p_idempotency_key': key,
          },
        );
        return DemoPayment.fromJson(response as Map<String, dynamic>);
      });

  @override
  Future<DemoPayment> get(String userId, String intentId) =>
      _request(userId, () async {
        final response = await _client.rpc(
          'get_demo_payment',
          params: {'p_payment_intent_id': intentId},
        );
        return DemoPayment.fromJson(response as Map<String, dynamic>);
      });

  @override
  Future<List<OrderSummary>> history(String userId) =>
      _request(userId, () async {
        final rows = await _client
            .from('orders')
            .select(
              'id,amount_cents,currency,status,created_at,payment_intents!inner(id,expires_at)',
            )
            .eq('user_id', userId)
            .order('created_at', ascending: false)
            .limit(50);
        return rows.map(OrderSummary.fromJson).toList();
      });
}
