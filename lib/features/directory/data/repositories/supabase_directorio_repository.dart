import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/utils/formato.dart';
import '../../../inventory/data/repositories/supabase_inventario_repository.dart'
    show esErrorDeRed;
import '../../domain/clinica_directorio.dart';
import '../../domain/directorio_failure.dart';
import '../../domain/resena.dart';

/// Lectura sin señal: no se perdió nada, así que no se habla de cambios.
/// Constante propia de la feature (las features no importan home/).
const String kMensajeSinConexionLectura =
    'Sin conexión. Inténtalo de nuevo cuando tengas señal.';

const String kErrorDirectorio = 'No pudimos cargar las veterinarias.';
const String kErrorDetalle = 'No pudimos cargar esta veterinaria.';
const String kErrorResenas = 'No pudimos cargar las reseñas.';
const String kErrorMasResenas = 'No pudimos cargar más reseñas.';
const String kErrorGuardarResena =
    'No pudimos guardar tu reseña. Inténtalo de nuevo.';
const String kSoloDuenosResenan =
    'Solo los dueños de mascotas pueden dejar reseñas.';
const String kErrorBorrarResena =
    'No pudimos eliminar tu reseña. Inténtalo de nuevo.';

/// Acceso concreto a Supabase para el directorio de veterinarias y sus
/// reseñas. Las lecturas son RPC `security definer` que deciden qué
/// clínicas y campos son visibles; el cliente no filtra ni promedia nada
/// (REV-05). El autor de una reseña lo pone el servidor (`auth.uid()`).
class SupabaseDirectorioRepository {
  SupabaseDirectorioRepository(this._client);

  final SupabaseClient _client;

  /// Clínicas visibles en el orden del servidor (calificación desc, nombre).
  Future<List<ClinicaDirectorio>> directorio() => _run(() async {
    final filas = _filas(await _client.rpc('directorio_clinicas'));
    return [for (final f in filas) ClinicaDirectorio.desdeFila(f)];
  }, kErrorDirectorio);

  /// Detalle de la clínica [id]; `null` si está oculta o no existe.
  Future<DetalleClinica?> detalle(String id) => _run(() async {
    final r = await _client.rpc('directorio_clinica', params: {'p_id': id});
    if (r == null) return null;
    return DetalleClinica.desdeJson(Map<String, dynamic>.from(r as Map));
  }, kErrorDetalle);

  /// Página de reseñas de [clinicaId] más antiguas que el cursor
  /// ([antes], [antesId]); sin cursor, la primera página.
  Future<List<Resena>> resenas(
    String clinicaId, {
    DateTime? antes,
    String? antesId,
    int limite = 20,
  }) => _run(() async {
    final filas = _filas(
      await _client.rpc(
        'resenas_clinica',
        params: {
          'p_clinica': clinicaId,
          'p_antes': antes?.toUtc().toIso8601String(),
          'p_antes_id': antesId,
          'p_limite': limite,
        },
      ),
    );
    return [for (final f in filas) Resena.desdeFila(f)];
  }, kErrorResenas);

  /// Crea o reemplaza la reseña propia en [clinicaId]. Un comentario en
  /// blanco viaja como `null`.
  Future<void> guardarResena({
    required String clinicaId,
    required int estrellas,
    String? comentario,
  }) => _run(() async {
    await _client.rpc(
      'guardar_resena',
      params: {
        'p_clinica_id': clinicaId,
        'p_estrellas': estrellas,
        'p_comentario': blancoANull(comentario),
      },
    );
  }, kErrorGuardarResena);

  /// Borra la reseña propia en [clinicaId]. La RLS limita el DELETE al
  /// autor y hay una sola reseña propia por clínica, así que basta filtrar
  /// por clínica.
  Future<void> borrarResena(String clinicaId) => _run(() async {
    final filas = await _client
        .from('resenas')
        .delete()
        .eq('clinica_id', clinicaId)
        .select('id');
    // La RLS oculta filas ajenas; 0 filas no es éxito.
    if ((filas as List).isEmpty) {
      throw const DirectorioFailure(kErrorBorrarResena);
    }
  }, kErrorBorrarResena);

  Future<T> _run<T>(Future<T> Function() op, String generico) async {
    try {
      return await op();
    } on DirectorioFailure {
      rethrow;
    } on PostgrestException catch (e) {
      throw DirectorioFailure(
        e.code == '42501' && generico == kErrorGuardarResena
            ? kSoloDuenosResenan
            : generico,
      );
    } catch (e) {
      if (esErrorDeRed(e)) {
        throw const DirectorioFailure(
          kMensajeSinConexionLectura,
          sinConexion: true,
        );
      }
      throw DirectorioFailure(generico);
    }
  }

  List<Map<String, dynamic>> _filas(Object? r) => [
    for (final f in (r as List? ?? const []))
      Map<String, dynamic>.from(f as Map),
  ];
}
