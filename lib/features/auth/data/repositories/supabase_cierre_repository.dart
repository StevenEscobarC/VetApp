import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../inventory/data/repositories/supabase_inventario_repository.dart'
    show esErrorDeRed;
import '../../domain/cierre_cuenta.dart';
import 'supabase_auth_repository.dart' show mensajeErrorAuth;

const _sinSenal = CierreFailure(
  'Sin conexión. Inténtalo de nuevo cuando tengas señal.',
  MotivoCierre.sinConexion,
);

/// Eliminación de la cuenta propia (quick 261222-z9j). El servidor decide
/// todo a partir de la sesión: la app nunca envía un id.
class SupabaseCierreRepository {
  SupabaseCierreRepository(this._client);

  final SupabaseClient _client;

  /// Sin tope, una conexión colgada dejaría la pantalla bloqueada.
  static const _espera = Duration(seconds: 30);

  String? get usuarioId => _client.auth.currentUser?.id;

  Future<ResumenCuenta> resumen() async {
    try {
      return await _leerResumen();
    } on PostgrestException catch (e) {
      if (e.code == '42501') {
        throw const CierreFailure(
          'No encontramos tu cuenta. Cierra sesión y vuelve a entrar.',
        );
      }
      throw const CierreFailure(_errorResumen);
    } catch (e) {
      throw _sinRed(e) ? _sinSenal : const CierreFailure(_errorResumen);
    }
  }

  Future<ResumenCuenta> _leerResumen() async =>
      resumenDesdeJson(await _client.rpc('mi_cuenta_resumen').timeout(_espera));

  /// Comprueba la [password] y elimina la cuenta de la sesión. Si vuelve sin
  /// lanzar, la cuenta ya está eliminada en el servidor.
  Future<ResultadoCierre> eliminar({
    required String password,
    required bool cerrarClinica,
  }) async {
    await _reautenticar(password);
    final Object? respuesta;
    try {
      respuesta = await _client
          .rpc(
            'eliminar_mi_cuenta',
            params: {'p_cerrar_clinica': cerrarClinica},
          )
          .timeout(_espera);
    } on PostgrestException catch (e) {
      final conocido = _errorConocido(e);
      if (conocido != null) throw conocido;
      return comprobar();
    } catch (_) {
      return comprobar();
    }
    if (respuesta case {
      'resultado': final String resultado,
      'clinica_cerrada': final bool clinicaCerrada,
    }) {
      return ResultadoCierre(
        accesoPendiente: resultado != 'eliminada',
        clinicaCerrada: clinicaCerrada,
      );
    }
    return comprobar();
  }

  /// `eliminar_mi_cuenta` exige una contraseña escrita hace menos de 10
  /// minutos, y eso solo lo prueba un ingreso nuevo.
  Future<void> _reautenticar(String password) async {
    try {
      await _client.auth
          .signInWithPassword(
            email: _client.auth.currentUser?.email ?? '',
            password: password,
          )
          .timeout(_espera);
    } on AuthException catch (e) {
      if (_sinRed(e)) throw _sinSenal;
      if (e.code == 'invalid_credentials' ||
          e.message.toLowerCase().contains('invalid login credentials')) {
        throw const CierreFailure(
          'La contraseña no es correcta.',
          MotivoCierre.contrasena,
        );
      }
      throw CierreFailure(mensajeErrorAuth(e));
    } catch (e) {
      throw _sinRed(e)
          ? _sinSenal
          : const CierreFailure(
              'No pudimos comprobar tu contraseña. Intenta de nuevo.',
            );
    }
  }

  /// Traduce los errores en los que la base sí respondió y deshizo todo;
  /// `null` si la respuesta no permite saber qué pasó.
  CierreFailure? _errorConocido(PostgrestException e) {
    final codigo = e.code ?? '';
    return switch (codigo) {
      'CU001' => const CierreFailure(
        'Escribe de nuevo tu contraseña para continuar.',
        MotivoCierre.contrasenaReciente,
      ),
      'CU002' => const CierreFailure(
        'Ahora eres el único administrador. Nombra a otro en Equipo antes de '
        'eliminar tu cuenta.',
        MotivoCierre.adminUnico,
      ),
      'CU003' => const CierreFailure(
        'Ahora eres el único veterinario: eliminar tu cuenta cierra la '
        'clínica. Lee de nuevo qué pasa y confírmalo.',
        MotivoCierre.cierraClinica,
      ),
      // CU004: ya estaba cerrada. 42501: quizá ya no existe. Se comprueban.
      'CU004' || '42501' => null,
      // Un SQLSTATE o un rechazo de PostgREST antes de ejecutar. Los 08xxx y
      // PGRST0xx son fallos de conexión con la base: no dicen si terminó.
      _ when RegExp(r'^(PGRST[12]\d\d|(?!08)[0-9A-Z]{5})$').hasMatch(codigo) =>
        const CierreFailure(
          'No pudimos eliminar tu cuenta. Sigue activa. Intenta de nuevo.',
        ),
      _ => null,
    };
  }

  /// Relee el estado cuando no se sabe si la cuenta alcanzó a eliminarse:
  /// nunca se afirma que falló sin preguntarle al servidor.
  Future<ResultadoCierre> comprobar() async {
    const incierto = CierreFailure(
      'Se perdió la conexión y no sabemos si tu cuenta se eliminó. '
      'Compruébalo cuando tengas señal.',
      MotivoCierre.incierto,
    );
    if (_client.auth.currentSession == null) throw incierto;
    final ResumenCuenta resumen;
    try {
      resumen = await _leerResumen();
    } on PostgrestException catch (e) {
      // Con sesión válida, 42501 es que la cuenta ya no existe.
      if (e.code == '42501') {
        return const ResultadoCierre(accesoPendiente: false);
      }
      throw incierto;
    } catch (_) {
      throw incierto;
    }
    if (resumen.caso == CasoCierre.cerrada) {
      return const ResultadoCierre(accesoPendiente: true);
    }
    throw const CierreFailure(
      'No pudimos confirmar la eliminación. Por ahora tu cuenta sigue activa. '
      'Intenta de nuevo.',
      MotivoCierre.sigueActiva,
    );
  }

  /// Quita el correo, la contraseña y las sesiones de una cuenta ya cerrada.
  /// Es repetible; `false` si no se pudo confirmar.
  Future<bool> quitarAcceso() async {
    try {
      await _client.functions.invoke('borrar-acceso').timeout(_espera);
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Cierra la sesión de este teléfono. Nunca falla: gotrue borra la sesión
  /// guardada antes de avisar al servidor, donde quizá ya no exista.
  Future<void> cerrarSesionLocal() async {
    try {
      await _client.auth
          .signOut(scope: SignOutScope.local)
          .timeout(const Duration(seconds: 10));
    } catch (_) {}
  }
}

bool _sinRed(Object e) =>
    esErrorDeRed(e) ||
    (e is AuthRetryableFetchException && e.statusCode == null);

const _errorResumen =
    'No pudimos cargar los datos de tu cuenta. Intenta de nuevo.';

ResumenCuenta resumenDesdeJson(Object? json) {
  final f = json! as Map<String, dynamic>;
  int n(String clave) => (f[clave] as int?) ?? 0;
  return ResumenCuenta(
    caso: switch (f['caso']) {
      'dueno' => CasoCierre.dueno,
      'colega' => CasoCierre.colega,
      'retirado' => CasoCierre.retirado,
      'cierra_clinica' => CasoCierre.cierraClinica,
      'admin_unico' => CasoCierre.adminUnico,
      'cerrada' => CasoCierre.cerrada,
      _ => throw const FormatException('Caso de cierre desconocido'),
    },
    diasConservacion: (f['dias_conservacion'] as int?) ?? 30,
    clinica: f['clinica'] as String? ?? '',
    pacientes: n('pacientes'),
    colegas: n('colegas'),
    misCitasFuturas: n('mis_citas_futuras'),
    resenas: n('resenas'),
    veterinariasVinculadas: n('veterinarias_vinculadas'),
  );
}
