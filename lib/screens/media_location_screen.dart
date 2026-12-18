import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/store_photo.dart';
import '../repositories/store_photo_repository.dart';
import '../widgets/store_map_view.dart';

const _storePoints = <_StorePoint>[
  _StorePoint(
    name: 'IronFuel Almaty Central',
    address: 'Abay Avenue 10',
    latitude: 43.238949,
    longitude: 76.889709,
  ),
  _StorePoint(
    name: 'IronFuel Medeu',
    address: 'Medeu Sports Complex',
    latitude: 43.154778,
    longitude: 77.051285,
  ),
  _StorePoint(
    name: 'IronFuel Esentai Pickup',
    address: 'Al-Farabi Avenue 77',
    latitude: 43.222012,
    longitude: 76.925568,
  ),
  _StorePoint(
    name: 'IronFuel Main Warehouse',
    address: 'Industrial Zone 4',
    latitude: 43.267923,
    longitude: 76.902329,
  ),
];

class MediaLocationScreen extends StatefulWidget {
  const MediaLocationScreen({super.key});

  @override
  State<MediaLocationScreen> createState() => _MediaLocationScreenState();
}

class _MediaLocationScreenState extends State<MediaLocationScreen> {
  final ImagePicker _imagePicker = ImagePicker();
  late StorePhotoRepository _photoRepository;
  Uint8List? _selectedImageBytes;
  String _selectedMimeType = 'image/jpeg';
  DateTime? _selectedAt;
  List<StorePhoto> _savedPhotos = [];
  Position? _position;
  bool _isLoadingPhotos = true;
  bool _isSavingPhoto = false;
  bool _isLoadingLocation = false;
  bool _repositoryInitialized = false;
  String? _photoLoadError;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_repositoryInitialized) return;
    _repositoryInitialized = true;
    _photoRepository = context.read<StorePhotoRepository>();
    _loadSavedPhotos();
  }

  Future<void> _loadSavedPhotos() async {
    try {
      final photos = await _photoRepository.fetchMyPhotos();
      if (!mounted) return;
      setState(() {
        _savedPhotos = photos;
        _photoLoadError = null;
      });
    } on PostgrestException catch (error) {
      if (mounted) setState(() => _photoLoadError = error.message);
    } on StorageException catch (error) {
      if (mounted) setState(() => _photoLoadError = error.message);
    } on FormatException catch (error) {
      if (mounted) setState(() => _photoLoadError = error.message);
    } on StateError catch (error) {
      if (mounted) setState(() => _photoLoadError = error.message);
    } finally {
      if (mounted) setState(() => _isLoadingPhotos = false);
    }
  }

  Future<bool> _requestCameraPermission() async {
    var status = await Permission.camera.status;
    if (!mounted) return false;
    if (status.isDenied) {
      status = await Permission.camera.request();
    }
    if (!mounted) return false;

    if (status.isGranted) return true;
    if (status.isPermanentlyDenied) {
      await _showAppSettingsDialog(
        title: 'Camera permission is disabled',
        message: 'Allow camera access in app settings to take a photo.',
      );
    } else {
      _showMessage('Camera permission was denied. You can try again.');
    }
    return false;
  }

  Future<void> _takePhoto() async {
    try {
      if (!await _requestCameraPermission()) return;

      // Compress photos to prevent Out-Of-Memory errors on large images.
      final image = await _imagePicker.pickImage(
        source: ImageSource.camera,
        imageQuality: 80,
        maxWidth: 1080,
      );
      if (image == null) return;

      final imageBytes = await image.readAsBytes();
      if (!mounted) return;
      setState(() {
        _selectedImageBytes = imageBytes;
        _selectedMimeType = _imageMimeType(image);
        _selectedAt = DateTime.now();
      });
    } on PlatformException catch (error) {
      _showMessage('Could not open the camera: ${error.message ?? error.code}');
    }
  }

  Future<void> _pickFromGallery() async {
    try {
      // Compress photos to prevent Out-Of-Memory errors on large images.
      final image = await _imagePicker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 80,
        maxWidth: 1080,
      );
      if (image == null) return;

      final imageBytes = await image.readAsBytes();
      if (!mounted) return;
      setState(() {
        _selectedImageBytes = imageBytes;
        _selectedMimeType = _imageMimeType(image);
        _selectedAt = DateTime.now();
      });
    } on PlatformException catch (error) {
      _showMessage(
        'Could not open the photo library: ${error.message ?? error.code}',
      );
    }
  }

  Future<void> _saveSelectedPhoto() async {
    final imageBytes = _selectedImageBytes;
    final capturedAt = _selectedAt;
    if (imageBytes == null || capturedAt == null || _isSavingPhoto) return;

    setState(() => _isSavingPhoto = true);
    try {
      final savedPhoto = await _photoRepository.savePhoto(
        bytes: imageBytes,
        mimeType: _selectedMimeType,
        capturedAt: capturedAt,
      );
      if (!mounted) return;
      setState(() {
        _savedPhotos = [savedPhoto, ..._savedPhotos]
          ..sort((a, b) => b.capturedAt.compareTo(a.capturedAt));
        _selectedImageBytes = null;
        _selectedAt = null;
        _photoLoadError = null;
      });
      _showMessage('Photo saved to your private gallery.');
    } on PostgrestException catch (error) {
      _showMessage('Could not save photo: ${error.message}');
    } on StorageException catch (error) {
      _showMessage('Could not save photo: ${error.message}');
    } on FormatException catch (error) {
      _showMessage('Could not save photo: ${error.message}');
    } on StateError catch (error) {
      _showMessage('Could not save photo: ${error.message}');
    } finally {
      if (mounted) setState(() => _isSavingPhoto = false);
    }
  }

  Future<void> _getCurrentLocation() async {
    setState(() => _isLoadingLocation = true);

    try {
      // A. Check that location services are enabled before checking permission.
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!mounted) return;
      if (!serviceEnabled) {
        await _showLocationSettingsDialog();
        return;
      }

      // B. Check permission and request it only when it has been denied.
      var permission = await Geolocator.checkPermission();
      if (!mounted) return;
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (!mounted) return;

      if (permission == LocationPermission.deniedForever) {
        await _showAppSettingsDialog(
          title: 'Location permission is disabled',
          message:
              'Allow location access in app settings to get your position.',
        );
        return;
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.unableToDetermine) {
        _showMessage('Location permission was denied. You can try again.');
        return;
      }

      // C. Read the device position using high-accuracy location.
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
        ),
      );
      if (!mounted) return;
      setState(() => _position = position);
    } on LocationServiceDisabledException {
      await _showLocationSettingsDialog();
    } on PermissionDeniedException {
      _showMessage('Location permission was denied. You can try again.');
    } on PlatformException catch (error) {
      _showMessage(
        'Could not get your location: ${error.message ?? error.code}',
      );
    } catch (error) {
      _showMessage('Could not get your location: $error');
    } finally {
      if (mounted) {
        setState(() => _isLoadingLocation = false);
      }
    }
  }

  Future<void> _showLocationSettingsDialog() async {
    final openSettings = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Location services are off'),
        content: const Text(
          'Turn on location services in system settings to continue.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Open location settings'),
          ),
        ],
      ),
    );

    if (openSettings != true || !mounted) return;
    final opened = await Geolocator.openLocationSettings();
    if (!opened && mounted) {
      _showMessage('Could not open location settings.');
    }
  }

  Future<void> _showAppSettingsDialog({
    required String title,
    required String message,
  }) async {
    final openSettings = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Open app settings'),
          ),
        ],
      ),
    );

    if (openSettings != true || !mounted) return;
    final opened = await openAppSettings();
    if (!opened && mounted) {
      _showMessage('Could not open app settings.');
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Photos and Store Points')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                Text('Photo', style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 12),
                AspectRatio(
                  aspectRatio: 3 / 4,
                  child: Container(
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.surfaceContainer,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: _selectedImageBytes == null
                        ? const Icon(Icons.image_outlined, size: 72)
                        : Stack(
                            fit: StackFit.expand,
                            children: [
                              Image.memory(
                                _selectedImageBytes!,
                                fit: BoxFit.cover,
                              ),
                              if (_selectedAt case final capturedAt?)
                                _PhotoTimestampOverlay(timestamp: capturedAt),
                            ],
                          ),
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 12,
                  runSpacing: 8,
                  children: [
                    FilledButton.icon(
                      onPressed: _takePhoto,
                      icon: const Icon(Icons.camera_alt_outlined),
                      label: const Text('Take photo'),
                    ),
                    OutlinedButton.icon(
                      onPressed: _pickFromGallery,
                      icon: const Icon(Icons.photo_library_outlined),
                      label: const Text('Choose from gallery'),
                    ),
                  ],
                ),
                if (_selectedImageBytes != null) ...[
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: _isSavingPhoto ? null : _saveSelectedPhoto,
                    icon: _isSavingPhoto
                        ? const SizedBox.square(
                            dimension: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.cloud_upload_outlined),
                    label: Text(
                      _isSavingPhoto ? 'Saving photo...' : 'Save photo',
                    ),
                  ),
                ],
                const SizedBox(height: 20),
                _buildSavedPhotoArchive(context),
                const SizedBox(height: 32),
                Text(
                  'Distance and location',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 12),
                Align(
                  alignment: Alignment.centerLeft,
                  child: FilledButton.icon(
                    onPressed: _isLoadingLocation ? null : _getCurrentLocation,
                    icon: _isLoadingLocation
                        ? const SizedBox.square(
                            dimension: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.my_location),
                    label: Text(
                      _isLoadingLocation
                          ? 'Getting location...'
                          : 'Get current location',
                    ),
                  ),
                ),
                if (_position case final position?) ...[
                  const SizedBox(height: 16),
                  Card(
                    child: Column(
                      children: [
                        _PositionRow(
                          label: 'Latitude',
                          value: position.latitude,
                        ),
                        _PositionRow(
                          label: 'Longitude',
                          value: position.longitude,
                        ),
                        _PositionRow(
                          label: 'Accuracy',
                          value: position.accuracy,
                          suffix: ' m',
                        ),
                        _PositionRow(
                          label: 'Altitude',
                          value: position.altitude,
                          suffix: ' m',
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 32),
                Text(
                  'Store and pickup points',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 12),
                ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: SizedBox(
                    height: 260,
                    child: StoreMapView(
                      points: _storePoints
                          .map(
                            (point) => StoreMapPoint(
                              name: point.name,
                              address: point.address,
                              latitude: point.latitude,
                              longitude: point.longitude,
                            ),
                          )
                          .toList(),
                      userLatitude: _position?.latitude,
                      userLongitude: _position?.longitude,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                for (final point in _storePoints)
                  Card(
                    child: ListTile(
                      leading: const CircleAvatar(
                        child: Icon(Icons.storefront_outlined),
                      ),
                      title: Text(point.name),
                      subtitle: Text(point.address),
                      trailing: _position == null
                          ? const Text('GPS needed')
                          : Text(
                              _formatDistance(
                                Geolocator.distanceBetween(
                                  _position!.latitude,
                                  _position!.longitude,
                                  point.latitude,
                                  point.longitude,
                                ),
                              ),
                            ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSavedPhotoArchive(BuildContext context) {
    if (_isLoadingPhotos) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_photoLoadError case final error?) {
      return Text('Could not load saved photos: $error');
    }
    if (_savedPhotos.isEmpty) {
      return const Text('No photos saved yet.');
    }

    final photosByDate = <DateTime, List<StorePhoto>>{};
    for (final photo in _savedPhotos) {
      final localTime = photo.capturedAt.toLocal();
      final date = DateTime(localTime.year, localTime.month, localTime.day);
      photosByDate.putIfAbsent(date, () => []).add(photo);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Saved photos (${_savedPhotos.length})',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        for (final entry in photosByDate.entries) ...[
          const SizedBox(height: 12),
          Text(
            MaterialLocalizations.of(context).formatFullDate(entry.key),
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          for (final photo in entry.value) ...[
            Card(
              clipBehavior: Clip.antiAlias,
              child: AspectRatio(
                aspectRatio: 3 / 4,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Image.network(
                      photo.signedUrl,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => const Center(
                        child: Icon(Icons.broken_image_outlined, size: 48),
                      ),
                      loadingBuilder: (context, child, progress) {
                        if (progress == null) return child;
                        return const Center(child: CircularProgressIndicator());
                      },
                    ),
                    _PhotoTimestampOverlay(timestamp: photo.capturedAt),
                  ],
                ),
              ),
            ),
          ],
        ],
      ],
    );
  }
}

class _PhotoTimestampOverlay extends StatelessWidget {
  const _PhotoTimestampOverlay({required this.timestamp});

  final DateTime timestamp;

  @override
  Widget build(BuildContext context) {
    final localTime = timestamp.toLocal();
    final localizations = MaterialLocalizations.of(context);
    final label =
        '${localizations.formatFullDate(localTime)} · '
        '${localizations.formatTimeOfDay(TimeOfDay.fromDateTime(localTime))}';

    return Positioned(
      left: 0,
      right: 0,
      bottom: 0,
      child: ColoredBox(
        color: Colors.black54,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }
}

class _StorePoint {
  const _StorePoint({
    required this.name,
    required this.address,
    required this.latitude,
    required this.longitude,
  });

  final String name;
  final String address;
  final double latitude;
  final double longitude;
}

String _formatDistance(double meters) {
  if (meters >= 1000) {
    return '${(meters / 1000).toStringAsFixed(1)} km';
  }
  return '${meters.round()} m';
}

String _imageMimeType(XFile image) {
  final mimeType = image.mimeType;
  if (mimeType != null && mimeType.startsWith('image/')) return mimeType;
  final extension = image.name.split('.').last.toLowerCase();
  return switch (extension) {
    'png' => 'image/png',
    'webp' => 'image/webp',
    _ => 'image/jpeg',
  };
}

class _PositionRow extends StatelessWidget {
  const _PositionRow({
    required this.label,
    required this.value,
    this.suffix = '',
  });

  final String label;
  final double value;
  final String suffix;

  @override
  Widget build(BuildContext context) => ListTile(
    title: Text(label),
    trailing: Text('${value.toStringAsFixed(6)}$suffix'),
  );
}
