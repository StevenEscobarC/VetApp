import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/data/error_de_red.dart';
import '../../clinical_history/data/repositories/supabase_consulta_repository.dart';
import '../domain/registro_pendiente.dart';

sealed class ResultadoEnvio {
  const ResultadoEnvio();
}

/// El servidor lo tiene.
class Subido extends ResultadoEnvio {
  const Subido();
}

/// No es culpa del registro (sin señal, servidor caído, sesión vencida): se
/// queda igual y se reintenta solo.
class Aplazado extends ResultadoEnvio {
  const Aplazado({this.sinServidor = true});

  /// `false`: el servidor sí respondió, así que los demás pueden pasar.
  final bool sinServidor;
}

/// El servidor lo leyó y no lo aceptó: reintentar solo no sirve, decide el
/// veterinario.
class Rechazado extends ResultadoEnvio {
  const Rechazado(this.mensaje, {this.porFecha = false});

  final String mensaje;
  final bool porFecha;
}

/// Sube un registro pendiente.
class EnvioPendientes {
  EnvioPendientes(this._client, {required this.usuarioActual});

  final SupabaseClient _client;
  final String? Function() usuarioActual;

  /// Solo envía con la sesión de [usuarioId], la cuenta que lo registró.
  Future<ResultadoEnvio> enviar(RegistroPendiente r, String usuarioId) async {
    if (usuarioActual() != usuarioId) return const Aplazado();
    final resultado = await _enviar(r);
    // La sesión se cerró a mitad: la petición pudo salir sin ella, y ese
    // rechazo no dice nada del registro.
    if (resultado is Rechazado && usuarioActual() != usuarioId) {
      return const Aplazado();
    }
    return resultado;
  }

  Future<ResultadoEnvio> _enviar(RegistroPendiente r) async {
    try {
      await _client
          .rpc(r.rpc, params: r.params)
          .timeout(const Duration(seconds: 25));
      return const Subido();
    } on PostgrestException catch (e) {
      return resultadoDe(e);
    } on AuthException {
      return const Aplazado();
    } catch (e) {
      if (esErrorDeRed(e)) return const Aplazado();
      debugPrint('Subida sin conexión: ${e.runtimeType}');
      return const Rechazado('No pudimos subirlo. Intenta de nuevo.');
    }
  }
}

/// Ver [esRechazoDelServidor]: lo que no es un rechazo es pasajero.
ResultadoEnvio resultadoDe(PostgrestException e) {
  if (!esRechazoDelServidor(e)) {
    debugPrint('Subida sin conexión: aplazada (${e.code})');
    return const Aplazado(sinServidor: false);
  }
  final porFecha =
      e.code == '23514' && e.message.toLowerCase().contains('fecha');
  return Rechazado(
    porFecha
        ? 'La fecha guardada no es válida: revisa la fecha del celular. Si '
              'reintentas, se sube con la fecha de hoy.'
        : mensajeErrorConsulta(e),
    porFecha: porFecha,
  );
}
