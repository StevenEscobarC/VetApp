import 'package:flutter/material.dart';

import '../../theme/colores_tema.dart';

const _sinTilde = {'Á': 'A', 'É': 'E', 'Í': 'I', 'Ó': 'O', 'Ú': 'U', 'Ü': 'U'};

/// Primera letra visible de [texto], en mayúscula y sin tilde ("Ñ" se
/// conserva); '?' si está vacío.
String inicialDe(String texto) {
  final limpio = texto.trim();
  if (limpio.isEmpty) return '?';
  final letra = limpio.characters.first.toUpperCase();
  return _sinTilde[letra] ?? letra;
}

/// Círculo con la inicial de una clínica, autor de reseña o perfil (Fase 9,
/// UI-SPEC §2.2). Decorativo: queda fuera de la semántica porque el nombre
/// completo siempre aparece al lado. Fondo [ColoresTema.superficieSuave] y
/// letra [ColoresTema.acentoFuerte], nunca el acento de marca.
class AppInicial extends StatelessWidget {
  const AppInicial({super.key, required this.texto, this.size = 48});

  final String texto;
  final double size;

  @override
  Widget build(BuildContext context) {
    final temaTexto = Theme.of(context).textTheme;
    final estilo = size <= 40 ? temaTexto.labelLarge : temaTexto.headlineSmall;
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: size,
        child: DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: ColoresTema.superficieSuave(context),
          ),
          child: Center(
            child: Text(
              inicialDe(texto),
              style: estilo?.copyWith(color: ColoresTema.acentoFuerte(context)),
            ),
          ),
        ),
      ),
    );
  }
}
