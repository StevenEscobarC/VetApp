import 'dart:io';

// Transitiva de printing y flutter_cache_manager.
// ignore: depend_on_referenced_packages
import 'package:path_provider/path_provider.dart';

/// Vacía la carpeta de caché de la app: ahí deja `printing` cada PDF
/// compartido (`share/`) e `image_picker` cada foto. Solo en Android, donde
/// esa carpeta es privada de la app; en escritorio es la temporal del sistema.
Future<void> borrarTemporales() async {
  if (!Platform.isAndroid) return;
  await for (final e in (await getTemporaryDirectory()).list()) {
    try {
      await e.delete(recursive: true);
    } catch (_) {
      // Un archivo en uso no impide borrar los demás.
    }
  }
}
