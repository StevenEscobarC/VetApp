import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/colores_tema.dart';
import '../../../../core/utils/formato_hora.dart';
import '../../../../core/utils/lanzador_externo.dart';
import '../../../../core/utils/telefono_co.dart';
import '../../../../core/utils/zona_bogota.dart';
import '../../../../core/widgets/buttons/app_button.dart';
import '../../../../core/widgets/cards/app_card.dart';
import '../../../plan/presentation/limite_plan_gate.dart';
import '../../../plan/presentation/providers/plan_providers.dart';
import '../../../plan/presentation/widgets/control_escritura.dart';
import '../../domain/entities/solicitud_cita.dart';
import 'aceptar_solicitud_sheet.dart';
import 'rechazar_solicitud_sheet.dart';

/// Escala de texto a partir de la cual los botones se apilan (UI-SPEC
/// §Accessibility).
const double _escalaApilar = 1.3;

/// Una solicitud de cita en la lista del veterinario (UI-SPEC §10.2). Muestra
/// la franja preferida, nunca la hora marcador del servidor; el día ya va en
/// el separador. Aceptar y Rechazar van con candado en solo lectura (D-15);
/// llamar al dueño nunca se bloquea.
class SolicitudCard extends ConsumerWidget {
  const SolicitudCard({super.key, required this.solicitud});

  final SolicitudCita solicitud;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context).textTheme;
    final s = solicitud;
    final puede = ref.watch(puedeEscribirProvider);
    final llamada = enlaceLlamada(s.clienteTelefono);
    final motivo = s.motivo.trim();
    final recibida = aBogota(s.recibidaEn);
    final secundario = ColoresTema.textoSecundario(context);

    Future<void> conEscritura(
      Future<void> Function(BuildContext, {required SolicitudCita solicitud})
      abrir,
    ) async {
      if (!await asegurarEscritura(
        context,
        ref,
        plan: ref.read(miPlanProvider).value,
      )) {
        return;
      }
      if (!context.mounted) return;
      await abrir(context, solicitud: s);
    }

    void rechazar() => conEscritura(showRechazarSolicitudSheet);
    void aceptar() => conEscritura(showAceptarSolicitudSheet);

    final botonRechazar = ControlEscritura(
      puedeEscribir: puede,
      label: 'Rechazar',
      onTap: rechazar,
      child: AppButton(
        label: 'Rechazar',
        variant: AppButtonVariant.outline,
        icon: puede ? null : Icons.lock_outline,
        onPressed: rechazar,
      ),
    );
    final botonAceptar = ControlEscritura(
      puedeEscribir: puede,
      label: 'Aceptar',
      onTap: aceptar,
      child: AppButton(
        label: 'Aceptar',
        icon: iconoEscritura(puede, Icons.event_outlined),
        onPressed: aceptar,
      ),
    );
    final apilar = MediaQuery.textScalerOf(context).scale(1) > _escalaApilar;

    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  '${s.nombresMascotas} · ${s.clienteNombre}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: t.bodyLarge?.copyWith(fontWeight: FontWeight.w600),
                ),
              ),
              if (llamada != null)
                IconButton(
                  icon: const Icon(Icons.call_outlined),
                  tooltip: 'Llamar a ${s.clienteNombre}',
                  constraints: const BoxConstraints(
                    minWidth: AppSpacing.touchTarget,
                    minHeight: AppSpacing.touchTarget,
                  ),
                  onPressed: () =>
                      ref.read(lanzadorExternoProvider).abrir(llamada),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Prefiere: ${s.franja.etiqueta}',
            style: t.labelLarge?.copyWith(color: secundario),
          ),
          if (motivo.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(
              'Motivo: $motivo',
              maxLines: 4,
              overflow: TextOverflow.ellipsis,
              style: t.bodyLarge?.copyWith(color: secundario),
            ),
          ],
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Recibida el ${fechaLarga(diaBogota(s.recibidaEn))}, '
            '${hora12(recibida)}',
            style: t.labelLarge?.copyWith(
              color: ColoresTema.textoTenue(context),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          if (apilar) ...[
            botonAceptar,
            const SizedBox(height: AppSpacing.sm),
            botonRechazar,
          ] else
            Row(
              children: [
                Expanded(child: botonRechazar),
                const SizedBox(width: AppSpacing.sm),
                Expanded(child: botonAceptar),
              ],
            ),
        ],
      ),
    );
  }
}
