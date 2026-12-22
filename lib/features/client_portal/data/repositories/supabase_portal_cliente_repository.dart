import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/utils/formato.dart';
import '../../../../core/utils/zona_bogota.dart';
import '../../../inventory/data/repositories/supabase_inventario_repository.dart'
    show esErrorDeRed;
import '../../domain/mis_mascotas.dart';
import '../../domain/portal_failure.dart';
import '../../domain/resultado_vinculacion.dart';
import '../../domain/vinculacion_failure.dart';

/// Sin señal (D-07 / Fase 8 D-14, texto exacto).
const String kMensajeSinConexionLectura =
    'Sin conexión. Inténtalo de nuevo cuando tengas señal.';

const String kErrorMisMascotas = 'No pudimos cargar tus mascotas.';

/// UI-SPEC §7.2: nunca distingue vencido, usado o inexistente (T-09-02).
const String kCodigoInvalido =
    'Código no válido o vencido. Pídele a tu veterinario uno nuevo.';

const String kLimiteIntentos =
    'Superaste el límite de 5 intentos. Inténtalo de nuevo en una hora.';

/// Límite global de intentos de vinculación, sumando todas las cuentas
/// (09-23, WR-05). Es un límite, nunca "código inválido" (T-09-02).
const String kVinculacionSaturada =
    'Hay demasiados intentos de vinculación en este momento. Inténtalo de '
    'nuevo en una hora.';

const String kErrorVincular =
    'No pudimos vincular tu cuenta. Inténtalo de nuevo.';

const String kMascotaNoVinculada =
    'Esta mascota ya no está vinculada a tu cuenta en esta clínica.';

const String kTopeSolicitudes =
    'Ya tienes 3 solicitudes pendientes en esta veterinaria. Espera a que te '
    'respondan.';

const String kClinicaSinSolicitudes =
    'Esta veterinaria no está recibiendo solicitudes.';

const String kErrorSolicitar =
    'No pudimos enviar la solicitud. Inténtalo de nuevo.';

/// Frases de `solicitar_cita` (09-03) -> texto de UI-SPEC §6. La más
/// específica va primero; cualquier otra cae en [kErrorSolicitar].
const List<(String, String)> _frasesSolicitud = [
  ('Esa mascota no está vinculada a tu cuenta.', kMascotaNoVinculada),
  ('Ya tienes 3 solicitudes pendientes en esta veterinaria.', kTopeSolicitudes),
  ('Esta veterinaria no está recibiendo solicitudes.', kClinicaSinSolicitudes),
];

/// Acceso concreto a Supabase para el portal del dueño (DIR-05, DIR-06).
/// Solo RPCs definer: la identidad sale de la sesión y nunca se manda un id
/// de cliente, clínica o dueño. Una llamada por acción, sin reintentos
/// (T-09-02).
class SupabasePortalClienteRepository {
  SupabasePortalClienteRepository(this._client);

  final SupabaseClient _client;

  /// Clínicas vinculadas con sus mascotas y citas, en el orden del servidor.
  Future<List<GrupoMisMascotas>> misMascotas() async {
    try {
      final r = await _client.rpc('mis_mascotas');
      return [
        for (final g in (r as List? ?? const []))
          GrupoMisMascotas.desdeJson(Map<String, dynamic>.from(g as Map)),
      ];
    } on PostgrestException {
      throw const PortalFailure(kErrorMisMascotas);
    } catch (e) {
      if (esErrorDeRed(e)) {
        throw const PortalFailure(
          kMensajeSinConexionLectura,
          sinConexion: true,
        );
      }
      throw const PortalFailure(kErrorMisMascotas);
    }
  }

  /// Vincula la cuenta con el código de 6 dígitos. El servidor responde
  /// `{ok: false, motivo}` en vez de lanzar (D-10); aquí se convierte en
  /// [VinculacionFailure]. Un motivo desconocido usa la copia de inválido.
  Future<ResultadoVinculacion> vincular(String codigo) async {
    final Map<String, dynamic> r;
    try {
      r = Map<String, dynamic>.from(
        await _client.rpc('vincular_cliente', params: {'p_codigo': codigo})
            as Map,
      );
    } on PostgrestException {
      throw const VinculacionFailure(
        kErrorVincular,
        tipo: TipoVinculacion.otro,
      );
    } catch (e) {
      if (esErrorDeRed(e)) {
        throw const VinculacionFailure(
          kMensajeSinConexionLectura,
          tipo: TipoVinculacion.sinConexion,
        );
      }
      throw const VinculacionFailure(
        kErrorVincular,
        tipo: TipoVinculacion.otro,
      );
    }
    if (r['ok'] != true) {
      throw switch (r['motivo']) {
        'bloqueado' => const VinculacionFailure(
          kLimiteIntentos,
          tipo: TipoVinculacion.limite,
        ),
        'saturado' => const VinculacionFailure(
          kVinculacionSaturada,
          tipo: TipoVinculacion.limite,
        ),
        'invalido' => const VinculacionFailure(
          kCodigoInvalido,
          tipo: TipoVinculacion.invalido,
        ),
        // Motivo desconocido = desfase de contrato, nunca "código no válido".
        _ => const VinculacionFailure(
          kErrorVincular,
          tipo: TipoVinculacion.otro,
        ),
      };
    }
    final clinica = Map<String, dynamic>.from(r['clinica'] as Map);
    return ResultadoVinculacion(
      clinicaId: clinica['id'] as String,
      clinicaNombre: (clinica['nombre'] as String?) ?? '',
      mascotas: (r['mascotas'] as num?)?.toInt() ?? 0,
    );
  }

  /// Pide una cita. [fecha] se envía como el día de Bogotá `yyyy-mm-dd`; el
  /// servidor arma el marcador 09:00/14:00 según [franja] (D-08, Pitfall
  /// 10). [motivo] en blanco viaja como `null`. Devuelve el id de la cita.
  Future<String> solicitarCita({
    required String mascotaId,
    required DateTime fecha,
    required String franja,
    String? motivo,
  }) async {
    try {
      final r = await _client.rpc(
        'solicitar_cita',
        params: {
          'p_mascota_id': mascotaId,
          'p_fecha': _diaIso(diaBogota(fecha)),
          'p_franja': franja,
          'p_motivo': blancoANull(motivo),
        },
      );
      return r as String;
    } on PostgrestException catch (e) {
      for (final (frase, copia) in _frasesSolicitud) {
        if (e.message.contains(frase)) throw PortalFailure(copia);
      }
      throw const PortalFailure(kErrorSolicitar);
    } catch (e) {
      if (esErrorDeRed(e)) {
        throw const PortalFailure(
          kMensajeSinConexionLectura,
          sinConexion: true,
        );
      }
      throw const PortalFailure(kErrorSolicitar);
    }
  }

  String _diaIso(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';
}
