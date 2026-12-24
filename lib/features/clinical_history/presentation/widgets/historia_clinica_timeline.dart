import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/colores_tema.dart';
import '../../../../core/utils/formato.dart';
import '../../../../core/widgets/buttons/app_button.dart';
import '../../../../core/widgets/cards/app_card.dart';
import '../../../../core/widgets/status/vet_avatar.dart';
import '../../../billing/presentation/cobros_rutas.dart';
import '../../../billing/presentation/widgets/cobrar_boton.dart';
import '../../../patients/presentation/providers/mascotas_providers.dart';
import '../../../team/presentation/providers/team_providers.dart';
import '../../domain/autor_consulta.dart';
import '../../domain/entities/consulta.dart';
import '../../domain/formato_consulta.dart';
import '../providers/consultas_providers.dart';
import 'formula_boton.dart';

/// Línea de tiempo de historia clínica (HIST-02) en la ficha del paciente:
/// más reciente primero, ordenada de forma defensiva por [Consulta.fecha]
/// — nunca se confía en el orden que entrega la fuente de datos (mismo
/// criterio que `_HistorialPeso`). Cada tarjeta se expande en el mismo
/// lugar (sin navegación, sin pantalla nueva) al registro completo.
/// Append-only por construcción (HIST-04): ninguna tarjeta ofrece editar
/// ni borrar — una corrección siempre aparece como una consulta nueva
/// arriba de esta misma lista.
class HistoriaClinicaTimeline extends ConsumerWidget {
  const HistoriaClinicaTimeline({super.key, required this.mascotaId});

  final String mascotaId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final consultasAsync = ref.watch(consultasProvider(mascotaId));
    final textTheme = Theme.of(context).textTheme;
    final multiVet = ref.watch(esClinicaMultiVetProvider);
    final idsActivos = ref
        .watch(teamProvider)
        .whenOrNull(
          data: (m) => m.where((x) => x.activo).map((x) => x.id).toSet(),
        );
    final indices = ref.watch(indicesColorVetProvider);
    // Dueño de la mascota: sin él no se ofrece cobrar (D-05).
    final duenoId = ref.watch(mascotaProvider(mascotaId)).value?.duenoId;

    return consultasAsync.when(
      data: (consultas) {
        if (consultas.isEmpty) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Aún no hay consultas registradas',
                style: textTheme.bodyLarge,
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                'Usa “Nueva consulta” para agregar la primera.',
                style: textTheme.bodyMedium?.copyWith(
                  color: ColoresTema.textoSecundario(context),
                ),
              ),
            ],
          );
        }

        final ordenadas = List<Consulta>.of(consultas)
          ..sort((a, b) => b.fecha.compareTo(a.fecha));

        return Column(
          children: [
            for (var i = 0; i < ordenadas.length; i++) ...[
              if (i > 0) const SizedBox(height: AppSpacing.sm),
              _ConsultaCard(
                consulta: ordenadas[i],
                mostrarAutor:
                    ordenadas[i].veterinarioNombre != null &&
                    debeMostrarAutor(
                      ordenadas[i],
                      multiVet: multiVet,
                      idsActivos: idsActivos,
                    ),
                retirado: autorRetirado(ordenadas[i], idsActivos),
                indiceColor: indices[ordenadas[i].veterinarioId] ?? 0,
                duenoId: duenoId,
              ),
            ],
          ],
        );
      },
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (_, _) => const Text(
        'No pudimos cargar la historia clínica. Intenta de nuevo.',
      ),
    );
  }
}

/// Tarjeta de una consulta: colapsada muestra solo fecha + diagnóstico;
/// tocarla en cualquier parte (toda la tarjeta es el área tocable, per
/// `AppCard.onTap`) la expande en el mismo lugar al registro completo.
/// Estado puramente local (`_expandida`) — sin `IconButton`, sin ícono de
/// editar/borrar, sin gesto de long-press ni swipe (HIST-04). Expandida
/// ofrece solo navegar a cobrar (D-05): nunca modifica la consulta.
class _ConsultaCard extends StatefulWidget {
  const _ConsultaCard({
    required this.consulta,
    required this.mostrarAutor,
    required this.retirado,
    required this.indiceColor,
    this.duenoId,
  });

  final Consulta consulta;
  final bool mostrarAutor;
  final bool retirado;
  final int indiceColor;

  /// Cliente dueño de la mascota; `null` mientras carga o si falla.
  final String? duenoId;

  @override
  State<_ConsultaCard> createState() => _ConsultaCardState();
}

class _ConsultaCardState extends State<_ConsultaCard> {
  bool _expandida = false;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final consulta = widget.consulta;

    return AppCard(
      onTap: () => setState(() => _expandida = !_expandida),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                formatearFecha(consulta.fecha),
                style: textTheme.bodyMedium?.copyWith(
                  color: ColoresTema.textoSecundario(context),
                ),
              ),
              const Spacer(),
              Icon(
                _expandida
                    ? Icons.keyboard_arrow_up
                    : Icons.keyboard_arrow_down,
                color: ColoresTema.textoTenue(context),
              ),
            ],
          ),
          Text(
            consulta.diagnostico,
            style: textTheme.bodyLarge,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          if (consulta.subida != SubidaConsulta.hecha) ...[
            const SizedBox(height: AppSpacing.xs),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  consulta.subida == SubidaConsulta.rechazada
                      ? Icons.error_outline
                      : Icons.cloud_upload_outlined,
                  size: 16,
                  color: ColoresTema.iconoAviso(context),
                ),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: Text(
                    consulta.subida == SubidaConsulta.rechazada
                        ? 'No se pudo subir. Revísala en Más, Trabajo sin '
                              'conexión.'
                        : 'Solo en este celular. Se sube con la app abierta y con '
                              'señal.',
                    style: textTheme.labelLarge?.copyWith(
                      color: ColoresTema.textoAviso(context),
                    ),
                  ),
                ),
              ],
            ),
          ],
          if (_expandida) ..._detalle(textTheme, consulta),
          if (widget.mostrarAutor) ...[
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: [
                VetAvatar(
                  nombre: consulta.veterinarioNombre!,
                  indice: widget.indiceColor,
                  size: 24,
                  retirado: widget.retirado,
                ),
                const SizedBox(width: AppSpacing.xs),
                Flexible(
                  child: Text.rich(
                    TextSpan(
                      text: 'Atendió: Dr(a). ${consulta.veterinarioNombre}',
                      children: [
                        if (widget.retirado)
                          TextSpan(
                            text: ' (retirado)',
                            style: TextStyle(
                              color: ColoresTema.textoTenue(context),
                            ),
                          ),
                      ],
                    ),
                    style: textTheme.labelLarge?.copyWith(
                      color: ColoresTema.textoSecundario(context),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  /// Orden fijo (UI-SPEC "Consulta timeline entry"): Anamnesis, Examen
  /// físico, Diagnóstico (repetido en full), Tratamiento, Evolución. Nunca
  /// una línea vacía — "Sin registrar" cubre cualquier campo opcional sin
  /// llenar.
  List<Widget> _detalle(TextTheme textTheme, Consulta consulta) {
    final examen = consulta.examenFisico;

    return [
      const SizedBox(height: AppSpacing.sm),
      Text('Anamnesis', style: textTheme.labelLarge),
      const SizedBox(height: AppSpacing.xs),
      Text(
        consulta.anamnesis ?? 'Sin registrar',
        style: textTheme.bodyLarge?.copyWith(
          color: consulta.anamnesis == null
              ? ColoresTema.textoTenue(context)
              : null,
        ),
      ),
      const SizedBox(height: AppSpacing.sm),
      if (examen.estaVacio)
        Text('Examen físico: Sin registrar', style: textTheme.bodyLarge)
      else ...[
        Text('Examen físico', style: textTheme.labelLarge),
        const SizedBox(height: AppSpacing.xs),
        for (final linea in lineasExamenFisico(examen))
          Text(linea, style: textTheme.bodyLarge),
      ],
      const SizedBox(height: AppSpacing.sm),
      Text('Diagnóstico', style: textTheme.labelLarge),
      const SizedBox(height: AppSpacing.xs),
      Text(consulta.diagnostico, style: textTheme.bodyLarge),
      const SizedBox(height: AppSpacing.sm),
      Text('Tratamiento', style: textTheme.labelLarge),
      const SizedBox(height: AppSpacing.xs),
      Text(consulta.tratamiento, style: textTheme.bodyLarge),
      const SizedBox(height: AppSpacing.sm),
      Text('Evolución', style: textTheme.labelLarge),
      const SizedBox(height: AppSpacing.xs),
      Text(
        consulta.evolucion ?? 'Sin registrar',
        style: textTheme.bodyLarge?.copyWith(
          color: consulta.evolucion == null
              ? ColoresTema.textoTenue(context)
              : null,
        ),
      ),
      FormulaBoton(consulta: consulta),
      if (widget.duenoId case final duenoId?
          when consulta.subida == SubidaConsulta.hecha) ...[
        const SizedBox(height: AppSpacing.sm),
        CobroVinculadoFila(
          consultaId: consulta.id,
          siNoHay: Align(
            alignment: Alignment.centerLeft,
            child: CobrarBoton(
              ruta: rutaNuevoCobro(
                clienteId: duenoId,
                mascotaId: consulta.mascotaId,
                consultaId: consulta.id,
              ),
              variant: AppButtonVariant.text,
            ),
          ),
        ),
      ],
    ];
  }
}
