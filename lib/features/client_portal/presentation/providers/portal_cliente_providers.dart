import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/data/al_reanudar.dart';
import '../../../../core/data/supabase_client_provider.dart';
import '../../../../core/data/vinculacion_revision.dart';
import '../../../../core/utils/formato.dart';
import '../../data/repositories/supabase_portal_cliente_repository.dart';
import '../../domain/mis_mascotas.dart';
import '../../domain/resultado_vinculacion.dart';

final portalClienteRepositoryProvider =
    Provider<SupabasePortalClienteRepository>((ref) {
      return SupabasePortalClienteRepository(ref.watch(supabaseClientProvider));
    });

/// Mis mascotas del dueño agrupadas por clínica vinculada (DIR-06). Se relee
/// al volver la app a primer plano y cada vez que una vinculación incrementa
/// [vinculacionRevisionProvider]. Sin polling.
final misMascotasProvider = FutureProvider.autoDispose<List<GrupoMisMascotas>>((
  ref,
) {
  AlReanudar.enRef(ref, ref.invalidateSelf);
  ref.watch(vinculacionRevisionProvider);
  return ref.watch(portalClienteRepositoryProvider).misMascotas();
});

/// Clínicas vinculadas A-Z (sin tildes ni mayúsculas), derivadas de
/// [misMascotasProvider] para Cuenta y el formulario de solicitud. Carga y
/// error pasan tal cual.
final clinicasVinculadasProvider =
    Provider.autoDispose<AsyncValue<List<ClinicaVinculada>>>((ref) {
      return ref.watch(misMascotasProvider).whenData((grupos) {
        final clinicas = [for (final g in grupos) g.clinica];
        clinicas.sort(
          (a, b) => normalizarBusqueda(
            a.nombre,
          ).compareTo(normalizarBusqueda(b.nombre)),
        );
        return clinicas;
      });
    });

/// Escrituras del portal del dueño. Guarda el [Ref] y por eso
/// [portalActionsProvider] NO es `autoDispose` (mismo patrón que
/// `CitaActions`). Los `finally` refrescan aunque la acción falle: un
/// intento fallido también puede cambiar el estado en el servidor.
class PortalActions {
  PortalActions(this._ref);

  final Ref _ref;

  /// Vincula por código; siempre incrementa [vinculacionRevisionProvider]
  /// para que Mis mascotas y el directorio se relean.
  Future<ResultadoVinculacion> vincular(String codigo) async {
    try {
      return await _ref.read(portalClienteRepositoryProvider).vincular(codigo);
    } finally {
      _ref.read(vinculacionRevisionProvider.notifier).incrementar();
    }
  }

  /// Envía una solicitud de cita y relee Mis mascotas.
  Future<void> solicitar({
    required String mascotaId,
    required DateTime fecha,
    required String franja,
    String? motivo,
  }) async {
    try {
      await _ref
          .read(portalClienteRepositoryProvider)
          .solicitarCita(
            mascotaId: mascotaId,
            fecha: fecha,
            franja: franja,
            motivo: motivo,
          );
    } finally {
      _ref.invalidate(misMascotasProvider);
    }
  }
}

final portalActionsProvider = Provider<PortalActions>(
  (ref) => PortalActions(ref),
);
