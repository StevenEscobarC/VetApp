import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../appointments/presentation/providers/recordatorios_providers.dart'
    show recordatoriosServiceProvider, sharedPreferencesProvider;
import '../../../../core/data/supabase_client_provider.dart';
import '../../../offline/data/cola_local.dart';
import '../../data/services/cache_app.dart';

final vaciarCacheProvider = Provider<Future<void> Function()>(
  (_) => vaciarCacheApp,
);

/// Preferencias que la app guarda por persona o por clínica. Las del SDK
/// (`sb-...`) las borra su propio cierre de sesión.
bool _esDeLaCuenta(String clave) =>
    clave == 'recordatorio_minutos_antes' ||
    clave == 'permiso_notificaciones_explicado' ||
    clave.startsWith(ColaLocal.prefijoSubidos) ||
    clave.startsWith('aviso_directorio_descartado_');

/// Registros sin subir de la cuenta eliminada; los de otras cuentas no se tocan.
bool _esPorSubirDe(String clave, String? usuarioId) =>
    usuarioId != null && clave.startsWith('${ColaLocal.prefijo}${usuarioId}_');

/// Borra de este teléfono lo que dejó una cuenta eliminada: recordatorios
/// programados (llevan nombres de clientes), preferencias, lo guardado para
/// trabajar sin conexión, fotos y PDF en caché. Nunca lanza ni se queda
/// esperando: la cuenta ya no existe y nada de esto puede impedir cerrar la
/// sesión.
final limpiezaLocalProvider = Provider<Future<void> Function(String?)>((ref) {
  Future<void> paso(Future<void> Function() accion) async {
    try {
      await accion().timeout(const Duration(seconds: 10));
    } catch (e) {
      debugPrint('Limpieza local: ${e.runtimeType}');
    }
  }

  return (usuarioId) async {
    await paso(ref.read(recordatoriosServiceProvider).cancelarTodo);
    await paso(() async {
      final prefs = await ref.read(sharedPreferencesProvider.future);
      for (final clave
          in prefs
              .getKeys()
              .where((c) => _esDeLaCuenta(c) || _esPorSubirDe(c, usuarioId))
              .toList()) {
        await prefs.remove(clave);
      }
    });
    await paso(ref.read(copiaLocalProvider).borrarTodo);
    await paso(ref.read(vaciarCacheProvider));
    ref.invalidate(sharedPreferencesProvider);
  };
});
