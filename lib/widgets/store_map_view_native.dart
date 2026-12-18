import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import 'store_map_point.dart';

class StoreMapView extends StatelessWidget {
  const StoreMapView({
    required this.points,
    this.userLatitude,
    this.userLongitude,
    super.key,
  });

  final List<StoreMapPoint> points;
  final double? userLatitude;
  final double? userLongitude;

  @override
  Widget build(BuildContext context) {
    final markers = points
        .map(
          (point) => Marker(
            markerId: MarkerId(point.name),
            position: LatLng(point.latitude, point.longitude),
            infoWindow: InfoWindow(
              title: point.name,
              snippet: point.address,
            ),
          ),
        )
        .toSet();

    return GoogleMap(
      initialCameraPosition: const CameraPosition(
        target: LatLng(43.238949, 76.889709),
        zoom: 11,
      ),
      markers: markers,
      myLocationEnabled: userLatitude != null && userLongitude != null,
      myLocationButtonEnabled: false,
    );
  }
}
