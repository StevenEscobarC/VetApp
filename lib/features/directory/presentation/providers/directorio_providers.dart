import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/data/al_reanudar.dart';
import '../../../../core/data/supabase_client_provider.dart';
import '../../../../core/data/vinculacion_revision.dart';
import '../../data/repositories/supabase_directorio_repository.dart';
import '../../domain/clinica_directorio.dart';
import '../../domain/directorio_failure.dart';
import '../../domain/moderacion_resenas.dart';
import '../../domain/resena.dart';

/// Tamaño de página de las reseñas (UI-SPEC: "Ver todas" pagina de a 20).
const int kResenasPorPagina = 20;

final directorioRepositoryProvider = Provider<SupabaseDirectorioRepository>((
  ref,
) {
  return SupabaseDirectorioRepository(ref.watch(supabaseClientProvider));
});

/// Lista del directorio en el orden del servidor (D-03). El filtro de
/// búsqueda y ciudad se aplica en la pantalla; se relee al volver la app a
/// primer plano.
final directorioProvider = FutureProvider.autoDispose<List<ClinicaDirectorio>>((
  ref,
) {
  AlReanudar.enRef(ref, ref.invalidateSelf);
  return ref.watch(directorioRepositoryProvider).directorio();
});

/// Detalle de una clínica; `null` si está oculta o no existe. Además del
/// regreso a primer plano, escucha [vinculacionRevisionProvider] para
/// reflejar una vinculación hecha desde el portal del cliente.
final clinicaDetalleProvider = FutureProvider.autoDispose
    .family<DetalleClinica?, String>((ref, id) {
      AlReanudar.enRef(ref, ref.invalidateSelf);
      ref.watch(vinculacionRevisionProvider);
      return ref.watch(directorioRepositoryProvider).detalle(id);
    });

/// Hasta 3 reseñas recientes de otros dueños para el detalle de [clinicaId].
/// Va aparte del detalle porque el bloque de reseñas falla solo (UI-SPEC
/// §3.4): si esta lectura cae, el encabezado, el contacto y "Agendar cita"
/// siguen en pantalla. Pide 4 para que queden 3 tras quitar la mía, que ya
/// se muestra en "Tu reseña".
final resenasRecientesProvider = FutureProvider.autoDispose
    .family<List<Resena>, String>((ref, clinicaId) async {
      AlReanudar.enRef(ref, ref.invalidateSelf);
      final pagina = await ref
          .watch(directorioRepositoryProvider)
          .resenas(clinicaId, limite: 4);
      return pagina.where((r) => !r.esMia).take(3).toList();
    });

/// Autores que bloqueó la cuenta (dueño o veterinario).
final autoresBloqueadosProvider =
    FutureProvider.autoDispose<List<AutorBloqueado>>((ref) {
      AlReanudar.enRef(ref, ref.invalidateSelf);
      return ref.watch(directorioRepositoryProvider).autoresBloqueados();
    });

/// Reseñas ya cargadas de una clínica y el estado de "cargar más". Un fallo
/// al pedir otra página vive en [errorMas] y no borra lo ya mostrado.
class ResenasPaginadas {
  const ResenasPaginadas({
    this.items = const [],
    this.hayMas = false,
    this.cargandoMas = false,
    this.errorMas,
  });

  final List<Resena> items;
  final bool hayMas;
  final bool cargandoMas;
  final String? errorMas;
}

final resenasClinicaProvider = AsyncNotifierProvider.autoDispose
    .family<ResenasClinicaNotifier, ResenasPaginadas, String>(
      ResenasClinicaNotifier.new,
    );

/// Lista paginada de reseñas de [clinicaId]. El cursor es (updated_at, id)
/// del último elemento, es decir [Resena.actualizadaEn] y [Resena.id]: las
/// mismas columnas del ORDER BY de `resenas_clinica`. Usar la fecha de
/// creación saltaría reseñas cuando la del borde fue editada.
class ResenasClinicaNotifier extends AsyncNotifier<ResenasPaginadas> {
  ResenasClinicaNotifier(this.clinicaId);

  final String clinicaId;

  @override
  Future<ResenasPaginadas> build() async {
    AlReanudar.enRef(ref, ref.invalidateSelf);
    final pagina = await ref
        .watch(directorioRepositoryProvider)
        .resenas(clinicaId, limite: kResenasPorPagina);
    return ResenasPaginadas(
      items: pagina,
      hayMas: pagina.length >= kResenasPorPagina,
    );
  }

  /// Pide la página siguiente; no hace nada si no hay más, si ya hay una
  /// carga en curso o si la primera página no ha llegado.
  Future<void> cargarMas() async {
    final actual = state.value;
    if (actual == null || !actual.hayMas || actual.cargandoMas) return;
    state = AsyncData(
      ResenasPaginadas(
        items: actual.items,
        hayMas: actual.hayMas,
        cargandoMas: true,
      ),
    );
    final ultima = actual.items.isEmpty ? null : actual.items.last;
    try {
      final pagina = await ref
          .read(directorioRepositoryProvider)
          .resenas(
            clinicaId,
            antes: ultima?.actualizadaEn,
            antesId: ultima?.id,
            limite: kResenasPorPagina,
          );
      if (!ref.mounted) return;
      state = AsyncData(
        ResenasPaginadas(
          items: [...actual.items, ...pagina],
          hayMas: pagina.length >= kResenasPorPagina,
        ),
      );
    } catch (e) {
      if (!ref.mounted) return;
      state = AsyncData(
        ResenasPaginadas(
          items: actual.items,
          hayMas: actual.hayMas,
          errorMas: e is DirectorioFailure && e.sinConexion
              ? e.message
              : kErrorMasResenas,
        ),
      );
    }
  }
}

/// Escrituras de reseñas. Guarda el [Ref] (no `WidgetRef`) y por eso
/// [resenaActionsProvider] NO es `autoDispose` (mismo patrón que
/// `CitaActions`). Tras escribir, el detalle, las reseñas (lista completa y
/// recientes del detalle) y el directorio se releen para que el promedio
/// mostrado sea siempre el del servidor (REV-05), también si la escritura
/// falló.
class ResenaActions {
  ResenaActions(this._ref);

  final Ref _ref;

  Future<void> guardar({
    required String clinicaId,
    required int estrellas,
    String? comentario,
  }) async {
    try {
      await _ref
          .read(directorioRepositoryProvider)
          .guardarResena(
            clinicaId: clinicaId,
            estrellas: estrellas,
            comentario: comentario,
          );
    } finally {
      _invalidar(clinicaId);
    }
  }

  Future<void> borrar(String clinicaId) async {
    try {
      await _ref.read(directorioRepositoryProvider).borrarResena(clinicaId);
    } finally {
      _invalidar(clinicaId);
    }
  }

  /// Reporta una reseña; `true` si ya estaba reportada. No cambia ninguna
  /// lista: solo se releen si el servidor la rechazó (quizá ya no existe).
  Future<bool> reportar({
    required String resenaId,
    required MotivoReporte motivo,
    String? detalle,
  }) async {
    try {
      return await _ref
          .read(directorioRepositoryProvider)
          .reportarResena(resenaId: resenaId, motivo: motivo, detalle: detalle);
    } on DirectorioFailure catch (e) {
      if (!e.sinConexion) _invalidarListas();
      rethrow;
    }
  }

  Future<void> bloquear(String resenaId) =>
      _bloqueos((repo) => repo.bloquearAutor(resenaId));

  Future<void> desbloquear(String bloqueoId) =>
      _bloqueos((repo) => repo.desbloquearAutor(bloqueoId));

  /// Un bloqueo afecta las reseñas de esa persona en todas las clínicas. Sin
  /// señal no se relee nada: cambiaría lo visible por un error.
  Future<void> _bloqueos(
    Future<void> Function(SupabaseDirectorioRepository repo) op,
  ) async {
    try {
      await op(_ref.read(directorioRepositoryProvider));
    } on DirectorioFailure catch (e) {
      if (!e.sinConexion) _invalidarListas();
      rethrow;
    }
    _invalidarListas();
  }

  void _invalidarListas() {
    _ref.invalidate(clinicaDetalleProvider);
    _ref.invalidate(resenasClinicaProvider);
    _ref.invalidate(resenasRecientesProvider);
    _ref.invalidate(autoresBloqueadosProvider);
  }

  void _invalidar(String clinicaId) {
    _ref.invalidate(clinicaDetalleProvider(clinicaId));
    _ref.invalidate(resenasClinicaProvider(clinicaId));
    _ref.invalidate(resenasRecientesProvider(clinicaId));
    _ref.invalidate(directorioProvider);
  }
}

final resenaActionsProvider = Provider<ResenaActions>(
  (ref) => ResenaActions(ref),
);
