import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/data/limite_plan_postgrest.dart';
import '../../../../core/errors/limite_plan.dart';
import '../../../../core/utils/formato.dart' show blancoANull;
import '../../../../core/utils/zona_bogota.dart';
import '../../../inventory/data/repositories/supabase_inventario_repository.dart'
    show esErrorDeRed;
import '../../domain/cita_failure.dart';
import '../../domain/entities/cita.dart';
import '../../domain/entities/solicitud_cita.dart';

/// Acceso concreto a Supabase para `citas` (lado lectura). Sin método de
/// borrado: cancelar una cita es un cambio de estado, no un `delete`.
/// Confía solo en RLS para aislar por clínica — no filtra en el cliente.
class SupabaseCitaRepository {
  /// [reloj] fija "ahora" en las pruebas; por defecto es [DateTime.now].
  SupabaseCitaRepository(this._client, {DateTime Function()? reloj})
    : _reloj = reloj ?? DateTime.now;

  final SupabaseClient _client;
  final DateTime Function() _reloj;

  /// Los hints de relación fijan las FKs compuestas (misma clínica) para
  /// que PostgREST no sea ambiguo entre varias relaciones posibles.
  static const _select =
      '*, clientes!citas_cliente_misma_clinica_fkey(nombre, telefono, direccion), '
      'cita_mascotas(mascotas!cita_mascotas_mascota_fkey(id, nombre, especie, foto_path)), '
      'consultas(mascota_id), '
      'veterinario:perfiles!citas_veterinario_perfil_fkey(nombre)';

  /// Columnas de una [SolicitudCita]: mismos hints de FK que [_select].
  static const _selectSolicitud =
      'id, fecha_hora, franja_preferida, motivo, created_at, veterinario_id, '
      'clientes!citas_cliente_misma_clinica_fkey(nombre, telefono), '
      'cita_mascotas(mascotas!cita_mascotas_mascota_fkey(id, nombre, especie))';

  /// Citas con `fecha_hora` en `[inicioUtc, finUtc)`, por hora ascendente.
  /// Las solicitudes se excluyen en SQL y no en Dart: `solicitada` se lee
  /// como pendiente en [citaDesdeFila], y una solicitud no ocupa agenda
  /// (D-08), así que no debe llegar a la agenda semanal, a los avisos de
  /// solape ni a los recordatorios locales.
  Future<List<Cita>> entre(DateTime inicioUtc, DateTime finUtc) async {
    try {
      final rows = await _client
          .from('citas')
          .select(_select)
          // Fase 9: una solicitud no ocupa agenda (D-08).
          .neq('estado', 'solicitada')
          .gte('fecha_hora', inicioUtc.toUtc().toIso8601String())
          .lt('fecha_hora', finUtc.toUtc().toIso8601String())
          .order('fecha_hora');
      return (rows as List)
          .map((row) => citaDesdeFila(row as Map<String, dynamic>))
          .toList();
    } on PostgrestException catch (e) {
      throw CitaFailure(_messageFor(e), limite: limitePlanDe(e));
    } catch (_) {
      throw const CitaFailure('No pudimos cargar la agenda. Intenta de nuevo.');
    }
  }

  /// Las [limite] próximas citas vivas (pendiente o confirmada) desde
  /// [desdeUtc], por hora ascendente (Inicio, D-09). El estado se filtra en
  /// SQL y no en Dart: `solicitada` se lee como pendiente en [citaDesdeFila]
  /// y no debe aparecer como cita agendada. Los errores de red se relanzan
  /// tal cual para que Inicio muestre su texto de "sin conexión".
  Future<List<Cita>> proximas({
    required DateTime desdeUtc,
    int limite = 5,
  }) async {
    try {
      final rows = await _client
          .from('citas')
          .select(_select)
          .inFilter('estado', ['pendiente', 'confirmada'])
          .gte('fecha_hora', desdeUtc.toUtc().toIso8601String())
          // postgrest-dart ordena descendente por defecto: con `limit` eso
          // devolvería las últimas citas, no las próximas.
          .order('fecha_hora', ascending: true)
          .limit(limite);
      return (rows as List)
          .map((row) => citaDesdeFila(row as Map<String, dynamic>))
          // Sin señal la respuesta puede ser la copia de ayer.
          .where((c) => !c.fechaHora.isBefore(desdeUtc))
          .toList();
    } on PostgrestException catch (e) {
      throw CitaFailure(_messageFor(e), limite: limitePlanDe(e));
    } catch (e) {
      if (esErrorDeRed(e)) rethrow;
      throw const CitaFailure('No pudimos cargar las próximas citas.');
    }
  }

  /// Solicitudes de cita pendientes de la clínica (toda la clínica, no solo
  /// las del veterinario), de la más antigua a la más reciente. Solo las de
  /// hoy en adelante: el `fecha_hora` de una solicitud es la hora de
  /// marcador (09:00/14:00 de Bogotá) del día preferido, así que filtrar
  /// desde el inicio de hoy en Bogotá oculta las vencidas (el tope del
  /// servidor también las ignora tras 09-23). Los errores de red se relanzan
  /// tal cual, como en [proximas].
  Future<List<SolicitudCita>> solicitudes() async {
    final hoy = diaBogota(_reloj());
    final desde = deBogota(hoy.year, hoy.month, hoy.day);
    try {
      final rows = await _client
          .from('citas')
          .select(_selectSolicitud)
          .eq('estado', 'solicitada')
          .gte('fecha_hora', desde.toIso8601String())
          // postgrest-dart ordena descendente por defecto.
          .order('created_at', ascending: true);
      return (rows as List)
          .map((row) => SolicitudCita.desdeFila(row as Map<String, dynamic>))
          .toList();
    } on PostgrestException catch (e) {
      throw CitaFailure(_messageFor(e), limite: limitePlanDe(e));
    } catch (e) {
      if (esErrorDeRed(e)) rethrow;
      throw const CitaFailure('No pudimos cargar las solicitudes.');
    }
  }

  /// Acepta una solicitud: la vuelve cita (pendiente o, con [confirmar],
  /// confirmada) con la hora, el veterinario y la duración elegidos. El
  /// servidor asignó un veterinario de marcador, así que siempre se reescribe.
  Future<void> aceptarSolicitud({
    required String id,
    required DateTime fechaHoraUtc,
    required String veterinarioId,
    required bool confirmar,
    required int duracionMin,
  }) => _actualizarSolicitud(id, {
    'estado': confirmar
        ? EstadoCita.confirmada.valor
        : EstadoCita.pendiente.valor,
    'fecha_hora': fechaHoraUtc.toUtc().toIso8601String(),
    'veterinario_id': veterinarioId,
    'duracion_min': duracionMin,
  }, generico: 'No pudimos aceptar la solicitud. Inténtalo de nuevo.');

  /// Rechaza una solicitud con un [motivo] opcional (en blanco -> null).
  Future<void> rechazarSolicitud(String id, {String? motivo}) =>
      _actualizarSolicitud(id, {
        'estado': EstadoCita.cancelada.valor,
        'motivo_rechazo': blancoANull(motivo),
      }, generico: 'No pudimos rechazar la solicitud. Inténtalo de nuevo.');

  /// Como [_actualizarFila], con el guard `estado = solicitada`: si otro
  /// colega ya la atendió (o RLS la oculta) el update toca 0 filas y se
  /// lanza [CitaFailure.yaAtendida] para que la hoja se cierre y refresque.
  /// Los errores de red se relanzan tal cual para que la hoja muestre su
  /// texto de "sin conexión" en vez del genérico.
  Future<void> _actualizarSolicitud(
    String id,
    Map<String, dynamic> valores, {
    required String generico,
  }) async {
    try {
      final filas = await _client
          .from('citas')
          .update(valores)
          .eq('id', id)
          .eq('estado', 'solicitada')
          .select('id');
      if ((filas as List).isEmpty) {
        throw const CitaFailure(
          'Esta solicitud ya fue atendida.',
          yaAtendida: true,
        );
      }
    } on CitaFailure {
      rethrow;
    } on PostgrestException catch (e) {
      throw CitaFailure(_messageFor(e, estado: true), limite: limitePlanDe(e));
    } catch (e) {
      if (esErrorDeRed(e)) rethrow;
      throw CitaFailure(generico);
    }
  }

  /// Una cita por [id]; lanza [CitaFailure] si ya no existe.
  Future<Cita> obtener(String id) async {
    try {
      final row = await _client
          .from('citas')
          .select(_select)
          .eq('id', id)
          .single();
      return citaDesdeFila(row);
    } on PostgrestException catch (e) {
      throw CitaFailure(_messageFor(e), limite: limitePlanDe(e));
    } catch (_) {
      throw const CitaFailure('No pudimos cargar la cita. Intenta de nuevo.');
    }
  }

  /// Crea una cita para [clienteId] con una o varias mascotas vía el RPC
  /// `crear_cita` (valida dueño/clínica en el servidor). Devuelve el id.
  /// `notas` y `direccion` se envían como '' (no null): las columnas son
  /// `not null default ''`.
  Future<String> crear({
    required String clienteId,
    required List<String> mascotaIds,
    required DateTime fechaHora,
    required int duracionMin,
    required ModalidadCita modalidad,
    required String direccion,
    required String motivo,
    required String notas,
    String? veterinarioId,
  }) async {
    try {
      final id = await _client.rpc(
        'crear_cita',
        params: {
          'p_cliente_id': clienteId,
          'p_mascota_ids': mascotaIds,
          'p_fecha_hora': fechaHora.toUtc().toIso8601String(),
          'p_duracion_min': duracionMin,
          'p_modalidad': modalidad.valor,
          'p_direccion': modalidad == ModalidadCita.domicilio
              ? direccion.trim()
              : '',
          'p_motivo': motivo.trim(),
          'p_notas': notas.trim(),
          'p_veterinario_id': veterinarioId,
        },
      );
      return id as String;
    } on PostgrestException catch (e) {
      throw CitaFailure(_messageFor(e), limite: limitePlanDe(e));
    } catch (_) {
      throw const CitaFailure('No pudimos guardar la cita. Intenta de nuevo.');
    }
  }

  /// Edita una cita pendiente/confirmada vía el RPC `actualizar_cita` (el
  /// servidor valida estado, dueño y mascotas con consulta ligada).
  Future<void> actualizar({
    required String citaId,
    required List<String> mascotaIds,
    required DateTime fechaHora,
    required int duracionMin,
    required ModalidadCita modalidad,
    required String direccion,
    required String motivo,
    required String notas,
    String? veterinarioId,
  }) async {
    try {
      await _client.rpc(
        'actualizar_cita',
        params: {
          'p_cita_id': citaId,
          'p_mascota_ids': mascotaIds,
          'p_fecha_hora': fechaHora.toUtc().toIso8601String(),
          'p_duracion_min': duracionMin,
          'p_modalidad': modalidad.valor,
          'p_direccion': modalidad == ModalidadCita.domicilio
              ? direccion.trim()
              : '',
          'p_motivo': motivo.trim(),
          'p_notas': notas.trim(),
          'p_veterinario_id': veterinarioId,
        },
      );
    } on PostgrestException catch (e) {
      throw CitaFailure(_messageFor(e), limite: limitePlanDe(e));
    } catch (_) {
      throw const CitaFailure('No pudimos guardar la cita. Intenta de nuevo.');
    }
  }

  /// Cambia el estado. `.select('id')` evita el falso éxito: RLS oculta en
  /// silencio las filas ajenas y un update de 0 filas no lanza error.
  Future<void> cambiarEstado(String citaId, EstadoCita estado) =>
      _actualizarFila(citaId, {'estado': estado.valor});

  /// Reasigna una cita abierta a otro miembro activo (el trigger del servidor
  /// valida estado y pertenencia a la clínica).
  Future<void> reasignar(String citaId, String veterinarioId) =>
      _actualizarFila(citaId, {'veterinario_id': veterinarioId});

  /// Marca (o con `null` deshace) el recordatorio enviado por WhatsApp.
  Future<void> marcarRecordatorioEnviado(String citaId, DateTime? enviadoAt) =>
      _actualizarFila(citaId, {
        'recordatorio_enviado_at': enviadoAt?.toUtc().toIso8601String(),
      });

  Future<void> _actualizarFila(
    String citaId,
    Map<String, dynamic> valores,
  ) async {
    try {
      final filas = await _client
          .from('citas')
          .update(valores)
          .eq('id', citaId)
          .select('id');
      if ((filas as List).isEmpty) {
        throw const CitaFailure('Esta cita ya no existe.');
      }
    } on CitaFailure {
      rethrow;
    } on PostgrestException catch (e) {
      throw CitaFailure(_messageFor(e, estado: true), limite: limitePlanDe(e));
    } catch (_) {
      throw const CitaFailure(
        'No pudimos cambiar el estado. Intenta de nuevo.',
      );
    }
  }

  String _messageFor(PostgrestException e, {bool estado = false}) =>
      mensajeErrorCita(e, estado: estado);
}

/// Fila de `citas` (con embeds) a [Cita]. Top-level para poder probarla.
Cita citaDesdeFila(Map<String, dynamic> row) {
  final cliente = row['clientes'] as Map<String, dynamic>?;
  final veterinario = row['veterinario'] as Map<String, dynamic>?;
  final mascotas = ((row['cita_mascotas'] as List?) ?? const [])
      .map((e) => (e as Map<String, dynamic>)['mascotas'])
      .whereType<Map<String, dynamic>>()
      .map(
        (m) => MascotaDeCita(
          id: m['id'] as String,
          nombre: m['nombre'] as String,
          especie: m['especie'] as String,
          fotoPath: m['foto_path'] as String?,
        ),
      )
      .toList();
  final conConsulta = ((row['consultas'] as List?) ?? const [])
      .map((e) => (e as Map<String, dynamic>)['mascota_id'])
      .whereType<String>()
      .toSet();

  return Cita(
    id: row['id'] as String,
    clinicaId: row['clinica_id'] as String,
    clienteId: row['cliente_id'] as String,
    veterinarioId: row['veterinario_id'] as String,
    veterinarioNombre: veterinario?['nombre'] as String?,
    fechaHora: DateTime.parse(row['fecha_hora'] as String).toUtc(),
    duracionMin: (row['duracion_min'] as num).toInt(),
    modalidad: ModalidadCita.desdeValor(row['modalidad'] as String),
    direccion: row['direccion'] as String?,
    motivo: row['motivo'] as String,
    notas: row['notas'] as String?,
    estado: EstadoCita.desdeValor(row['estado'] as String),
    recordatorioEnviadoAt: row['recordatorio_enviado_at'] == null
        ? null
        : DateTime.parse(row['recordatorio_enviado_at'] as String).toUtc(),
    clienteNombre: (cliente?['nombre'] as String?) ?? '',
    clienteTelefono: cliente?['telefono'] as String?,
    clienteDireccion: cliente?['direccion'] as String?,
    mascotas: mascotas,
    mascotasConConsulta: conConsulta,
  );
}

/// Traducciones centralizadas de `PostgrestException.code` a mensajes en
/// español — agregar nuevos códigos aquí, nunca inline en un call site.
/// Los mensajes de `check_violation` se distinguen por frase completa y del
/// más específico al más general: "ya tiene consulta" también contiene
/// "mascota", así que debe evaluarse antes que "al menos una mascota". Los
/// guardias del trigger de `citas` (transición de estado, columnas fijas) van
/// primero porque pueden llegar desde cualquier escritura.
@visibleForTesting
String mensajeErrorCita(PostgrestException e, {bool estado = false}) {
  switch (limitePlanDe(e)) {
    case LimitePlan.soloLectura:
      return 'Tu cuenta está en solo lectura. Pide al administrador que '
          'active el plan.';
    case LimitePlan.pacientes:
    case LimitePlan.miembros:
    case LimitePlan.funcion:
      return 'Esta acción no está incluida en tu plan.';
    case null:
      break;
  }
  switch (e.code) {
    case 'PGRST116':
      return 'Esta cita ya no existe.';
    case '42501':
      return 'No tienes permiso para gestionar citas.';
    case '23503':
      if (e.message.toLowerCase().contains('ese veterinario ya no está')) {
        return 'Ese veterinario ya no está en tu clínica.';
      }
      return 'El cliente o la mascota no existe en tu clínica.';
    case '23514':
      final m = e.message.toLowerCase();
      // Guardias de solicitudes (Fase 9): frases completas del trigger.
      if (m.contains('la solicitud original no se puede modificar')) {
        return 'Esta solicitud no se puede modificar.';
      }
      if (m.contains('el motivo de rechazo solo se registra')) {
        return 'El motivo solo se registra al rechazar una solicitud.';
      }
      if (m.contains('solo se pueden reasignar')) {
        return 'Solo se pueden reasignar citas pendientes o confirmadas.';
      }
      if (m.contains('estado no permitido')) {
        return 'Esta cita ya no puede cambiar a ese estado.';
      }
      if (m.contains('no se puede cambiar el cliente')) {
        return 'No se puede cambiar el cliente de una cita.';
      }
      if (m.contains('fallecida')) {
        return 'Esta mascota está marcada como fallecida.';
      }
      if (m.contains('domicilio')) {
        return 'Escribe la dirección para la visita a domicilio.';
      }
      if (m.contains('ya tiene consulta')) {
        return 'No puedes quitar una mascota que ya tiene consulta '
            'registrada en esta cita.';
      }
      if (m.contains('al menos una mascota')) {
        return 'Elige al menos una mascota.';
      }
      if (m.contains('editar')) {
        return 'Solo se pueden editar citas pendientes o confirmadas.';
      }
      return 'Revisa los datos de la cita.';
    case '23505':
      return 'Ya registraste una consulta para esta mascota en esta cita.';
    default:
      return estado
          ? 'No pudimos cambiar el estado. Intenta de nuevo.'
          : 'No pudimos guardar la cita. Intenta de nuevo.';
  }
}
