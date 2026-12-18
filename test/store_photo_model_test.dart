import 'package:flutter_test/flutter_test.dart';

import 'package:iron_fuel/models/store_photo.dart';

void main() {
  test('store photo maps Supabase metadata and signed image URL', () {
    const timestamp = '2026-12-12T08:30:00.000Z';
    final photo = StorePhoto.fromJson({
      'id': 'photo-id',
      'storage_path': 'user-id/photo.jpg',
      'captured_at': timestamp,
    }, signedUrl: 'https://example.com/signed-photo');

    expect(photo.id, 'photo-id');
    expect(photo.storagePath, 'user-id/photo.jpg');
    expect(photo.capturedAt, DateTime.parse(timestamp).toLocal());
    expect(photo.signedUrl, 'https://example.com/signed-photo');
  });
}
