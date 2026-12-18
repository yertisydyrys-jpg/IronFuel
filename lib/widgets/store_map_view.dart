export 'store_map_point.dart';
export 'store_map_view_stub.dart'
    if (dart.library.html) 'store_map_view_web.dart'
    if (dart.library.io) 'store_map_view_native.dart';
