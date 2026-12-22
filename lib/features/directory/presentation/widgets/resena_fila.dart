import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/colores_tema.dart';
import '../../../../core/utils/formato_hora.dart';
import '../../../../core/utils/zona_bogota.dart';
import '../../../../core/widgets/buttons/app_button.dart';
import '../../../../core/widgets/cards/app_card.dart';
import '../../../../core/widgets/status/app_inicial.dart';
import '../../data/repositories/supabase_directorio_repository.dart';
import '../../domain/directorio_failure.dart';
import '../../domain/resena.dart';
import '../providers/directorio_providers.dart';
import 'estrellas_calificacion.dart';
import 'resena_sheet.dart';

/// Una reseña pública (UI-SPEC §3.4): inicial decorativa, autor "Nombre I."
/// del servidor (D-13, nunca email ni id), fecha de la última edición en
/// Bogotá, estrellas y comentario como texto plano. En el detalle el
/// comentario se corta a 4 líneas; con [completa] (lista entera) se muestra
/// todo. Todo es un solo nodo de semántica.
class ResenaFila extends StatelessWidget {
  const ResenaFila({super.key, required this.resena, this.completa = false});

  final Resena resena;
  final bool completa;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final tenue = ColoresTema.textoTenue(context);
    final fecha = fechaLarga(aBogota(resena.actualizadaEn));
    final comentario = resena.comentario;
    final etiqueta = StringBuffer(
      '${resena.autor}, ${resena.estrellas} de 5 estrellas, $fecha',
    );
    if (comentario != null) etiqueta.write('. $comentario');
    if (resena.editada) etiqueta.write(', editada');

    return Semantics(
      container: true,
      label: etiqueta.toString(),
      excludeSemantics: true,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppInicial(texto: resena.autor, size: 40),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Con texto grande la fecha baja a otra línea.
                SizedBox(
                  width: double.infinity,
                  child: Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    spacing: AppSpacing.sm,
                    children: [
                      Text(
                        resena.autor,
                        style: t.labelLarge?.copyWith(
                          color: Theme.of(context).colorScheme.onSurface,
                        ),
                      ),
                      Text(fecha, style: t.labelLarge?.copyWith(color: tenue)),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                EstrellasCalificacion(valor: resena.estrellas.toDouble()),
                if (comentario != null) ...[
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    comentario,
                    style: t.bodyLarge?.copyWith(
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                    maxLines: completa ? null : 4,
                    overflow: completa ? null : TextOverflow.ellipsis,
                  ),
                ],
                if (resena.editada)
                  Text('editada', style: t.bodyMedium?.copyWith(color: tenue)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Tarjeta "Tu reseña" (UI-SPEC §3.4 bloque 1): la reseña propia, con
/// Editar (hoja en modo edición) y Eliminar (diálogo §5.4). Solo se pinta
/// para la reseña que el servidor marcó como mía, así ninguna reseña ajena
/// tiene acciones. Si está oculta no se edita ni se elimina: una nota dice por
/// qué y, con [puedeReemplazar] (era de antes de la primera visita y ya lo
/// atendieron), "Calificar" escribe una nueva.
class MiResenaCard extends ConsumerWidget {
  const MiResenaCard({
    super.key,
    required this.resena,
    required this.clinicaId,
    required this.clinicaNombre,
    this.completa = false,
    this.puedeReemplazar = false,
  });

  final Resena resena;
  final String clinicaId;
  final String clinicaNombre;
  final bool completa;
  final bool puedeReemplazar;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Tu reseña',
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
              color: ColoresTema.textoTenue(context),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          ResenaFila(resena: resena, completa: completa),
          const SizedBox(height: AppSpacing.sm),
          if (resena.oculta) ...[
            Text(
              puedeReemplazar
                  ? 'Ocultamos esta reseña porque la escribiste antes de tu '
                        'primera visita. Ya puedes escribir una nueva para '
                        'reemplazarla.'
                  // El servidor no dice cuál de los dos motivos fue.
                  : 'Solo tú ves esta reseña. La ocultamos porque incumple '
                        'las normas o porque la escribiste antes de tu '
                        'primera visita.',
              style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                color: ColoresTema.textoSecundario(context),
              ),
            ),
            if (puedeReemplazar) ...[
              const SizedBox(height: AppSpacing.sm),
              BotonCalificar(
                clinicaId: clinicaId,
                clinicaNombre: clinicaNombre,
              ),
            ],
          ] else
            Wrap(
              spacing: AppSpacing.sm,
              children: [
                AppButton(
                  label: 'Editar',
                  icon: Icons.edit_outlined,
                  variant: AppButtonVariant.text,
                  expand: false,
                  onPressed: () => showResenaSheet(
                    context,
                    clinicaId: clinicaId,
                    clinicaNombre: clinicaNombre,
                    existente: resena,
                  ),
                ),
                AppButton(
                  label: 'Eliminar',
                  icon: Icons.delete_outline,
                  variant: AppButtonVariant.text,
                  expand: false,
                  onPressed: () => eliminarResenaConConfirmacion(
                    context,
                    ref,
                    clinicaId: clinicaId,
                    clinicaNombre: clinicaNombre,
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

/// "Calificar": abre la hoja para escribir una reseña nueva.
class BotonCalificar extends StatelessWidget {
  const BotonCalificar({
    super.key,
    required this.clinicaId,
    required this.clinicaNombre,
  });

  final String clinicaId;
  final String clinicaNombre;

  @override
  Widget build(BuildContext context) => AppButton(
    label: 'Calificar',
    icon: Icons.rate_review_outlined,
    variant: AppButtonVariant.outline,
    onPressed: () => showResenaSheet(
      context,
      clinicaId: clinicaId,
      clinicaNombre: clinicaNombre,
    ),
  );
}

/// Diálogo "¿Eliminar tu reseña?" (UI-SPEC §5.4) abierto directo desde el
/// detalle o la lista, con la misma copia que la hoja de reseña. Tras
/// borrar, [ResenaActions] relee detalle, reseñas y directorio.
Future<void> eliminarResenaConConfirmacion(
  BuildContext context,
  WidgetRef ref, {
  required String clinicaId,
  required String clinicaNombre,
}) async {
  final messenger = ScaffoldMessenger.of(context);
  final acciones = ref.read(resenaActionsProvider);
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('¿Eliminar tu reseña?'),
      content: Text(
        'Se quitará del directorio y dejará de contar en la calificación '
        'de $clinicaNombre.',
      ),
      actions: [
        AppButton(
          label: 'Cancelar',
          variant: AppButtonVariant.text,
          expand: false,
          onPressed: () => Navigator.of(ctx).pop(false),
        ),
        AppButton(
          label: 'Eliminar',
          variant: AppButtonVariant.destructive,
          expand: false,
          onPressed: () => Navigator.of(ctx).pop(true),
        ),
      ],
    ),
  );
  if (ok != true) return;

  String aviso;
  try {
    await acciones.borrar(clinicaId);
    aviso = 'Reseña eliminada';
  } on DirectorioFailure catch (e) {
    aviso = e.message;
  } catch (_) {
    aviso = kErrorBorrarResena;
  }
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(aviso)));
}
