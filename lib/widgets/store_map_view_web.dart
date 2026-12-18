import 'dart:ui_web' as ui_web;

import 'package:flutter/widgets.dart';
import 'package:web/web.dart' as web;

import 'store_map_point.dart';

bool _storeMapViewFactoryRegistered = false;

class StoreMapView extends StatelessWidget {
  StoreMapView({
    required this.points,
    this.userLatitude,
    this.userLongitude,
    super.key,
  }) : viewType = 'ironfuel-store-map-${points.first.latitude}-${points.first.longitude}';

  final List<StoreMapPoint> points;
  final double? userLatitude;
  final double? userLongitude;
  final String viewType;

  @override
  Widget build(BuildContext context) {
    if (!_storeMapViewFactoryRegistered) {
      ui_web.platformViewRegistry.registerViewFactory(viewType, (viewId) {
        final iframe = web.HTMLIFrameElement()
          ..style.border = '0'
          ..style.width = '100%'
          ..style.height = '100%'
          ..allowFullscreen = true
          ..src =
              'https://www.openstreetmap.org/export/embed.html'
              '?bbox=76.84%2C43.13%2C77.10%2C43.29'
              '&layer=mapnik'
              '&marker=${points.first.latitude}%2C${points.first.longitude}';
        return iframe;
      });
      _storeMapViewFactoryRegistered = true;
    }

    return HtmlElementView(viewType: viewType);
  }
}
