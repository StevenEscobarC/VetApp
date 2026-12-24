import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/data/clock_provider.dart';
import '../../../../core/data/inicio_revision.dart';
import '../../../../core/data/supabase_client_provider.dart';
import '../../../../core/utils/formato.dart';
import '../../../appointments/presentation/providers/citas_providers.dart';
import '../../../patients/presentation/providers/mascotas_providers.dart';
import '../../../offline/domain/registro_pendiente.dart';
import '../../../offline/presentation/providers/offline_providers.dart';
import '../../data/repositories/supabase_consulta_repository.dart';
import '../../domain/consulta_failure.dart';
import '../../domain/entities/consulta.dart';

final consultaRepositoryProvider = Provider<SupabaseConsultaRepository>((ref) {
  return SupabaseConsultaRepository(ref.watch(supabaseClientProvider));
});

/// Historia clínica de una mascota (HIST-02), más reciente primero —
/// consumido por `HistoriaClinicaTimeline`. `autoDispose.family` — solo
/// vive mientras la ficha está montada. Incluye las que solo están en este
/// celular ([Consulta.subida]) y se relee cuando alguna sube.
final consultasProvider = FutureProvider.autoDispose
    .family<List<Consulta>, String>((ref, mascotaId) async {
      final repo = ref.watch(consultaRepositoryProvider);
      ref.watch(
        pendientesProvider.select(
          (p) => _deMascota(
            p.value,
            mascotaId,
          ).map((r) => '${r.id}${r.rechazado}').join(),
        ),
      );
      final delServidor = await repo.porMascota(mascotaId);
      final ids = {for (final c in delServidor) c.id};
      final cola = ref.read(pendientesProvider.notifier);
      final yaSubidos = _deMascota(cola.subidos, mascotaId);
      unawaited(
        cola.olvidarSubidos([
          for (final r in yaSubidos)
            if (ids.contains(r.id)) r.id,
        ]),
      );
      return [
        for (final r in _deMascota(
          ref.read(pendientesProvider).value,
          mascotaId,
        ))
          if (!ids.contains(r.id)) consultaPendiente(r),
        // La lectura salió de una copia anterior a la subida.
        for (final r in yaSubidos)
          if (!ids.contains(r.id))
            consultaPendiente(r, subida: SubidaConsulta.hecha),
        ...delServidor,
      ];
    });

Iterable<RegistroPendiente> _deMascota(
  List<RegistroPendiente>? registros,
  String mascotaId,
) => (registros ?? const []).where(
  (r) => r.rpc == 'registrar_consulta' && r.params['p_mascota_id'] == mascotaId,
);

/// La consulta que espera en la cola, para mostrarla en la historia.
Consulta consultaPendiente(RegistroPendiente r, {SubidaConsulta? subida}) {
  final p = r.params;
  return Consulta(
    id: r.id,
    mascotaId: p['p_mascota_id'] as String,
    veterinarioId: '',
    fecha: r.creado,
    diagnostico: p['p_diagnostico'] as String,
    tratamiento: p['p_tratamiento'] as String,
    anamnesis: p['p_anamnesis'] as String?,
    evolucion: p['p_evolucion'] as String?,
    subida:
        subida ??
        (r.rechazado ? SubidaConsulta.rechazada : SubidaConsulta.pendiente),
    examenFisico: ExamenFisico(
      pesoKg: (p['p_peso_kg'] as num?)?.toDouble(),
      temperaturaC: (p['p_temperatura_c'] as num?)?.toDouble(),
      frecuenciaCardiaca: p['p_frecuencia_cardiaca'] as int?,
      frecuenciaRespiratoria: p['p_frecuencia_respiratoria'] as int?,
      mucosas: p['p_mucosas'] as String?,
    ),
  );
}

/// Registra una consulta nueva (HIST-01) — una sola llamada al
/// repositorio, seguida de la invalidación de todos los providers cuyo
/// dato subyacente cambió. Verbo-frase sin sufijo `UseCase`, por
/// convención (`SignInWithEmail`, etc.).
///
/// Guarda el [Ref] del provider (no `WidgetRef`) para poder invalidar
/// después de que `call` resuelva — de ahí que [registrarConsultaProvider]
/// NO sea `autoDispose`: el `Ref` almacenado debe seguir siendo válido
/// mientras el formulario esté enviando.
class RegistrarConsulta {
  RegistrarConsulta(this._ref);

  final Ref _ref;

  /// Recorta los campos requeridos y convierte cualquier opcional en
  /// blanco a `null` (nunca `''`, D-03) antes de llamar al repositorio
  /// exactamente una vez. Cuando [pesoKg] no es `null`, esa misma llamada
  /// alimenta `mascota_pesos` (D-02) — por eso, y solo en ese caso, también
  /// se invalida `pesosProvider` (Pitfall 3), además de siempre invalidar
  /// `consultasProvider`.
  ///
  /// La escribe en el celular antes de enviarla, con la hora de ahora: ni sin
  /// señal ni si se cierra la app se pierde lo escrito. Sin señal queda en
  /// [pendientesProvider] y devuelve igual su id: quien necesite saber si ya
  /// está en el servidor lo busca en la cola. Si la respuesta se perdió pero la
  /// consulta sí se guardó, el mismo id evita que se repita.
  Future<String> call({
    required String mascotaId,
    required String diagnostico,
    required String tratamiento,
    String? anamnesis,
    String? evolucion,
    double? pesoKg,
    double? temperaturaC,
    int? frecuenciaCardiaca,
    int? frecuenciaRespiratoria,
    String? mucosas,
    String? citaId,
  }) async {
    final nuevoId = const Uuid().v4();
    final ahora = _ref.read(clockProvider)();
    final mascota = _ref.read(mascotaProvider(mascotaId)).value?.nombre;
    final registro = RegistroPendiente(
      id: nuevoId,
      rpc: 'registrar_consulta',
      titulo: mascota == null ? 'Consulta' : 'Consulta de $mascota',
      creado: ahora,
      params: parametrosConsulta(
        mascotaId: mascotaId,
        diagnostico: diagnostico,
        tratamiento: tratamiento,
        anamnesis: anamnesis,
        evolucion: evolucion,
        pesoKg: pesoKg,
        temperaturaC: temperaturaC,
        frecuenciaCardiaca: frecuenciaCardiaca,
        frecuenciaRespiratoria: frecuenciaRespiratoria,
        mucosas: mucosas,
        citaId: citaId,
        id: nuevoId,
        fecha: ahora,
      ),
    );
    final cola = _ref.read(pendientesProvider.notifier);
    final respaldo = await cola.respaldar(registro);
    // Si esto falla, el registro se vuelve a enviar con el mismo id: no pasa
    // nada, y no puede tapar el resultado del servidor.
    Future<void> cerrar(Future<void>? paso) async {
      try {
        await paso;
      } catch (e) {
        debugPrint('Respaldo en el celular: ${e.runtimeType}');
      }
      if (respaldo != null) cola.mostrar(respaldo);
    }

    try {
      final id = await _ref
          .read(consultaRepositoryProvider)
          .registrarConsulta(
            id: nuevoId,
            mascotaId: mascotaId,
            diagnostico: diagnostico.trim(),
            tratamiento: tratamiento.trim(),
            anamnesis: blancoANull(anamnesis),
            evolucion: blancoANull(evolucion),
            pesoKg: pesoKg,
            temperaturaC: temperaturaC,
            frecuenciaCardiaca: frecuenciaCardiaca,
            frecuenciaRespiratoria: frecuenciaRespiratoria,
            mucosas: blancoANull(mucosas),
            citaId: citaId,
          );
      await cerrar(respaldo?.marcarSubido(registro));
      _ref.invalidate(consultasProvider(mascotaId));
      if (pesoKg != null) {
        _ref.invalidate(pesosProvider(mascotaId));
      }
      if (citaId != null) {
        _ref.invalidate(citaProvider(citaId));
        _ref.invalidate(agendaSemanaProvider);
      }
      return id;
    } on ConsultaFailure catch (e) {
      if (!e.sinConexion) {
        await cerrar(respaldo?.quitar(nuevoId));
        rethrow;
      }
      // Tampoco se pudo en el celular: el formulario conserva lo escrito.
      if (respaldo == null) rethrow;
      cola.mostrar(respaldo);
      return nuevoId;
    } finally {
      _ref.read(inicioRevisionProvider.notifier).incrementar();
    }
  }
}

final registrarConsultaProvider = Provider<RegistrarConsulta>(
  (ref) => RegistrarConsulta(ref),
);
