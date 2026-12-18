import 'package:flutter/widgets.dart';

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
  Widget build(BuildContext context) => const SizedBox.shrink();
}
