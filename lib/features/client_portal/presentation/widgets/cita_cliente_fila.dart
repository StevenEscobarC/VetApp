import 'package:flutter/material.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/colores_tema.dart';
import '../../../../core/utils/formato_hora.dart';
import '../../../../core/utils/zona_bogota.dart';
import '../../../../core/widgets/cards/app_card.dart';
import '../../../../core/widgets/status/app_status_chip.dart';
import '../../domain/mis_mascotas.dart';

/// Estado visual de una cita o solicitud del dueño. Se mapea aquí, desde el
/// texto crudo de la RPC, y nunca pasa por `EstadoCita` (que no conoce
/// 'solicitada' ni el rechazo). El rechazo gana sobre la vencida.
AppStatus estadoClienteUi(CitaCliente c) {
  if (c.rechazada) return AppStatus.rejected;
  if (c.vencida) return AppStatus.expired;
  return switch (c.estado) {
    'solicitada' => AppStatus.requested,
    'confirmada' => AppStatus.confirmed,
    'cancelada' => AppStatus.cancelled,
    _ => AppStatus.pending,
  };
}

/// Línea de una solicitud sin respuesta cuyo día preferido ya pasó (09-24).
const String kSolicitudVencida =
    'Vencida sin respuesta. Si aún la necesitas, pide otra cita.';

String? _franja(String? f) => switch (f) {
  'manana' => 'Mañana',
  'tarde' => 'Tarde',
  _ => null,
};

/// Fila de una cita o solicitud en "Mis mascotas" (UI-SPEC §8.2). No se
/// puede tocar: el dueño no tiene detalle de cita en v1. Una solicitud
/// pendiente muestra la franja pedida, nunca una hora (la hora es un
/// marcador del servidor); una vez aceptada se muestra la hora real que
/// puso la clínica. Una rechazada conserva la franja y muestra el motivo si
/// la clínica lo dio. Una solicitud vencida (su día pasó sin respuesta)
/// conserva la franja, lleva el chip "Vencida" y la línea
/// [kSolicitudVencida].
class CitaClienteFila extends StatelessWidget {
  const CitaClienteFila({super.key, required this.cita, required this.hoy});

  final CitaCliente cita;

  /// Día de Bogotá de hoy (`diaBogota(clock())`) para "Hoy"/"Mañana".
  final DateTime hoy;

  String get _titulo {
    final mascotas = cita.nombresMascotas.join(', ');
    final motivo = cita.motivo.trim();
    if (motivo.isEmpty) return mascotas;
    if (mascotas.isEmpty) return motivo;
    return '$mascotas · $motivo';
  }

  String get _cuando {
    final dia = encabezadoDia(diaBogota(cita.fechaHora), hoy);
    if (cita.estado == 'solicitada' || cita.rechazada) {
      final franja = _franja(cita.franjaPreferida);
      return franja == null ? dia : '$dia · $franja';
    }
    return '$dia · ${hora12(aBogota(cita.fechaHora))}';
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final secundario = ColoresTema.textoSecundario(context);
    final motivoRechazo = cita.rechazada ? cita.motivoRechazo : null;
    final vencida = cita.vencida && !cita.rechazada;

    return MergeSemantics(
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _titulo,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.bodyLarge?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        _cuando,
                        style: textTheme.labelLarge?.copyWith(
                          color: secundario,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                AppStatusChip(status: estadoClienteUi(cita)),
              ],
            ),
            if (motivoRechazo != null) ...[
              const SizedBox(height: AppSpacing.sm),
              Text(
                'Motivo: $motivoRechazo',
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: textTheme.bodyLarge?.copyWith(color: secundario),
              ),
            ],
            if (vencida) ...[
              const SizedBox(height: AppSpacing.sm),
              Text(
                kSolicitudVencida,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: textTheme.bodyLarge?.copyWith(color: secundario),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
