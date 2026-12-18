import 'package:flutter/material.dart';
import 'package:equatable/equatable.dart';

@immutable
class Product extends Equatable {
  const Product({
    required this.id,
    required this.title,
    required this.brand,
    required this.price,
    required this.description,
    required this.category,
    required this.imageUrl,
    required this.rating,
    required this.reviewCount,
    this.stock = 0,
    this.weight = '',
    this.flavor = '',
  });

  final int id;
  final String title;
  final String brand;
  final double price;
  final String description;
  final String category;
  final String imageUrl;
  final double rating;
  final int reviewCount;
  final int stock;
  final String weight;
  final String flavor;
  String get cartId => id.toString();

  factory Product.fromJson(Map<String, dynamic> json) {
    final ratingData = json['rating'];
    final ratingJson = ratingData is Map<String, dynamic>
        ? ratingData
        : const <String, dynamic>{};

    return Product(
      id: (json['id'] as num?)?.toInt() ?? 0,
      title: json['title'] as String? ?? '',
      brand: json['brand'] as String? ?? '',
      price: (json['price'] as num?)?.toDouble() ?? 0.0,
      description: json['description'] as String? ?? '',
      category: json['category'] as String? ?? '',
      imageUrl: json['image_url'] as String? ?? json['image'] as String? ?? '',
      rating:
          (ratingData as num?)?.toDouble() ??
          (ratingJson['rate'] as num?)?.toDouble() ??
          0.0,
      reviewCount:
          (json['review_count'] as num?)?.toInt() ??
          (ratingJson['count'] as num?)?.toInt() ??
          0,
      stock: (json['stock'] as num?)?.toInt() ?? 0,
      weight: json['weight'] as String? ?? '',
      flavor: json['flavor'] as String? ?? '',
    );
  }

  Map<String, dynamic> toSupabaseJson({String? imageUrlOverride}) => {
    'title': title,
    'brand': brand,
    'price': price,
    'description': description,
    'category': category,
    'image_url': imageUrlOverride ?? imageUrl,
    'rating': rating,
    'review_count': reviewCount,
    'stock': stock,
    'weight': weight,
    'flavor': flavor,
  };

  @override
  List<Object?> get props => [
    id,
    title,
    brand,
    price,
    description,
    category,
    imageUrl,
    rating,
    reviewCount,
    stock,
    weight,
    flavor,
  ];
}
