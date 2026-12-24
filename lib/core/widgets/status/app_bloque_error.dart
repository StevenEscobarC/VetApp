import 'package:flutter/material.dart';

import '../../theme/app_spacing.dart';
import '../../theme/colores_tema.dart';
import '../buttons/app_button.dart';
import '../cards/app_card.dart';

/// Tarjeta de error por bloque de la Fase 8, compartida por directorio,
/// portal del cliente y solicitudes: el resto de la pantalla sigue
/// funcionando. Neutra, nunca roja, porque una lectura fallida no es
/// destructiva. Recibe solo [mensaje] (texto fijo en español de la `*Failure`
/// de la feature), nunca una excepción ni su texto crudo.
class AppBloqueError extends StatelessWidget {
  const AppBloqueError({
    super.key,
    required this.mensaje,
    required this.offline,
    required this.onReintentar,
    this.cargando = false,
  });

  /// Mensaje ya traducido por la capa de datos.
  final String mensaje;

  /// Sin conexión: icono `wifi_off`; si no, `error_outline`. Los llamadores
  /// pasan `failure.sinConexion`.
  final bool offline;

  final VoidCallback onReintentar;

  /// Spinner en "Reintentar" mientras corre el reintento.
  final bool cargando;

  @override
  Widget build(BuildContext context) {
    final color = ColoresTema.textoSecundario(context);
    // Con texto grande el botón baja: al lado dejaba el mensaje sin ancho.
    final apilar = MediaQuery.textScalerOf(context).scale(10) >= 13;
    final boton = AppButton(
      label: 'Reintentar',
      variant: AppButtonVariant.text,
      expand: false,
      isLoading: cargando,
      onPressed: onReintentar,
    );
    final fila = Row(
      children: [
        ExcludeSemantics(
          child: Icon(
            offline ? Icons.wifi_off : Icons.error_outline,
            size: 20,
            color: color,
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Semantics(
            liveRegion: true,
            child: Text(
              mensaje,
              style: Theme.of(
                context,
              ).textTheme.bodyLarge?.copyWith(color: color),
            ),
          ),
        ),
        if (!apilar) boton,
      ],
    );
    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: apilar
          ? Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [fila, boton],
            )
          : fila,
    );
  }
}
