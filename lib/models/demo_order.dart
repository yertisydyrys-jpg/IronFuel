enum OrderStatus {
  pending('Awaiting payment'),
  paid('Paid'),
  expired('Expired');

  const OrderStatus(this.label);
  final String label;
}

String _uuid(dynamic value) {
  if (value is! String ||
      !RegExp(r'^[0-9a-f]{8}-(?:[0-9a-f]{4}-){3}[0-9a-f]{12}$')
          .hasMatch(value)) {
    throw const FormatException('Invalid ID');
  }
  return value;
}

class OrderSummary {
  const OrderSummary({
    required this.id,
    required this.intentId,
    required this.totalCents,
    required this.status,
    required this.createdAt,
    required this.expiresAt,
  });

  final String id;
  final String intentId;
  final int totalCents;
  final OrderStatus status;
  final DateTime createdAt;
  final DateTime expiresAt;

  String get reference => id.substring(0, 8).toUpperCase();

  factory OrderSummary.fromJson(Map<String, dynamic> json) {
    final intent = json['payment_intents'] as Map<String, dynamic>?;
    final expiry = DateTime.parse((intent ?? json)['expires_at'] as String);
    final amount = json['amount_cents'] as int;
    if (json['currency'] != 'USD' || amount <= 0) {
      throw const FormatException('Invalid amount');
    }
    return OrderSummary(
      id: _uuid(json['order_id'] ?? json['id']),
      intentId: _uuid(
        intent == null ? json['payment_intent_id'] : intent['id'],
      ),
      totalCents: amount,
      createdAt: DateTime.parse(json['created_at'] as String),
      expiresAt: expiry,
      status: switch (json['status']) {
        'paid' => OrderStatus.paid,
        'expired' => OrderStatus.expired,
        // The history query reads raw tables. RPC results use server time.
        'pending_payment' =>
          intent != null && !expiry.isAfter(DateTime.now())
              ? OrderStatus.expired
              : OrderStatus.pending,
        _ => throw const FormatException('Unknown order status'),
      },
    );
  }
}

typedef OrderLine = ({
  int productId,
  String title,
  int quantity,
  int unitCents,
});

class DemoPayment {
  DemoPayment._(this.order, this.lines, this.receiptId);

  final OrderSummary order;
  final List<OrderLine> lines;
  final String? receiptId;
  Uri get goPayUri =>
      Uri(scheme: 'gopay', host: 'payment', path: '/${order.intentId}');

  factory DemoPayment.fromJson(Map<String, dynamic> json) {
    final order = OrderSummary.fromJson(json);
    final lines = <OrderLine>[];
    final ids = <int>{};
    var total = 0;
    for (final row in json['items'] as List) {
      final line = (
        productId: row['product_id'] as int,
        title: row['title'] as String,
        quantity: row['quantity'] as int,
        unitCents: row['unit_price_cents'] as int,
      );
      if (line.productId <= 0 ||
          !ids.add(line.productId) ||
          line.quantity < 1 ||
          line.quantity > 99 ||
          line.unitCents <= 0) {
        throw const FormatException('Invalid order line');
      }
      lines.add(line);
      total += line.unitCents * line.quantity;
    }
    if (json['merchant'] != 'Fuel Health' || order.totalCents != total) {
      throw const FormatException('Order mismatch');
    }
    final receipt = order.status == OrderStatus.paid
        ? _uuid(json['receipt_id'])
        : null;
    return DemoPayment._(order, List.unmodifiable(lines), receipt);
  }
}
