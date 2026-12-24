import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/data/supabase_client_provider.dart';
import '../../data/repositories/supabase_cierre_repository.dart';
import '../../domain/cierre_cuenta.dart';
import 'auth_providers.dart';
import 'limpieza_local.dart';

final cierreRepositoryProvider = Provider<SupabaseCierreRepository>(
  (ref) => SupabaseCierreRepository(ref.watch(sesionClientProvider)),
);

/// Qué pasaría al eliminar la cuenta. Se relee cada vez que se abre la
/// pantalla: el equipo pudo cambiar.
final resumenCuentaProvider = FutureProvider.autoDispose<ResumenCuenta>(
  (ref) => ref.watch(cierreRepositoryProvider).resumen(),
);

enum FaseCierre {
  ninguna,
  enviando,

  /// Se perdió la respuesta: no se sabe si la cuenta se eliminó.
  incierta,

  /// La cuenta está eliminada: el router solo muestra /cuenta-eliminada.
  eliminada,
}

class EstadoCierre {
  const EstadoCierre({
    this.fase = FaseCierre.ninguna,
    this.terminando = false,
    this.accesoPendiente = false,
    this.clinicaCerrada = false,
    this.diasConservacion = 30,
  });

  final FaseCierre fase;

  /// Eliminada, pero aún se quita el acceso y se cierra la sesión.
  final bool terminando;

  /// `borrar-acceso` no respondió: se repite en el próximo ingreso.
  final bool accesoPendiente;
  final bool clinicaCerrada;
  final int diasConservacion;
}

/// Eliminación de la cuenta de principio a fin. Vive fuera de la pantalla
/// para que nada (atrás, reanudar, un cambio de ruta) la deje a medias, y es
/// quien le dice a [AuthProfileNotifier] y al router que hay un cierre.
class CierreCuenta extends Notifier<EstadoCierre> {
  /// Cuenta con un intento cuya respuesta se perdió. Si después su perfil ya
  /// no existe es que el intento sí la eliminó.
  String? _sinConfirmar;

  @override
  EstadoCierre build() => const EstadoCierre();

  bool get enviando => state.fase == FaseCierre.enviando;
  bool get eliminada => state.fase == FaseCierre.eliminada;
  bool sinConfirmar(String usuarioId) => _sinConfirmar == usuarioId;

  /// Elimina la cuenta de la sesión. Lanza [CierreFailure] si no se eliminó
  /// o no se sabe.
  Future<void> eliminar({
    required ResumenCuenta resumen,
    required String password,
  }) => _intentar((repo) async {
    // El intento anterior pudo llegar tarde: entonces la contraseña ya no
    // sirve, y decir "incorrecta" sería falso.
    if (_sinConfirmar != null && _sinConfirmar == repo.usuarioId) {
      try {
        return await repo.comprobar();
      } on CierreFailure catch (e) {
        if (e.motivo != MotivoCierre.sigueActiva) rethrow;
      }
    }
    return repo.eliminar(
      password: password,
      cerrarClinica: resumen.caso == CasoCierre.cierraClinica,
    );
  }, dias: resumen.diasConservacion);

  /// Vuelve a preguntar por un intento que quedó [FaseCierre.incierta].
  Future<void> comprobar() => _intentar((repo) => repo.comprobar());

  Future<void> _intentar(
    Future<ResultadoCierre> Function(SupabaseCierreRepository repo) accion, {
    int dias = 30,
  }) async {
    if (enviando || eliminada) return;
    state = const EstadoCierre(fase: FaseCierre.enviando);
    final repo = ref.read(cierreRepositoryProvider);
    final usuarioId = repo.usuarioId;
    final ResultadoCierre resultado;
    try {
      resultado = await accion(repo);
    } on CierreFailure catch (e) {
      final incierto = e.motivo == MotivoCierre.incierto;
      _sinConfirmar = incierto || e.motivo == MotivoCierre.sigueActiva
          ? usuarioId
          : null;
      state = EstadoCierre(
        fase: incierto ? FaseCierre.incierta : FaseCierre.ninguna,
      );
      // Durante el envío el perfil no se releía.
      ref.invalidate(authProfileProvider);
      rethrow;
    }
    await terminar(resultado, dias: dias);
  }

  /// Cierre de una cuenta que el servidor ya eliminó: avisa, quita el acceso
  /// que falte, cierra la sesión y borra los datos de este teléfono. También
  /// lo llama [AuthProfileNotifier] al entrar con una cuenta cerrada.
  Future<void> terminar(ResultadoCierre resultado, {int dias = 30}) async {
    if (eliminada) return;
    _sinConfirmar = null;
    EstadoCierre aviso({required bool terminando, bool pendiente = false}) =>
        EstadoCierre(
          fase: FaseCierre.eliminada,
          terminando: terminando,
          accesoPendiente: pendiente,
          clinicaCerrada: resultado.clinicaCerrada,
          diasConservacion: dias,
        );
    state = aviso(terminando: true);
    final repo = ref.read(cierreRepositoryProvider);
    final usuarioId = repo.usuarioId;
    // Necesita la sesión, por eso va antes de cerrarla.
    final pendiente = resultado.accesoPendiente && !await repo.quitarAcceso();
    final salida = repo.cerrarSesionLocal();
    await ref.read(limpiezaLocalProvider)(usuarioId);
    await salida;
    ref.invalidate(authProfileProvider);
    state = aviso(terminando: false, pendiente: pendiente);
  }

  /// La persona leyó el aviso: el router sigue al inicio de sesión.
  void entendido() {
    if (eliminada && !state.terminando) state = const EstadoCierre();
  }
}

final cierreCuentaProvider = NotifierProvider<CierreCuenta, EstadoCierre>(
  CierreCuenta.new,
);
