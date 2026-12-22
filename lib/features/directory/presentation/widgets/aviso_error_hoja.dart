import 'package:flutter/material.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/colores_tema.dart';

/// Error del servidor sobre el botón de una hoja (UI-SPEC §5.3): neutro, en
/// línea y anunciado por el lector de pantalla.
class AvisoErrorHoja extends StatelessWidget {
  const AvisoErrorHoja(this.texto, {super.key});

  final String texto;

  @override
  Widget build(BuildContext context) {
    final secundario = ColoresTema.textoSecundario(context);
    return Semantics(
      liveRegion: true,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ExcludeSemantics(
            child: Icon(Icons.error_outline, size: 20, color: secundario),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              texto,
              style: Theme.of(
                context,
              ).textTheme.bodyLarge?.copyWith(color: secundario),
            ),
          ),
        ],
      ),
    );
  }
}
