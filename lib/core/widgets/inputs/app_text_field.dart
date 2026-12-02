import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../theme/app_spacing.dart';
import '../../theme/colores_tema.dart';
import '../../utils/formato.dart';

/// Wraps [TextFormField] with a visible label above the field —
/// per the design system's accessibility rule, labels are never
/// placeholder-only. Set [hideLabel] to skip the visible label (e.g. search
/// fields whose placeholder already states its purpose) while keeping the
/// [Semantics] label for screen readers. The optional [textInputAction],
/// [onFieldSubmitted], [focusNode], [enabled], [textAlign] and [prefixText]
/// serve one-hand numeric flows (keyboard next/done, centered quantity).
/// Phase 9 adds [readOnly]/[onTap] (date fields), [minLines], [autofillHints],
/// [style] and [mostrarContador]; at their defaults the widget is unchanged.
class AppTextField extends StatelessWidget {
  const AppTextField({
    super.key,
    required this.label,
    this.controller,
    this.hintText,
    this.errorText,
    this.helperText,
    this.obscureText = false,
    this.keyboardType,
    this.validator,
    this.onChanged,
    this.maxLines = 1,
    this.hideLabel = false,
    this.prefixIcon,
    this.textCapitalization = TextCapitalization.none,
    this.inputFormatters,
    this.maxLength,
    this.autofocus = false,
    this.textInputAction,
    this.onFieldSubmitted,
    this.focusNode,
    this.enabled = true,
    this.textAlign = TextAlign.start,
    this.prefixText,
    this.readOnly = false,
    this.onTap,
    this.minLines,
    this.autofillHints,
    this.style,
    this.mostrarContador = false,
  }) : assert(
         !mostrarContador || (controller != null && maxLength != null),
         'mostrarContador necesita controller y maxLength',
       );

  /// Campo de solo lectura: no acepta texto (p. ej. fechas que abren
  /// `showDatePicker` desde [onTap]).
  final bool readOnly;

  /// Toque sobre el campo; con [readOnly] abre un selector.
  final VoidCallback? onTap;

  /// Alto mínimo en líneas (comentario de reseña). Se ignora con
  /// [obscureText].
  final int? minLines;

  /// Pistas de autocompletado (p. ej. `AutofillHints.oneTimeCode`).
  final Iterable<String>? autofillHints;

  /// Estilo del texto escrito; solo estilos del tema, nunca tamaños sueltos.
  final TextStyle? style;

  /// Muestra "{n}/{maxLength}" a la derecha bajo el campo y lo anuncia como
  /// hint semántico "{n} de {maxLength} caracteres". Requiere [controller] y
  /// [maxLength].
  final bool mostrarContador;

  final TextInputAction? textInputAction;
  final ValueChanged<String>? onFieldSubmitted;
  final FocusNode? focusNode;
  final bool enabled;
  final TextAlign textAlign;
  final String? prefixText;

  final IconData? prefixIcon;
  final TextCapitalization textCapitalization;
  final List<TextInputFormatter>? inputFormatters;
  final int? maxLength;
  final bool autofocus;

  final String label;
  final TextEditingController? controller;
  final String? hintText;
  final String? errorText;
  final String? helperText;
  final bool obscureText;
  final TextInputType? keyboardType;
  final String? Function(String?)? validator;
  final void Function(String)? onChanged;
  final int maxLines;
  final bool hideLabel;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (!hideLabel) ...[
          Text(label, style: Theme.of(context).textTheme.labelLarge),
          const SizedBox(height: AppSpacing.xs),
        ],
        if (mostrarContador)
          ValueListenableBuilder<TextEditingValue>(
            valueListenable: controller!,
            builder: (context, valor, _) {
              final n = valor.text.characters.length;
              final maximo = maxLength!;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _campo(hint: '$n de $maximo caracteres'),
                  const SizedBox(height: AppSpacing.xs),
                  Align(
                    alignment: Alignment.centerRight,
                    child: ExcludeSemantics(
                      child: Text(
                        '${formatearMiles(n)}/${formatearMiles(maximo)}',
                        style: Theme.of(context).textTheme.labelLarge?.copyWith(
                          color: n >= maximo
                              ? ColoresTema.textoSecundario(context)
                              : ColoresTema.textoTenue(context),
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          )
        else
          _campo(),
      ],
    );
  }

  Widget _campo({String? hint}) {
    return Semantics(
      label: label,
      hint: hint,
      child: TextFormField(
        controller: controller,
        obscureText: obscureText,
        keyboardType: keyboardType,
        validator: validator,
        onChanged: onChanged,
        maxLines: obscureText ? 1 : maxLines,
        minLines: obscureText ? null : minLines,
        readOnly: readOnly,
        onTap: onTap,
        autofillHints: autofillHints,
        style: style,
        textCapitalization: textCapitalization,
        inputFormatters: inputFormatters,
        maxLength: maxLength,
        autofocus: autofocus,
        textInputAction: textInputAction,
        onFieldSubmitted: onFieldSubmitted,
        focusNode: focusNode,
        enabled: enabled,
        textAlign: textAlign,
        decoration: InputDecoration(
          prefixText: prefixText,
          prefixIcon: prefixIcon == null ? null : Icon(prefixIcon),
          counterText: maxLength == null ? null : '',
          hintText: hintText,
          errorText: errorText,
          helperText: helperText,
        ),
      ),
    );
  }
}
