import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/colores_tema.dart';
import '../../../../core/widgets/buttons/app_button.dart';
import '../../domain/mis_mascotas.dart';
import 'cita_cliente_fila.dart';
import 'mascota_cliente_card.dart';

/// Un bloque de "Mis mascotas" (UI-SPEC §8.2): la clínica vinculada, las
/// mascotas que el veterinario registró a nombre del dueño y sus próximas
/// citas o solicitudes. "Ver veterinaria" y "Agendar cita" aparecen si la
/// clínica recibe solicitudes, aunque esté fuera del directorio y aunque ya
/// haya citas próximas.
class GrupoClinica extends StatelessWidget {
  const GrupoClinica({super.key, required this.grupo, required this.hoy});

  final GrupoMisMascotas grupo;

  /// Día de Bogotá de hoy, para los encabezados de las citas.
  final DateTime hoy;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final clinica = grupo.clinica;
    // Orden del servidor: primero las vivas y después canceladas, rechazadas y
    // vencidas (WR-04, 09-24). Reordenar por fecha subiría una vencida de
    // ayer por encima de la próxima cita.
    final citas = grupo.citas;
    final secundario = ColoresTema.textoSecundario(context);
    final tenue = ColoresTema.textoTenue(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Semantics(
                header: true,
                child: Text(
                  clinica.nombre,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.headlineSmall,
                ),
              ),
            ),
            if (clinica.aceptaSolicitudes)
              AppButton(
                label: 'Ver veterinaria',
                variant: AppButtonVariant.text,
                expand: false,
                onPressed: () => context.push('/cliente/clinica/${clinica.id}'),
                contenido: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('Ver veterinaria'),
                    ExcludeSemantics(
                      child: Icon(Icons.chevron_right, size: 20),
                    ),
                  ],
                ),
              ),
          ],
        ),
        if (clinica.ciudad.trim().isNotEmpty) ...[
          const SizedBox(height: AppSpacing.xs),
          Text(
            clinica.ciudad,
            style: textTheme.labelLarge?.copyWith(color: tenue),
          ),
        ],
        const SizedBox(height: AppSpacing.sm),
        if (grupo.mascotas.isEmpty)
          Text(
            'Tu veterinario aún no ha registrado mascotas a tu nombre.',
            style: textTheme.bodyLarge?.copyWith(color: secundario),
          )
        else
          for (var i = 0; i < grupo.mascotas.length; i++) ...[
            if (i > 0) const SizedBox(height: AppSpacing.sm),
            MascotaClienteCard(mascota: grupo.mascotas[i]),
          ],
        const SizedBox(height: AppSpacing.md),
        Semantics(
          header: true,
          child: Text(
            'Próximas citas',
            style: textTheme.labelLarge?.copyWith(color: tenue),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        if (citas.isEmpty)
          Text(
            'No tienes citas próximas en esta veterinaria.',
            style: textTheme.bodyLarge?.copyWith(color: secundario),
          )
        else
          for (var i = 0; i < citas.length; i++) ...[
            if (i > 0) const SizedBox(height: AppSpacing.sm),
            CitaClienteFila(cita: citas[i], hoy: hoy),
          ],
        if (clinica.aceptaSolicitudes)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: AppButton(
              label: 'Agendar cita',
              variant: AppButtonVariant.text,
              icon: Icons.event_outlined,
              expand: false,
              onPressed: () =>
                  context.push('/cliente/clinica/${clinica.id}/solicitar'),
            ),
          ),
      ],
    );
  }
}
