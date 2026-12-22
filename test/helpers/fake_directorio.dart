import 'dart:async';

import 'package:flutter_riverpod/misc.dart';
import 'package:vetapp/features/directory/data/repositories/supabase_directorio_repository.dart';
import 'package:vetapp/features/directory/domain/clinica_directorio.dart';
import 'package:vetapp/features/directory/domain/moderacion_resenas.dart';
import 'package:vetapp/features/directory/domain/resena.dart';
import 'package:vetapp/features/directory/presentation/providers/directorio_providers.dart';

/// Reemplazo en memoria de [SupabaseDirectorioRepository]: devuelve
/// [clinicas], [detalles] y [resenasPorClinica], lanza [error] si está
/// asignado y registra cada llamada en [llamadas]. Si [bloqueo] está
/// asignado, espera a que se complete antes de responder (fija el estado de
/// carga en tests de widget). Las escrituras quedan en [guardadas],
/// [borradas] y [reportadas]; bloquear a un autor quita sus reseñas de
/// [resenasPorClinica], como el servidor.
class FakeDirectorioRepository implements SupabaseDirectorioRepository {
  FakeDirectorioRepository({
    List<ClinicaDirectorio>? clinicas,
    Map<String, DetalleClinica>? detalles,
    Map<String, List<Resena>>? resenasPorClinica,
    List<AutorBloqueado>? bloqueados,
    this.error,
    this.bloqueo,
  }) : clinicas = clinicas ?? [],
       detalles = detalles ?? {},
       resenasPorClinica = resenasPorClinica ?? {},
       bloqueados = bloqueados ?? [];

  List<ClinicaDirectorio> clinicas;
  Map<String, DetalleClinica> detalles;
  Map<String, List<Resena>> resenasPorClinica;
  List<AutorBloqueado> bloqueados;
  Object? error;
  Completer<void>? bloqueo;

  /// Fallo solo de [resenas] (el detalle sigue cargando): prueba que el
  /// bloque de reseñas del detalle falla solo. `null` por defecto.
  Object? errorResenas;

  /// Fallo solo de las escrituras (guardar, reportar, bloquear,
  /// desbloquear): las lecturas siguen respondiendo.
  Object? errorEscritura;

  /// Espera solo de reportar, bloquear y desbloquear.
  Completer<void>? bloqueoModeracion;

  /// Respuesta `ya_reportada` de [reportarResena].
  bool yaReportada = false;

  final llamadas = <String>[];

  /// Cada página pedida: clínica, cursor y límite.
  final paginas =
      <({String clinicaId, DateTime? antes, String? antesId, int limite})>[];
  final guardadas = <({String clinicaId, int estrellas, String? comentario})>[];
  final borradas = <String>[];
  final reportadas =
      <({String resenaId, MotivoReporte motivo, String? detalle})>[];

  Future<void> _esperar() async {
    final b = bloqueo;
    if (b != null) await b.future;
    final e = error;
    if (e != null) throw e;
  }

  @override
  Future<List<ClinicaDirectorio>> directorio() async {
    llamadas.add('directorio');
    await _esperar();
    return List.of(clinicas);
  }

  @override
  Future<DetalleClinica?> detalle(String id) async {
    llamadas.add('detalle:$id');
    await _esperar();
    return detalles[id];
  }

  /// Pagina [resenasPorClinica] por posición: el cursor es el id
  /// [antesId] (las fechas del fake no necesitan ser únicas).
  @override
  Future<List<Resena>> resenas(
    String clinicaId, {
    DateTime? antes,
    String? antesId,
    int limite = 20,
  }) async {
    llamadas.add('resenas:$clinicaId');
    paginas.add((
      clinicaId: clinicaId,
      antes: antes,
      antesId: antesId,
      limite: limite,
    ));
    await _esperar();
    final e = errorResenas;
    if (e != null) throw e;
    final todas = resenasPorClinica[clinicaId] ?? const <Resena>[];
    var desde = 0;
    if (antesId != null) {
      desde = todas.indexWhere((r) => r.id == antesId) + 1;
    }
    return todas.skip(desde).take(limite).toList();
  }

  @override
  Future<void> guardarResena({
    required String clinicaId,
    required int estrellas,
    String? comentario,
  }) async {
    llamadas.add('guardar:$clinicaId');
    await _esperar();
    final e = errorEscritura;
    if (e != null) throw e;
    guardadas.add((
      clinicaId: clinicaId,
      estrellas: estrellas,
      comentario: comentario,
    ));
  }

  @override
  Future<void> borrarResena(String clinicaId) async {
    llamadas.add('borrar:$clinicaId');
    await _esperar();
    borradas.add(clinicaId);
  }

  Future<void> _esperarModeracion() async {
    final b = bloqueoModeracion;
    if (b != null) await b.future;
    final e = errorEscritura;
    if (e != null) throw e;
  }

  @override
  Future<bool> reportarResena({
    required String resenaId,
    required MotivoReporte motivo,
    String? detalle,
  }) async {
    llamadas.add('reportar:$resenaId');
    await _esperarModeracion();
    reportadas.add((resenaId: resenaId, motivo: motivo, detalle: detalle));
    return yaReportada;
  }

  @override
  Future<void> bloquearAutor(String resenaId) async {
    llamadas.add('bloquear:$resenaId');
    await _esperarModeracion();
    final autor = resenasPorClinica.values
        .expand((l) => l)
        .firstWhere((r) => r.id == resenaId)
        .autor;
    for (final e in resenasPorClinica.entries.toList()) {
      resenasPorClinica[e.key] = [
        for (final r in e.value)
          if (r.autor != autor) r,
      ];
    }
    bloqueados = [
      AutorBloqueado(
        id: 'b-$resenaId',
        autor: autor,
        bloqueadoEn: DateTime.utc(2026, 11, 16, 14),
      ),
      ...bloqueados,
    ];
  }

  @override
  Future<List<AutorBloqueado>> autoresBloqueados() async {
    llamadas.add('bloqueados');
    await _esperar();
    return List.of(bloqueados);
  }

  @override
  Future<void> desbloquearAutor(String bloqueoId) async {
    llamadas.add('desbloquear:$bloqueoId');
    await _esperarModeracion();
    bloqueados = [
      for (final b in bloqueados)
        if (b.id != bloqueoId) b,
    ];
  }
}

/// Overrides para cualquier test que lea los providers del directorio: el
/// repositorio queda en memoria (sin red real).
List<Override> directorioOverrides({FakeDirectorioRepository? repo}) => [
  directorioRepositoryProvider.overrideWithValue(
    repo ?? FakeDirectorioRepository(),
  ),
];
