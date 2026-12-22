import 'package:flutter/material.dart';

import 'app_colors.dart';

/// Tonos de texto y superficie según el brillo del tema.
///
/// [AppColors] expone constantes pensadas para el modo claro (`textMuted`,
/// `textSecondary`, `success`, `primaryText`...). Usadas tal cual sobre
/// `surfaceDark` quedan ilegibles (QA F9, UI-SPEC SW-07). Esta clase es el
/// único sitio de `core/` que asigna a cada una su gemela oscura ya existente
/// en [AppColors] o en el `colorScheme`, sin crear tokens nuevos (D-18).
/// Es el equivalente compartido de `InicioColores`, que vive en `home/` y no
/// puede importarse desde otras features.
class ColoresTema {
  ColoresTema._();

  static bool _oscuro(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark;

  /// Líneas secundarias y meta.
  static Color textoSecundario(BuildContext context) =>
      _oscuro(context) ? AppColors.textSecondaryDark : AppColors.textSecondary;

  /// Kickers, ayudas y texto tenue.
  static Color textoTenue(BuildContext context) => _oscuro(context)
      ? Theme.of(context).colorScheme.onSurfaceVariant
      : AppColors.textMuted;

  /// Fondos suaves (recuadros, bloques destacados).
  static Color superficieSuave(BuildContext context) =>
      _oscuro(context) ? AppColors.mutedDark : AppColors.surfaceMuted;

  /// Bordes y divisores.
  static Color borde(BuildContext context) =>
      _oscuro(context) ? AppColors.borderDark : AppColors.border;

  /// Texto de éxito: en oscuro `successBg` como color de texto (SW-07).
  static Color textoExito(BuildContext context) =>
      _oscuro(context) ? AppColors.successBg : AppColors.success;

  /// Cifras de dinero: tono de la Fase 7, `primaryHover` en oscuro.
  static Color textoDinero(BuildContext context) =>
      _oscuro(context) ? AppColors.primaryHover : AppColors.primaryText;

  /// Acento fuerte legible (estrellas, iniciales): primaryStrong en claro, primaryHover en oscuro.
  static Color acentoFuerte(BuildContext context) =>
      _oscuro(context) ? AppColors.primaryHover : AppColors.primaryStrong;

  /// Texto de avisos: `warning` solo es legible sobre fondos oscuros.
  static Color textoAviso(BuildContext context) =>
      _oscuro(context) ? AppColors.warning : AppColors.primaryText;

  /// Icono de avisos (mínimo 3:1), pareja de [textoAviso].
  static Color iconoAviso(BuildContext context) =>
      _oscuro(context) ? AppColors.warning : AppColors.primaryStrong;
}
