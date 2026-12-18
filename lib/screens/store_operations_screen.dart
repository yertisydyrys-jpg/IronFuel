import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/store_operation.dart';
import '../providers/store_operations_provider.dart';

class StoreOperationsScreen extends StatelessWidget {
  const StoreOperationsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Store Operations')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openOperationForm(context),
        icon: const Icon(Icons.add),
        label: const Text('New operation'),
      ),
      body: Consumer<StoreOperationsProvider>(
        builder: (context, store, _) {
          if (store.isLoading) {
            return const Center(child: CircularProgressIndicator());
          }
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
            children: [
              Card(
                color: Theme.of(context).colorScheme.primaryContainer,
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Net profit',
                        style: Theme.of(context).textTheme.labelLarge,
                      ),
                      Text(
                        '\$${store.profit.toStringAsFixed(2)}',
                        style: Theme.of(context).textTheme.headlineMedium
                            ?.copyWith(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Expanded(
                            child: _SummaryValue(
                              label: 'Revenue',
                              value: store.revenue,
                              color: Colors.green,
                            ),
                          ),
                          Expanded(
                            child: _SummaryValue(
                              label: 'Costs',
                              value: store.expenses,
                              color: Colors.red,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Text(
                'Recent operations',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
              ),
              const SizedBox(height: 8),
              if (store.operations.isEmpty)
                const Card(
                  child: ListTile(
                    leading: Icon(Icons.receipt_long_outlined),
                    title: Text('No operations yet'),
                  ),
                )
              else
                ...store.operations.map(
                  (operation) => Card(
                    child: ListTile(
                      leading: CircleAvatar(
                        backgroundColor: operation.isSale
                            ? Colors.green.withValues(alpha: 0.15)
                            : Colors.red.withValues(alpha: 0.15),
                        child: Icon(
                          operation.isSale
                              ? Icons.point_of_sale
                              : Icons.local_shipping_outlined,
                          color: operation.isSale ? Colors.green : Colors.red,
                        ),
                      ),
                      title: Text(operation.productName),
                      subtitle: Text(
                        '${operation.category} • ${operation.location}\n'
                        '${operation.quantity} pcs • ${operation.date.year}-${operation.date.month.toString().padLeft(2, '0')}-${operation.date.day.toString().padLeft(2, '0')}',
                      ),
                      isThreeLine: true,
                      trailing: PopupMenuButton<String>(
                        onSelected: (value) {
                          if (value == 'edit') {
                            _openOperationForm(context, operation);
                          } else {
                            _confirmDelete(context, operation);
                          }
                        },
                        itemBuilder: (_) => const [
                          PopupMenuItem(value: 'edit', child: Text('Edit')),
                          PopupMenuItem(value: 'delete', child: Text('Delete')),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _openOperationForm(
    BuildContext context, [
    StoreOperation? operation,
  ]) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _OperationForm(operation: operation),
    );
  }

  Future<void> _confirmDelete(
    BuildContext context,
    StoreOperation operation,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete operation?'),
        content: Text(operation.productName),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed == true && context.mounted) {
      await context.read<StoreOperationsProvider>().remove(operation.id);
    }
  }
}

class _SummaryValue extends StatelessWidget {
  const _SummaryValue({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final double value;
  final Color color;

  @override
  Widget build(BuildContext context) => Row(
        children: [
          Container(
            width: 8,
            height: 38,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(8),
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label),
              Text(
                '\$${value.toStringAsFixed(2)}',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ],
          ),
        ],
      );
}

class _OperationForm extends StatefulWidget {
  const _OperationForm({this.operation});

  final StoreOperation? operation;

  @override
  State<_OperationForm> createState() => _OperationFormState();
}

class _OperationFormState extends State<_OperationForm> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _productController;
  late final TextEditingController _categoryController;
  late final TextEditingController _quantityController;
  late final TextEditingController _amountController;
  late final TextEditingController _locationController;
  late final TextEditingController _commentController;
  late OperationType _type;
  late DateTime _date;

  @override
  void initState() {
    super.initState();
    final operation = widget.operation;
    _type = operation?.type ?? OperationType.sale;
    _date = operation?.date ?? DateTime.now();
    _productController =
        TextEditingController(text: operation?.productName ?? '');
    _categoryController =
        TextEditingController(text: operation?.category ?? '');
    _quantityController =
        TextEditingController(text: operation?.quantity.toString() ?? '1');
    _amountController =
        TextEditingController(text: operation?.amount.toStringAsFixed(2) ?? '');
    _locationController =
        TextEditingController(text: operation?.location ?? '');
    _commentController =
        TextEditingController(text: operation?.comment ?? '');
  }

  @override
  void dispose() {
    _productController.dispose();
    _categoryController.dispose();
    _quantityController.dispose();
    _amountController.dispose();
    _locationController.dispose();
    _commentController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final quantity = int.tryParse(_quantityController.text.trim()) ?? 0;
    final amount = double.tryParse(_amountController.text.trim()) ?? 0;
    final operation = StoreOperation(
      id: widget.operation?.id ??
          'operation-${DateTime.now().microsecondsSinceEpoch}',
      type: _type,
      productName: _productController.text.trim(),
      category: _categoryController.text.trim(),
      quantity: quantity,
      amount: amount,
      date: _date,
      location: _locationController.text.trim(),
      comment: _commentController.text.trim(),
    );
    final store = context.read<StoreOperationsProvider>();
    if (widget.operation == null) {
      await store.add(operation);
    } else {
      await store.update(operation);
    }
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 16,
        bottom: MediaQuery.viewInsetsOf(context).bottom + 20,
      ),
      child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                widget.operation == null ? 'New operation' : 'Edit operation',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
              ),
              const SizedBox(height: 12),
              SegmentedButton<OperationType>(
                segments: const [
                  ButtonSegment(
                    value: OperationType.sale,
                    label: Text('Sale'),
                    icon: Icon(Icons.point_of_sale),
                  ),
                  ButtonSegment(
                    value: OperationType.purchase,
                    label: Text('Purchase'),
                    icon: Icon(Icons.local_shipping_outlined),
                  ),
                ],
                selected: {_type},
                onSelectionChanged: (values) =>
                    setState(() => _type = values.first),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _productController,
                decoration: const InputDecoration(
                  labelText: 'Product',
                  border: OutlineInputBorder(),
                ),
                validator: (value) =>
                    value == null || value.trim().isEmpty ? 'Enter a product' : null,
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _categoryController,
                decoration: const InputDecoration(
                  labelText: 'Category',
                  border: OutlineInputBorder(),
                ),
                validator: (value) =>
                    value == null || value.trim().isEmpty ? 'Enter a category' : null,
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _quantityController,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Quantity',
                        border: OutlineInputBorder(),
                      ),
                      validator: (value) {
                        final quantity = int.tryParse(value?.trim() ?? '');
                        return quantity == null || quantity < 1
                            ? 'Min. 1'
                            : null;
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextFormField(
                      controller: _amountController,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(
                        labelText: 'Amount',
                        prefixText: '\$ ',
                        border: OutlineInputBorder(),
                      ),
                      validator: (value) {
                        final amount = double.tryParse(value?.trim() ?? '');
                        return amount == null || amount <= 0
                            ? 'Enter amount'
                            : null;
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _locationController,
                decoration: const InputDecoration(
                  labelText: 'Store / warehouse / delivery address',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _commentController,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Comment',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: () async {
                  final selected = await showDatePicker(
                    context: context,
                    initialDate: _date,
                    firstDate: DateTime(2020),
                    lastDate: DateTime(2100),
                  );
                  if (selected != null) setState(() => _date = selected);
                },
                icon: const Icon(Icons.calendar_today_outlined),
                label: Text(
                  '${_date.year}-${_date.month.toString().padLeft(2, '0')}-${_date.day.toString().padLeft(2, '0')}',
                ),
              ),
              const SizedBox(height: 14),
              FilledButton(
                onPressed: _save,
                child: const Text('Save operation'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
