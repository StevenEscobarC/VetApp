import 'dart:async';

import 'package:flutter_riverpod/misc.dart';
import 'package:vetapp/features/directory/data/repositories/supabase_directorio_repository.dart';
import 'package:vetapp/features/directory/domain/clinica_directorio.dart';
import 'package:vetapp/features/directory/domain/resena.dart';
import 'package:vetapp/features/directory/presentation/providers/directorio_providers.dart';

/// Reemplazo en memoria de [SupabaseDirectorioRepository]: devuelve
/// [clinicas], [detalles] y [resenasPorClinica], lanza [error] si está
/// asignado y registra cada llamada en [llamadas]. Si [bloqueo] está
/// asignado, espera a que se complete antes de responder (fija el estado de
/// carga en tests de widget). Las escrituras quedan en [guardadas] y
/// [borradas].
class FakeDirectorioRepository implements SupabaseDirectorioRepository {
  FakeDirectorioRepository({
    List<ClinicaDirectorio>? clinicas,
    Map<String, DetalleClinica>? detalles,
    Map<String, List<Resena>>? resenasPorClinica,
    this.error,
    this.bloqueo,
  }) : clinicas = clinicas ?? [],
       detalles = detalles ?? {},
       resenasPorClinica = resenasPorClinica ?? {};

  List<ClinicaDirectorio> clinicas;
  Map<String, DetalleClinica> detalles;
  Map<String, List<Resena>> resenasPorClinica;
  Object? error;
  Completer<void>? bloqueo;

  /// Fallo solo de [resenas] (el detalle sigue cargando): prueba que el
  /// bloque de reseñas del detalle falla solo. `null` por defecto.
  Object? errorResenas;

  final llamadas = <String>[];

  /// Cada página pedida: clínica, cursor y límite.
  final paginas =
      <({String clinicaId, DateTime? antes, String? antesId, int limite})>[];
  final guardadas = <({String clinicaId, int estrellas, String? comentario})>[];
  final borradas = <String>[];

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
}

/// Overrides para cualquier test que lea los providers del directorio: el
/// repositorio queda en memoria (sin red real).
List<Override> directorioOverrides({FakeDirectorioRepository? repo}) => [
  directorioRepositoryProvider.overrideWithValue(
    repo ?? FakeDirectorioRepository(),
  ),
];
