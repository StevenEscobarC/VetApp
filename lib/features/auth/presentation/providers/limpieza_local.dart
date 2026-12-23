import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../appointments/presentation/providers/recordatorios_providers.dart'
    show recordatoriosServiceProvider, sharedPreferencesProvider;
import '../../data/services/cache_app.dart';

final vaciarCacheProvider = Provider<Future<void> Function()>(
  (_) => vaciarCacheApp,
);

/// Preferencias que la app guarda por persona o por clínica. Las del SDK
/// (`sb-...`) las borra su propio cierre de sesión.
bool _esDeLaCuenta(String clave) =>
    clave == 'recordatorio_minutos_antes' ||
    clave == 'permiso_notificaciones_explicado' ||
    clave.startsWith('aviso_directorio_descartado_');

/// Borra de este teléfono lo que dejó una cuenta eliminada: recordatorios
/// programados (llevan nombres de clientes), preferencias, fotos y PDF en
/// caché. Nunca lanza ni se queda esperando: la cuenta ya no existe y nada de
/// esto puede impedir cerrar la sesión.
final limpiezaLocalProvider = Provider<Future<void> Function()>((ref) {
  Future<void> paso(Future<void> Function() accion) async {
    try {
      await accion().timeout(const Duration(seconds: 10));
    } catch (_) {}
  }

  return () async {
    await paso(ref.read(recordatoriosServiceProvider).cancelarTodo);
    await paso(() async {
      final prefs = await ref.read(sharedPreferencesProvider.future);
      for (final clave in prefs.getKeys().where(_esDeLaCuenta).toList()) {
        await prefs.remove(clave);
      }
    });
    await paso(ref.read(vaciarCacheProvider));
    ref.invalidate(sharedPreferencesProvider);
  };
});
