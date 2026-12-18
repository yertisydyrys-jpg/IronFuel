import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/store_photo.dart';

class StorePhotoRepository {
  StorePhotoRepository(this._client);

  static const _bucket = 'store-photos';
  static const _signedUrlLifetimeSeconds = 3600;

  final SupabaseClient _client;

  Future<List<StorePhoto>> fetchMyPhotos() async {
    final rows = await _client
        .from('store_photos')
        .select('id, storage_path, captured_at')
        .order('captured_at', ascending: false);
    final storage = _client.storage.from(_bucket);
    final photos = <StorePhoto>[];

    for (final row in rows) {
      final path = row['storage_path'] as String;
      final signedUrl = await storage.createSignedUrl(
        path,
        _signedUrlLifetimeSeconds,
      );
      photos.add(StorePhoto.fromJson(row, signedUrl: signedUrl));
    }

    return photos;
  }

  Future<StorePhoto> savePhoto({
    required Uint8List bytes,
    required String mimeType,
    required DateTime capturedAt,
  }) async {
    final user = _client.auth.currentUser;
    if (user == null) {
      throw StateError('Sign in before saving photos.');
    }
    if (bytes.isEmpty) {
      throw const FormatException('The selected photo is empty.');
    }

    final extension = switch (mimeType) {
      'image/jpeg' => 'jpg',
      'image/png' => 'png',
      'image/webp' => 'webp',
      _ => throw const FormatException(
        'Use a JPEG, PNG or WebP photo.',
      ),
    };
    final storage = _client.storage.from(_bucket);
    final storagePath =
        '${user.id}/${capturedAt.toUtc().microsecondsSinceEpoch}.$extension';

    await storage.uploadBinary(
      storagePath,
      bytes,
      fileOptions: FileOptions(contentType: mimeType, upsert: false),
    );

    final Map<String, dynamic> row;
    try {
      row = await _client
          .from('store_photos')
          .insert({
            'user_id': user.id,
            'storage_path': storagePath,
            'captured_at': capturedAt.toUtc().toIso8601String(),
          })
          .select('id, storage_path, captured_at')
          .single();
    } on PostgrestException {
      await storage.remove([storagePath]);
      rethrow;
    }

    final signedUrl = await storage.createSignedUrl(
      storagePath,
      _signedUrlLifetimeSeconds,
    );
    return StorePhoto.fromJson(row, signedUrl: signedUrl);
  }
}
