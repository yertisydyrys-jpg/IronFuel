import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/cart_item.dart';
import '../models/demo_order.dart';
import '../providers/cart_provider.dart';
import '../providers/catalog_provider.dart';
import '../repositories/order_repository.dart';

class CheckoutScreen extends StatefulWidget {
  const CheckoutScreen({super.key, this.intentId});
  final String? intentId;

  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen>
    with WidgetsBindingObserver {
  late final String? _owner;
  DemoPayment? _payment;
  String? _error;
  bool _loading = false;
  bool _launching = false;
  String? get _id => _payment?.order.intentId ?? widget.intentId;

  @override
  void initState() {
    super.initState();
    _owner = context.read<CartProvider>().owner;
    WidgetsBinding.instance.addObserver(this);
    if (_id != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _request();
      });
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        _id != null &&
        _payment?.order.status != OrderStatus.paid) {
      _request();
    }
  }

  Future<void> _request() async {
    final cart = context.read<CartProvider>();
    if (_loading || _owner != cart.owner) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final activeCheckout = _id == null || cart.pendingId == _id;
      final payment = await cart.checkout(intentId: _id);
      if (!mounted || _owner != cart.owner) return;
      setState(() => _payment = payment);
      if (activeCheckout && payment.order.status == OrderStatus.paid) {
        final catalog = context.read<CatalogProvider?>();
        try {
          await catalog?.refreshProducts();
        } catch (_) {
          if (mounted) {
            _notice('Payment confirmed. Refresh Shop to see current stock.');
          }
        }
      }
    } catch (e) {
      if (mounted) setState(() => _error = checkoutMessage(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _openGoPay() async {
    if (_launching) return;
    setState(() => _launching = true);
    var opened = false;
    try {
      opened = await launchUrl(
        _payment!.goPayUri,
        mode: LaunchMode.externalApplication,
      );
    } catch (_) {
      // The manual path also works when the OS cannot handle custom schemes.
    } finally {
      if (mounted) {
        setState(() => _launching = false);
        if (!opened) {
          _notice('Could not open GoPay. Copy the payment ID below.');
        }
      }
    }
  }

  void _notice(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _copy() async {
    try {
      await Clipboard.setData(ClipboardData(text: _id!));
      if (mounted) _notice('Payment ID copied');
    } catch (_) {
      if (mounted) _notice('Select the payment ID to copy it manually.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final cart = context.watch<CartProvider>();
    final payment = _payment;
    final order = payment?.order;
    final status = order?.status;
    final busy = cart.busy || _loading;
    final theme = Theme.of(context);
    final retry = _id == null && cart.hasCheckout;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          order == null || cart.owner != _owner
              ? 'Checkout'
              : 'Order #${order.reference}',
        ),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 620),
            child: cart.owner != _owner
                ? const Text('Account changed. Reopen your orders.')
                : ListView(
                    padding: const EdgeInsets.all(20),
                    children: [
                      Text(
                        'FUEL HEALTH   /   DEMO USD',
                        style: theme.textTheme.labelLarge,
                      ),
                      const SizedBox(height: 10),
                      Text(
                        status?.label ??
                            (_id == null ? 'Review order' : 'Order details'),
                        style: theme.textTheme.headlineMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 16),
                      if (busy) const LinearProgressIndicator(),
                      if (_error != null)
                        Card(
                          color: theme.colorScheme.errorContainer,
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Text(
                              _error!,
                              style: TextStyle(
                                color: theme.colorScheme.onErrorContainer,
                              ),
                            ),
                          ),
                        ),
                      if (cart.saveFailed)
                        const Text(
                          'Local save failed. You can find submitted orders in My orders.',
                        ),
                      if (payment != null || (_id == null && !retry)) ...[
                        Card(
                          margin: EdgeInsets.zero,
                          child: Padding(
                            padding: const EdgeInsets.all(18),
                            child: Column(
                              children: [
                                if (payment != null)
                                  for (final line in payment.lines)
                                    _line(
                                      line.title,
                                      line.quantity,
                                      line.unitCents,
                                    )
                                else
                                  for (final line in cart.items)
                                    _line(
                                      line.product.title,
                                      line.quantity,
                                      line.unitCents,
                                    ),
                                const Divider(height: 28),
                                SizedBox(
                                  width: double.infinity,
                                  child: Wrap(
                                    alignment: WrapAlignment.spaceBetween,
                                    crossAxisAlignment:
                                        WrapCrossAlignment.center,
                                    children: [
                                      Text(
                                        order == null
                                            ? 'Estimated total'
                                            : 'Total',
                                      ),
                                      Text(
                                        usd(
                                          order?.totalCents ?? cart.totalCents,
                                        ),
                                        style: theme.textTheme.headlineSmall
                                            ?.copyWith(
                                              fontWeight: FontWeight.w700,
                                            ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 18),
                      ],
                      if (_id == null) ...[
                        Text(
                          retry
                              ? 'Retry the original order. Any new cart changes will stay separate.'
                              : 'The store will verify stock and prices. Review the final total before paying in GoPay.',
                        ),
                        const SizedBox(height: 16),
                        FilledButton(
                          onPressed: busy ? null : _request,
                          child: Text(
                            retry ? 'Retry checkout' : 'Create order',
                          ),
                        ),
                      ] else if (status == OrderStatus.paid) ...[
                        const ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: Icon(Icons.check_circle_outline),
                          title: Text('Payment confirmed'),
                        ),
                        SelectableText('Receipt ID\n${payment!.receiptId}'),
                      ] else if (status == OrderStatus.expired)
                        const Text(
                          'Payment expired. Return to your cart to start a new order.',
                        )
                      else ...[
                        if (order != null) ...[
                          Text(
                            'Pay by ${localDate(order.expiresAt)} · virtual funds only',
                          ),
                          const SizedBox(height: 12),
                          FilledButton.icon(
                            onPressed: busy || _launching || _error != null
                                ? null
                                : _openGoPay,
                            icon: const Icon(Icons.open_in_new),
                            label: const Text('Pay with GoPay'),
                          ),
                        ],
                        OutlinedButton.icon(
                          onPressed: busy ? null : _request,
                          icon: const Icon(Icons.refresh),
                          label: const Text('Check payment status'),
                        ),
                        if (order != null) ...[
                          const Divider(height: 36),
                          const Text(
                            'If GoPay doesn’t open, enter this payment ID in GoPay.',
                          ),
                          const SizedBox(height: 10),
                          SelectableText(
                            _id!,
                            style: theme.textTheme.bodyMedium,
                          ),
                          TextButton.icon(
                            onPressed: _copy,
                            icon: const Icon(Icons.copy),
                            label: const Text('Copy payment ID'),
                          ),
                        ],
                      ],
                    ],
                  ),
          ),
        ),
      ),
    );
  }

  Widget _line(String title, int quantity, int cents) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: Theme.of(context).textTheme.titleSmall),
        SizedBox(
          width: double.infinity,
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: 12,
            children: [
              Text('$quantity × ${usd(cents)}'),
              Text(usd(cents * quantity)),
            ],
          ),
        ),
      ],
    ),
  );
}

String localDate(DateTime date) {
  final d = date.toLocal();
  String pad(int n) => n.toString().padLeft(2, '0');
  return '${pad(d.day)}.${pad(d.month)}.${d.year} · ${pad(d.hour)}:${pad(d.minute)}';
}
