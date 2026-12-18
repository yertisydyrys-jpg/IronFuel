import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../bloc/auth/auth_cubit.dart';
import '../bloc/auth/auth_state.dart';
import '../models/product.dart';
import '../providers/catalog_provider.dart';
import '../widgets/product_image.dart';

class CatalogManagementScreen extends StatelessWidget {
  const CatalogManagementScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final authState = Provider.of<AuthCubit?>(context)?.state;
    if (authState is! AuthSuccess || !authState.isAdmin) {
      return Scaffold(
        appBar: AppBar(title: const Text('Catalog Management')),
        body: const Center(
          child: Text('Administrator access required.'),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Catalog Management')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openForm(context),
        icon: const Icon(Icons.add),
        label: const Text('Add product'),
      ),
      body: Consumer<CatalogProvider>(
        builder: (context, catalog, _) => ListView.separated(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
          itemCount: catalog.products.length,
          separatorBuilder: (_, _) => const SizedBox(height: 8),
          itemBuilder: (context, index) {
            final product = catalog.products[index];
            return Card(
              child: ListTile(
                leading: const CircleAvatar(child: Icon(Icons.fitness_center)),
                title: Text(product.title),
                subtitle: Text(
                  '${product.brand} • ${product.category}\n'
                  '${product.weight} • Stock: ${product.stock}',
                ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '\$${product.price.toStringAsFixed(2)}',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    PopupMenuButton<String>(
                      onSelected: (value) {
                        if (value == 'edit') {
                          _openForm(context, product);
                        } else {
                          _remove(context, catalog, product);
                        }
                      },
                      itemBuilder: (_) => const [
                        PopupMenuItem(value: 'edit', child: Text('Edit')),
                        PopupMenuItem(value: 'delete', child: Text('Delete')),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Future<void> _openForm(BuildContext context, [Product? product]) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _ProductForm(product: product),
    );
  }

  Future<void> _remove(
    BuildContext context,
    CatalogProvider catalog,
    Product product,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete product?'),
        content: Text(product.title),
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
      final index = catalog.indexOfProduct(product.id);
      if (index < 0) return;
      try {
        await catalog.removeProduct(index);
      } on PostgrestException catch (error) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Could not delete product: ${error.message}'),
            ),
          );
        }
      }
    }
  }
}

class _ProductForm extends StatefulWidget {
  const _ProductForm({this.product});

  final Product? product;

  @override
  State<_ProductForm> createState() => _ProductFormState();
}

class _ProductFormState extends State<_ProductForm> {
  final _formKey = GlobalKey<FormState>();
  final ImagePicker _imagePicker = ImagePicker();
  late final TextEditingController _title;
  late final TextEditingController _brand;
  late final TextEditingController _category;
  late final TextEditingController _price;
  late final TextEditingController _stock;
  late final TextEditingController _weight;
  late final TextEditingController _flavor;
  late final TextEditingController _description;
  late String _imageUrl;

  @override
  void initState() {
    super.initState();
    final product = widget.product;
    _imageUrl = product?.imageUrl ?? '';
    _title = TextEditingController(text: product?.title ?? '');
    _brand = TextEditingController(text: product?.brand ?? '');
    _category = TextEditingController(text: product?.category ?? '');
    _price = TextEditingController(
      text: product?.price.toStringAsFixed(2) ?? '',
    );
    _stock = TextEditingController(text: product?.stock.toString() ?? '');
    _weight = TextEditingController(text: product?.weight ?? '');
    _flavor = TextEditingController(text: product?.flavor ?? '');
    _description = TextEditingController(text: product?.description ?? '');
  }

  @override
  void dispose() {
    _title.dispose();
    _brand.dispose();
    _category.dispose();
    _price.dispose();
    _stock.dispose();
    _weight.dispose();
    _flavor.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final product = Product(
      id: widget.product?.id ?? DateTime.now().microsecondsSinceEpoch,
      title: _title.text.trim(),
      brand: _brand.text.trim(),
      price: double.parse(_price.text.trim()),
      description: _description.text.trim(),
      category: _category.text.trim(),
      imageUrl: _imageUrl,
      rating: widget.product?.rating ?? 5,
      reviewCount: widget.product?.reviewCount ?? 0,
      stock: int.parse(_stock.text.trim()),
      weight: _weight.text.trim(),
      flavor: _flavor.text.trim(),
    );
    final catalog = context.read<CatalogProvider>();
    try {
      if (widget.product == null) {
        await catalog.addProduct(product);
      } else {
        await catalog.updateProduct(product);
      }
      if (mounted) Navigator.pop(context);
    } on PostgrestException catch (error) {
      if (mounted) _showError(context, error.message);
    } on StorageException catch (error) {
      if (mounted) _showError(context, error.message);
    } on FormatException catch (error) {
      if (mounted) _showError(context, error.message);
    }
  }

  void _showError(BuildContext context, String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text('Could not save product: $message')));
  }

  Future<void> _pickProductPhoto() async {
    try {
      final image = await _imagePicker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 80,
        maxWidth: 1400,
      );
      if (image == null) return;
      final bytes = await image.readAsBytes();
      if (!mounted) return;
      final mimeType = image.mimeType ?? 'image/jpeg';
      setState(() {
        _imageUrl = 'data:$mimeType;base64,${base64Encode(bytes)}';
      });
    } on PlatformException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Could not open photo picker: ${error.message ?? error.code}',
          ),
        ),
      );
    }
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
                widget.product == null ? 'Add product' : 'Edit product',
                style: Theme.of(context).textTheme.titleLarge
                    ?.copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 12),
              _field(_title, 'Name'),
              _field(_brand, 'Brand'),
              _field(_category, 'Category'),
              Text(
                'Product photo',
                style: Theme.of(context).textTheme.titleSmall,
              ),
              const SizedBox(height: 8),
              SizedBox(
                height: 190,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: ProductImage(
                    imageUrl: _imageUrl,
                    category: _category.text.trim(),
                    fit: BoxFit.contain,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  OutlinedButton.icon(
                    onPressed: _pickProductPhoto,
                    icon: const Icon(Icons.photo_library_outlined),
                    label: const Text('Choose photo'),
                  ),
                  if (_imageUrl.startsWith('data:image/'))
                    TextButton.icon(
                      onPressed: () => setState(() => _imageUrl = ''),
                      icon: const Icon(Icons.delete_outline),
                      label: const Text('Remove photo'),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(child: _field(_price, 'Price')),
                  const SizedBox(width: 10),
                  Expanded(child: _field(_stock, 'Stock')),
                ],
              ),
              Row(
                children: [
                  Expanded(child: _field(_weight, 'Weight')),
                  const SizedBox(width: 10),
                  Expanded(child: _field(_flavor, 'Flavor')),
                ],
              ),
              TextFormField(
                controller: _description,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Description',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 14),
              FilledButton(onPressed: _save, child: const Text('Save product')),
            ],
          ),
        ),
      ),
    );
  }

  Widget _field(TextEditingController controller, String label) {
    final isNumber = label == 'Price' || label == 'Stock';
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: TextFormField(
        controller: controller,
        keyboardType: isNumber
            ? const TextInputType.numberWithOptions(decimal: true)
            : TextInputType.text,
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
        ),
        validator: (value) {
          if (value == null || value.trim().isEmpty) return 'Required';
          if (label == 'Price' &&
              (double.tryParse(value.trim()) == null ||
                  double.parse(value.trim()) <= 0)) {
            return 'Invalid price';
          }
          if (label == 'Stock' &&
              (int.tryParse(value.trim()) == null ||
                  int.parse(value.trim()) < 0)) {
            return 'Invalid stock';
          }
          return null;
        },
      ),
    );
  }
}
