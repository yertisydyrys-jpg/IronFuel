import 'package:flutter/foundation.dart';

@immutable
class StorePhoto {
  const StorePhoto({
    required this.id,
    required this.storagePath,
    required this.capturedAt,
    required this.signedUrl,
  });

  final String id;
  final String storagePath;
  final DateTime capturedAt;
  final String signedUrl;

  factory StorePhoto.fromJson(
    Map<String, dynamic> json, {
    required String signedUrl,
  }) => StorePhoto(
    id: json['id'] as String,
    storagePath: json['storage_path'] as String,
    capturedAt: DateTime.parse(json['captured_at'] as String).toLocal(),
    signedUrl: signedUrl,
  );
}
