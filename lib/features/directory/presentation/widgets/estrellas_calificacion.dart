import 'package:flutter/material.dart';

import '../../../../core/theme/colores_tema.dart';

/// Estrellas de solo lectura (UI-SPEC §3.2, REV-05): pinta [valor] tal como
/// llega del servidor, con media estrella desde x,5. Las llenas y medias van
/// en [ColoresTema.acentoFuerte] (no el acento de marca, que no llega a 3:1)
/// y las vacías en [ColoresTema.textoTenue]. Queda fuera de la semántica: el
/// padre lleva la etiqueta ("Calificación 4,6 de 5…").
class EstrellasCalificacion extends StatelessWidget {
  const EstrellasCalificacion({super.key, required this.valor, this.size = 16});

  final double valor;
  final double size;

  @override
  Widget build(BuildContext context) {
    final fuerte = ColoresTema.acentoFuerte(context);
    final tenue = ColoresTema.textoTenue(context);
    return ExcludeSemantics(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 1; i <= 5; i++)
            if (valor >= i)
              Icon(Icons.star_rounded, size: size, color: fuerte)
            else if (valor >= i - 0.5)
              Icon(Icons.star_half_rounded, size: size, color: fuerte)
            else
              Icon(Icons.star_outline_rounded, size: size, color: tenue),
        ],
      ),
    );
  }
}
