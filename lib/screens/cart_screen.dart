import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/cart_item.dart';
import '../providers/cart_provider.dart';
import '../widgets/product_image.dart';
import 'checkout_screen.dart';
import 'orders_screen.dart';

class CartButton extends StatelessWidget {
  const CartButton({super.key});

  @override
  Widget build(BuildContext context) {
    final count = context.select<CartProvider, int>((c) => c.itemCount);
    return IconButton(
      tooltip: 'Open cart ($count items)',
      onPressed: () => Navigator.push(
        context,
        MaterialPageRoute<void>(builder: (_) => const CartScreen()),
      ),
      icon: Badge.count(
        count: count,
        isLabelVisible: count > 0,
        child: const Icon(Icons.shopping_cart_outlined),
      ),
    );
  }
}

class CartScreen extends StatelessWidget {
  const CartScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final cart = context.watch<CartProvider>();
    final items = cart.items;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Your cart'),
        actions: [
          IconButton(
            tooltip: 'My orders',
            icon: const Icon(Icons.receipt_long_outlined),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute<void>(builder: (_) => const OrdersScreen()),
            ),
          ),
          if (items.isNotEmpty)
            IconButton(
              tooltip: 'Clear All',
              onPressed: cart.busy ? null : () => _confirmClear(context),
              icon: const Icon(Icons.delete_sweep_outlined),
            ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              children: [
                if (cart.saveFailed)
                  const Text(
                    'Could not save or restore this cart. Check My orders before retrying.',
                  ),
                if (cart.hasCheckout)
                  Card(
                    color: Theme.of(context).colorScheme.surfaceContainerHigh,
                    child: ListTile(
                      leading: const Icon(Icons.schedule),
                      title: const Text('Continue checkout'),
                      subtitle: const Text(
                        'Cart edits apply to your next order.',
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: cart.busy ? null : () => _checkout(context, cart),
                    ),
                  ),
                if (items.isEmpty) ...[
                  const SizedBox(height: 56),
                  const Icon(Icons.shopping_cart_outlined, size: 56),
                  const SizedBox(height: 16),
                  Text(
                    'Your order is empty',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 20),
                ] else ...[
                  for (final line in items) _CartLine(line),
                  const SizedBox(height: 16),
                  const Divider(),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: 12,
                      horizontal: 4,
                    ),
                    child: Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text('Estimated total · ${cart.itemCount} units'),
                        Text(
                          usd(cart.totalCents),
                          style: Theme.of(context).textTheme.headlineSmall
                              ?.copyWith(fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                  ),
                  if (!cart.hasCheckout)
                    FilledButton(
                      onPressed: cart.busy || !cart.available
                          ? null
                          : () => _checkout(context, cart),
                      child: const Text('Checkout'),
                    ),
                ],
                const SizedBox(height: 10),
                OutlinedButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Back to catalog'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _checkout(BuildContext context, CartProvider cart) {
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => CheckoutScreen(intentId: cart.pendingId),
      ),
    );
  }

  Future<void> _confirmClear(BuildContext context) async {
    final cart = context.read<CartProvider>();
    final user = cart.owner;
    if (cart.items.isEmpty) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Clear your cart?'),
        content: Text(
          cart.hasCheckout
              ? 'Removing items will not cancel the pending order.'
              : 'All items will be removed from your cart.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Clear All'),
          ),
        ],
      ),
    );

    if (confirmed == true && context.mounted && user == cart.owner) {
      cart.clear();
    }
  }
}

class _CartLine extends StatelessWidget {
  const _CartLine(this.line);
  final CartItem line;

  @override
  Widget build(BuildContext context) {
    final cart = context.read<CartProvider>();
    final product = line.product;
    final colors = Theme.of(context).colorScheme;
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 6),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: ProductImage(
                    imageUrl: product.imageUrl,
                    category: product.category,
                    width: 52,
                    height: 52,
                    fit: BoxFit.cover,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        product.title,
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                      Text(
                        '${usd(line.unitCents)} each',
                        style: TextStyle(color: colors.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Remove ${product.title}',
                  onPressed: cart.busy ? null : () => cart.removeItem(product),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 12,
                children: [
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: colors.surfaceContainerHigh,
                      borderRadius: BorderRadius.circular(28),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          tooltip: 'Decrease quantity',
                          icon: const Icon(Icons.remove),
                          onPressed: cart.busy || line.quantity == 1
                              ? null
                              : () => cart.decrease(product),
                        ),
                        Text(
                          '${line.quantity}',
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                        IconButton(
                          tooltip: 'Increase quantity',
                          icon: const Icon(Icons.add),
                          onPressed: cart.busy || !line.canIncrease
                              ? null
                              : () => cart.addItem(product),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    usd(line.totalCents),
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ],
              ),
            ),
            if (!line.canIncrease)
              Text(
                line.quantity > product.stock
                    ? 'Only ${product.stock} in stock. Reduce quantity or remove.'
                    : 'Limit reached',
                style: Theme.of(context).textTheme.bodySmall,
              ),
          ],
        ),
      ),
    );
  }
}
