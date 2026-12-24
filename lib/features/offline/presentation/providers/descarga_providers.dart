import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/data/clock_provider.dart';
import '../../../../core/data/supabase_client_provider.dart';
import '../../../../core/utils/zona_bogota.dart';
import '../../../appointments/domain/entities/cita.dart';
import '../../../appointments/presentation/providers/citas_providers.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../../../clients/presentation/providers/clientes_providers.dart';
import '../../../clinic/presentation/providers/clinica_providers.dart';
import '../../../clinical_history/presentation/providers/consultas_providers.dart';
import '../../../patients/domain/entities/mascota.dart';
import '../../../patients/presentation/providers/mascotas_providers.dart';
import '../../../plan/presentation/providers/plan_providers.dart';
import '../../../team/presentation/providers/team_providers.dart';
import '../../../vaccination/presentation/providers/vacuna_providers.dart';
import '../../domain/descarga.dart';
import 'offline_providers.dart';

/// Guarda en el celular lo que hará falta sin señal. No tiene formato propio:
/// repite las mismas lecturas que hacen las pantallas, y `ClienteConCopia`
/// guarda cada respuesta.
///
/// shortcut: una petición por ficha (unas 4 por paciente); si alguna clínica
/// pasa de ~500 pacientes conviene una función del servidor que lo traiga junto.
class Descarga extends AsyncNotifier<EstadoDescarga> {
  static String _clave(String usuarioId) => 'descarga_$usuarioId';

  @override
  Future<EstadoDescarga> build() async {
    final id = await ref.watch(authProfileProvider.selectAsync((p) => p?.id));
    if (id == null) return const EstadoDescarga();
    // Vive junto a la copia: si la copia se borra, esta fecha también.
    final texto = await ref.watch(copiaLocalProvider).leer(_clave(id));
    return EstadoDescarga(
      ultima: texto == null ? null : DateTime.tryParse(texto),
    );
  }

  /// Con [todo], cada paciente y cada cliente; sin él, solo las listas y los
  /// pacientes con cita entre hoy y pasado mañana. `true` si quedó completa.
  Future<bool> descargar({required bool todo}) async {
    final antes = await future;
    final perfil = await ref.read(authProfileProvider.future);
    final clinicaId = perfil?.clinicaId;
    if (perfil == null ||
        !perfil.esVeterinario ||
        !perfil.activo ||
        clinicaId == null ||
        (state.value?.enCurso ?? false)) {
      return false;
    }
    void mostrar(int hechos, int total) {
      if (!ref.mounted || !todo) return;
      state = AsyncData(
        EstadoDescarga(
          enCurso: true,
          hechos: hechos,
          total: total,
          ultima: antes.ultima,
        ),
      );
    }

    bool terminar({DateTime? ultima, String? aviso}) {
      final completa = aviso == null;
      if (!ref.mounted || !todo) return completa;
      state = AsyncData(
        EstadoDescarga(ultima: ultima ?? antes.ultima, aviso: aviso),
      );
      return completa;
    }

    bool seguir() =>
        ref.mounted &&
        !ref.read(conexionProvider).sinSenal &&
        ref.read(authProfileProvider).value?.id == perfil.id;

    mostrar(0, 0);
    final conCopia = ref.read(clienteConCopiaProvider);
    final sinGuardarAntes = conCopia.lecturasSinGuardar;
    final mascotas = ref.read(mascotaRepositoryProvider);
    final clientes = ref.read(clienteRepositoryProvider);
    final consultas = ref.read(consultaRepositoryProvider);
    final vacunas = ref.read(vacunaRepositoryProvider);
    final agenda = ref.read(citaRepositoryProvider);
    final hoy = diaBogota(ref.read(clockProvider)());
    final lunes = lunesDeSemana(hoy);
    Future<List<Cita>> semana(DateTime l) {
      final r = rangoSemanaUtc(l);
      return agenda.entre(r.inicio, r.fin);
    }

    final List<Mascota> todas;
    final List<Cita> citas;
    final Set<String> deCliente;
    try {
      todas = await mascotas.buscar('', clinicaId: clinicaId);
      citas = [
        ...await semana(lunes),
        ...await semana(lunes.add(const Duration(days: 7))),
      ];
      deCliente = {
        for (final c in await clientes.buscar('', clinicaId: clinicaId)) c.id,
      };
    } catch (_) {
      return terminar(aviso: _sinTerminar);
    }

    final limite = hoy.add(const Duration(days: 3));
    final cercanas = [
      for (final c in citas)
        if (!diaBogota(c.fechaHora).isBefore(hoy) &&
            diaBogota(c.fechaHora).isBefore(limite))
          c,
    ];
    final primero = {
      for (final c in cercanas) ...[for (final m in c.mascotas) m.id],
    };
    final fichas = [
      ...primero,
      if (todo)
        for (final m in todas)
          if (!primero.contains(m.id)) m.id,
    ];
    final duenos = todo ? deCliente : {for (final c in cercanas) c.clienteId};

    final tareas = <Future<Object?> Function()>[
      ref.read(planRepositoryProvider).miPlan,
      () => ref.read(teamRepositoryProvider).miembros(clinicaId),
      () => ref.read(clinicaRepositoryProvider).miClinica(clinicaId),
      vacunas.resumenPorMascota,
      vacunas.resumen,
      vacunas.pendientes,
      () => agenda.proximas(desdeUtc: ref.read(clockProvider)().toUtc()),
      vacunas.protocolos,
      for (final e in Especie.values) () => vacunas.protocolos(especie: e.name),
      for (final c in citas) () => agenda.obtener(c.id),
      for (final id in fichas) ...[
        () => mascotas.obtener(id),
        () => consultas.porMascota(id),
        () => mascotas.pesos(id),
        () => vacunas.carne(id),
      ],
      for (final id in duenos) ...[
        () => clientes.obtener(id),
        () => mascotas.porCliente(id),
      ],
    ];
    var hechos = 0;
    mostrar(0, tareas.length);
    final fallidas = await correrTareas(
      tareas,
      seguir: seguir,
      alTerminarUna: () => mostrar(++hechos, tareas.length),
    );
    if (hechos < tareas.length || !seguir()) {
      return terminar(aviso: _sinTerminar);
    }
    final sinGuardar = fallidas + conCopia.lecturasSinGuardar - sinGuardarAntes;
    if (sinGuardar > 0) {
      return terminar(
        aviso:
            'Quedaron datos sin guardar ($sinGuardar). Revisa que el celular '
            'tenga espacio e intenta de nuevo.',
      );
    }
    if (!todo) return true;
    final ahora = ref.read(clockProvider)();
    try {
      await ref
          .read(copiaLocalProvider)
          .guardar(_clave(perfil.id), ahora.toIso8601String());
    } catch (_) {
      return terminar(
        aviso: 'No pudimos guardar en este celular. Revisa si tiene espacio.',
      );
    }
    return terminar(ultima: ahora);
  }

  static const _sinTerminar =
      'Se cortó la señal y la descarga quedó a medias. Lo que alcanzó a '
      'guardarse sí te sirve.';
}

final descargaProvider = AsyncNotifierProvider<Descarga, EstadoDescarga>(
  Descarga.new,
);
