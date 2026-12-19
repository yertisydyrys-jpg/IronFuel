import 'package:uuid/uuid.dart';

import 'cart_item.dart';

// Keep the original request for retries. Track separately how many of those
// units still belong to this cart after edits, removal or clearing.
class CheckoutDraft {
  CheckoutDraft._(this.key, this.quantities, this.remaining, this.intentId);

  final String key;
  final Map<int, int> quantities;
  final Map<int, int> remaining;
  String? intentId;

  factory CheckoutDraft.start(Iterable<CartItem> lines) {
    final items = {for (final line in lines) line.product.id: line.quantity};
    return CheckoutDraft._(const Uuid().v4(), Map.unmodifiable(items), {
      ...items,
    }, null);
  }

  void limitRemaining(int productId, int count) {
    if (count < (remaining[productId] ?? 0)) remaining[productId] = count;
  }

  Map<String, dynamic> toJson() => {
    'key': key,
    'intent': intentId,
    'items': [
      for (final e in quantities.entries)
        {'id': e.key, 'quantity': e.value, 'remaining': remaining[e.key]},
    ],
  };

  factory CheckoutDraft.fromJson(Map<String, dynamic> data) {
    final quantities = <int, int>{};
    final remaining = <int, int>{};
    for (final row in data['items'] as List) {
      final id = row['id'] as int;
      final count = row['quantity'] as int;
      final left = row['remaining'] as int;
      if (id <= 0 ||
          count < 1 ||
          count > 99 ||
          left < 0 ||
          left > count ||
          quantities.containsKey(id)) {
        throw const FormatException('Invalid pending cart');
      }
      quantities[id] = count;
      remaining[id] = left;
    }
    final key = data['key'] as String;
    final intent = data['intent'] as String?;
    if (quantities.isEmpty ||
        quantities.length > 50 ||
        !Uuid.isValidUUID(fromString: key) ||
        (intent != null && !Uuid.isValidUUID(fromString: intent))) {
      throw const FormatException('Invalid pending order');
    }
    return CheckoutDraft._(
      key,
      Map.unmodifiable(quantities),
      remaining,
      intent,
    );
  }
}
