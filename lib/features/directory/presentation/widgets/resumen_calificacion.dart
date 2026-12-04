import 'package:flutter/material.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/colores_tema.dart';
import '../../../../core/utils/formato.dart';
import '../../../../core/widgets/cards/app_card.dart';
import 'estrellas_calificacion.dart';

/// Resumen de la calificación de una clínica (UI-SPEC §3.2): el promedio que
/// devuelve el servidor (nunca se recalcula aquí, REV-05), las estrellas y
/// el conteo. Con [calificacion] `null` invita a dejar la primera reseña.
/// Es un solo nodo de semántica.
class ResumenCalificacion extends StatelessWidget {
  const ResumenCalificacion({
    super.key,
    required this.calificacion,
    required this.numResenas,
  });

  final double? calificacion;
  final int numResenas;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final valor = calificacion;

    if (valor == null) {
      return AppCard(
        child: Semantics(
          container: true,
          label: 'Sin reseñas todavía',
          excludeSemantics: true,
          child: Row(
            children: [
              Icon(
                Icons.rate_review_outlined,
                size: 24,
                color: ColoresTema.textoTenue(context),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Sin reseñas todavía',
                      style: t.bodyLarge?.copyWith(fontWeight: FontWeight.w600),
                    ),
                    Text(
                      'Sé el primero en calificar esta veterinaria.',
                      style: t.bodyLarge?.copyWith(
                        color: ColoresTema.textoSecundario(context),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }

    final numero = formatearCalificacion(valor);
    final conteo = conteoResenas(numResenas);
    return AppCard(
      child: Semantics(
        container: true,
        label: 'Calificación $numero de 5, $conteo',
        excludeSemantics: true,
        child: Row(
          children: [
            Text(numero, style: t.displaySmall),
            const SizedBox(width: AppSpacing.md),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                EstrellasCalificacion(valor: valor, size: 20),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  conteo,
                  style: t.labelLarge?.copyWith(
                    color: ColoresTema.textoTenue(context),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
