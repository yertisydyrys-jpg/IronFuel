import 'dart:convert';

import 'package:flutter/material.dart';

class ProductImage extends StatelessWidget {
  const ProductImage({
    required this.imageUrl,
    required this.category,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    super.key,
  });

  final String imageUrl;
  final String category;
  final double? width;
  final double? height;
  final BoxFit fit;

  String get _assetPath {
    if (imageUrl.startsWith('assets/')) return imageUrl;
    return _categoryAssetPath;
  }

  String get _categoryAssetPath {
    switch (category) {
      case 'Protein':
        return 'assets/products/protein.png';
      case 'Creatine':
        return 'assets/products/creatine.png';
      case 'Amino Acids':
        return 'assets/products/amino_acids.png';
      case 'Gainers':
        return 'assets/products/gainers.png';
      case 'Pre-workout':
        return 'assets/products/pre_workout.png';
      case 'Vitamins':
        return 'assets/products/vitamins.png';
      default:
        return 'assets/products/accessories.png';
    }
  }

  @override
  Widget build(BuildContext context) {
    if (imageUrl.startsWith('data:image/')) {
      final separator = imageUrl.indexOf(',');
      if (separator > 0) {
        try {
          return Image.memory(
            base64Decode(imageUrl.substring(separator + 1)),
            width: width,
            height: height,
            fit: fit,
            errorBuilder: (_, _, _) => _placeholder(context),
          );
        } on FormatException {
          return _placeholder(context);
        }
      }
    }

    final uri = Uri.tryParse(imageUrl);
    final isNetworkImage =
        uri != null &&
        uri.hasAuthority &&
        (uri.scheme == 'http' || uri.scheme == 'https');
    if (isNetworkImage) {
      return Image.network(
        imageUrl,
        width: width,
        height: height,
        fit: fit,
        errorBuilder: (_, _, _) => _categoryAsset(context),
      );
    }

    return _assetImage(context, _assetPath);
  }

  Widget _categoryAsset(BuildContext context) =>
      _assetImage(context, _categoryAssetPath);

  Widget _assetImage(BuildContext context, String path) => Image.asset(
    path,
    width: width,
    height: height,
    fit: fit,
    errorBuilder: (_, _, _) => _placeholder(context),
  );

  Widget _placeholder(BuildContext context) => Container(
    width: width,
    height: height,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
    ),
    child: Icon(
      Icons.image_outlined,
      size: 56,
      color: Theme.of(context).colorScheme.outline,
    ),
  );
}
