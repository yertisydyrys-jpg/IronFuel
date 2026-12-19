import 'product.dart';

class CartItem {
  const CartItem(this.product, this.quantity);

  final Product product;
  final int quantity;

  int get unitCents => (product.price * 100).round();
  int get totalCents => unitCents * quantity;
  bool get canIncrease => quantity < 99 && quantity < product.stock;

  Map<String, dynamic> toJson() => {
    'id': product.id,
    'title': product.title,
    'category': product.category,
    'stock': product.stock,
    'price': product.price,
    // Avoid persisting inline photos in SharedPreferences.
    if (!product.imageUrl.startsWith('data:')) 'image_url': product.imageUrl,
    'quantity': quantity,
  };

  factory CartItem.fromJson(Map<String, dynamic> json) {
    final product = Product.fromJson(json);
    final quantity = json['quantity'] as int;
    if (product.id <= 0 ||
        product.title.isEmpty ||
        !product.price.isFinite ||
        product.price <= 0 ||
        quantity < 1 ||
        quantity > 99) {
      throw const FormatException('Invalid cart line');
    }
    return CartItem(product, quantity);
  }
}

String usd(int cents) =>
    '\$${cents ~/ 100}.${(cents % 100).toString().padLeft(2, '0')}';
