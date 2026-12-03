import 'dart:async';

import 'package:flutter_riverpod/misc.dart';
import 'package:vetapp/features/client_portal/data/repositories/supabase_portal_cliente_repository.dart';
import 'package:vetapp/features/client_portal/domain/mis_mascotas.dart';
import 'package:vetapp/features/client_portal/domain/resultado_vinculacion.dart';
import 'package:vetapp/features/client_portal/presentation/providers/portal_cliente_providers.dart';

/// Overrides para cualquier test que lea los providers del portal: el
/// repositorio queda en memoria y nunca llega a `Supabase.instance`.
List<Override> portalOverrides({FakePortalClienteRepository? repo}) => [
  portalClienteRepositoryProvider.overrideWithValue(
    repo ?? FakePortalClienteRepository(),
  ),
];

/// Una solicitud de cita registrada por [FakePortalClienteRepository].
typedef SolicitudRegistrada = ({
  String mascotaId,
  DateTime fecha,
  String franja,
  String? motivo,
});

/// Reemplazo en memoria de [SupabasePortalClienteRepository]: devuelve
/// [grupos] y [resultadoVinculacion]; lanza [error] (lecturas),
/// [errorVincular] o [errorSolicitar] si están asignados. Registra cada
/// llamada en [llamadas], los códigos en [codigos] y las solicitudes en
/// [solicitudes]. Si [bloqueo] está asignado, toda llamada espera a que se
/// complete (fija el estado de carga en tests de widget).
class FakePortalClienteRepository implements SupabasePortalClienteRepository {
  FakePortalClienteRepository({
    List<GrupoMisMascotas>? grupos,
    this.resultadoVinculacion = const ResultadoVinculacion(
      clinicaId: 'k1',
      clinicaNombre: 'Clínica Sol',
      mascotas: 1,
    ),
    this.errorVincular,
    this.errorSolicitar,
    this.error,
    this.bloqueo,
  }) : grupos = grupos ?? [];

  List<GrupoMisMascotas> grupos;
  ResultadoVinculacion resultadoVinculacion;
  Object? errorVincular;
  Object? errorSolicitar;
  Object? error;
  Completer<void>? bloqueo;

  final llamadas = <String>[];
  final codigos = <String>[];
  final solicitudes = <SolicitudRegistrada>[];

  Future<void> _esperar() async {
    final b = bloqueo;
    if (b != null) await b.future;
  }

  @override
  Future<List<GrupoMisMascotas>> misMascotas() async {
    llamadas.add('misMascotas');
    await _esperar();
    final e = error;
    if (e != null) throw e;
    return grupos;
  }

  @override
  Future<ResultadoVinculacion> vincular(String codigo) async {
    llamadas.add('vincular');
    codigos.add(codigo);
    await _esperar();
    final e = errorVincular;
    if (e != null) throw e;
    return resultadoVinculacion;
  }

  @override
  Future<String> solicitarCita({
    required String mascotaId,
    required DateTime fecha,
    required String franja,
    String? motivo,
  }) async {
    llamadas.add('solicitarCita');
    solicitudes.add((
      mascotaId: mascotaId,
      fecha: fecha,
      franja: franja,
      motivo: motivo,
    ));
    await _esperar();
    final e = errorSolicitar;
    if (e != null) throw e;
    return 'solicitud-${solicitudes.length}';
  }
}
