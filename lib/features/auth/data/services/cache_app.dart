import 'package:flutter/painting.dart';
// Transitiva de cached_network_image, que no expone cómo vaciar su caché.
// ignore: depend_on_referenced_packages
import 'package:flutter_cache_manager/flutter_cache_manager.dart';

import 'cache_archivos_stub.dart' if (dart.library.io) 'cache_archivos_io.dart';

/// Borra las fotos descargadas y las copias temporales (PDF compartidos,
/// fotos tomadas) que quedan en la caché de la app.
Future<void> vaciarCacheApp() async {
  PaintingBinding.instance.imageCache
    ..clear()
    ..clearLiveImages();
  await DefaultCacheManager().emptyCache();
  await borrarTemporales();
}
