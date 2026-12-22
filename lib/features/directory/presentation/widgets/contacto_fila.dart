import 'package:flutter/material.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/colores_tema.dart';

/// Fila de la tarjeta "Contacto" del detalle (UI-SPEC §3.3): ícono, texto y,
/// si es tocable, una acción a la derecha en el tono de enlace del tema
/// (el de `textButtonTheme`, sin constante local). Con [onTap] toda la fila
/// es un botón de un solo nodo con [etiqueta]; sin él, el texto es
/// [SelectableText] para poder copiarlo (dirección, horario). Mide al menos
/// 56 de alto.
class ContactoFila extends StatelessWidget {
  const ContactoFila({
    super.key,
    required this.icono,
    required this.texto,
    this.accion,
    this.etiqueta,
    this.onTap,
    this.maxLines = 3,
  });

  final IconData icono;
  final String texto;

  /// Texto corto a la derecha ("Llamar"), solo en filas tocables.
  final String? accion;

  /// Etiqueta de semántica de la fila tocable; por defecto, [texto].
  final String? etiqueta;
  final VoidCallback? onTap;
  final int maxLines;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final estiloTexto = t.bodyLarge?.copyWith(
      color: Theme.of(context).colorScheme.onSurface,
    );
    final icon = ExcludeSemantics(
      child: Icon(icono, size: 20, color: ColoresTema.textoTenue(context)),
    );
    const relleno = EdgeInsets.symmetric(
      horizontal: AppSpacing.md,
      vertical: AppSpacing.sm,
    );
    const alto = BoxConstraints(minHeight: 56);
    final tap = onTap;

    if (tap == null) {
      return ConstrainedBox(
        constraints: alto,
        child: Padding(
          padding: relleno,
          child: Row(
            children: [
              icon,
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: SelectableText(
                  texto,
                  style: estiloTexto,
                  minLines: 1,
                  maxLines: maxLines,
                ),
              ),
            ],
          ),
        ),
      );
    }

    final tonoEnlace = Theme.of(
      context,
    ).textButtonTheme.style?.foregroundColor?.resolve(const <WidgetState>{});
    final trailing = accion;
    return Semantics(
      button: true,
      container: true,
      label: etiqueta ?? texto,
      excludeSemantics: true,
      child: InkWell(
        onTap: tap,
        child: ConstrainedBox(
          constraints: alto,
          child: Padding(
            padding: relleno,
            child: Row(
              children: [
                icon,
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Text(
                    texto,
                    style: estiloTexto,
                    maxLines: maxLines,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (trailing != null) ...[
                  const SizedBox(width: AppSpacing.sm),
                  Text(
                    trailing,
                    style: t.labelLarge?.copyWith(color: tonoEnlace),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
