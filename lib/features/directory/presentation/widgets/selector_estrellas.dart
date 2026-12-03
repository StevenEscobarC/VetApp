import 'package:flutter/material.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/colores_tema.dart';

/// Leyenda bajo [SelectorEstrellas] (UI-SPEC §5.2): 0 invita a calificar;
/// 1..5 nombra la calificación con su número, así el color nunca es la única
/// señal.
String leyendaEstrellas(int valor) => switch (valor) {
  1 => '1 de 5 · Muy mala',
  2 => '2 de 5 · Mala',
  3 => '3 de 5 · Regular',
  4 => '4 de 5 · Buena',
  5 => '5 de 5 · Excelente',
  _ => 'Toca una estrella para calificar',
};

String _etiquetaEstrella(int i) => i == 1 ? '1 estrella' : '$i estrellas';

/// Entrada de calificación de estrellas enteras para la reseña (UI-SPEC
/// §5.2): 5 objetivos contiguos de 48dp, sin encogerse, con semántica por
/// estrella (`selected` en la del valor) y una leyenda `liveRegion`. Las
/// estrellas llenas usan [ColoresTema.acentoFuerte]: el acento `primary` no
/// llega a 3:1 sobre `surface`. Tocar el valor actual no hace nada (0 no es
/// una calificación).
class SelectorEstrellas extends StatelessWidget {
  const SelectorEstrellas({
    super.key,
    required this.valor,
    required this.onCambio,
  });

  final int valor;
  final ValueChanged<int> onCambio;

  @override
  Widget build(BuildContext context) {
    final llena = ColoresTema.acentoFuerte(context);
    final vacia = ColoresTema.textoTenue(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (var i = 1; i <= 5; i++)
              SizedBox.square(
                key: ValueKey('estrella-$i'),
                dimension: AppSpacing.touchTarget,
                child: Semantics(
                  button: true,
                  selected: i == valor,
                  label: _etiquetaEstrella(i),
                  child: Tooltip(
                    message: _etiquetaEstrella(i),
                    excludeFromSemantics: true,
                    child: InkResponse(
                      onTap: () {
                        if (i != valor) onCambio(i);
                      },
                      child: Center(
                        child: Icon(
                          i <= valor
                              ? Icons.star_rounded
                              : Icons.star_outline_rounded,
                          size: AppSpacing.xl,
                          color: i <= valor ? llena : vacia,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.xs),
        Semantics(
          liveRegion: true,
          child: Text(
            leyendaEstrellas(valor),
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: ColoresTema.textoSecundario(context),
            ),
          ),
        ),
      ],
    );
  }
}
