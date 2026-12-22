import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:vetapp/core/theme/app_colors.dart';

import 'contraste.dart';

/// Audits every visible text and icon of the pumped tree against WCAG AA:
/// 4.5:1 for text (each [TextSpan] on its own) and 3:1 for icons. All the
/// failures are reported together, so one run shows the whole screen.
///
/// Left out on purpose:
/// - Disabled Material buttons and fields (WCAG exempts inactive controls).
/// - White on the terracota primary fill: pending user decision.
/// - Subtrees with opacity 0 (e.g. the hint behind a floating label).
///
/// [minimo] guards against an audit that passes because nothing rendered.
/// [omitir] skips the subtrees it matches: use it only with a reason.
void auditarContraste(WidgetTester tester, {int minimo = 1, Finder? omitir}) {
  final omitidos = omitir?.evaluate().toSet() ?? const <Element>{};
  final fallos = <String>{};
  var revisados = 0;

  void revisar(Element e, String que, Color frente, double exigido) {
    final capas = _capasDe(e, omitidos);
    if (capas == null) return;
    revisados++;
    if (capas.fondo == AppColors.primary && frente == AppColors.onPrimary) {
      return;
    }
    final pintado = Color.alphaBlend(
      frente.withValues(alpha: frente.a * capas.opacidad),
      capas.fondo,
    );
    final razon = razonContraste(pintado, capas.fondo);
    if (razon >= exigido) return;
    fallos.add(
      '${razon.toStringAsFixed(2)}:1 (mínimo $exigido) $que: '
      '${_hex(pintado)} sobre ${_hex(capas.fondo)}',
    );
  }

  for (final e in find.byType(RichText).evaluate()) {
    final icono = e.findAncestorWidgetOfExactType<Icon>();
    final raiz = (e.renderObject! as RenderParagraph).text;
    _visitarTramos(raiz, null, (texto, color) {
      if (icono != null) {
        revisar(e, 'icono ${icono.icon}', color, 3);
      } else {
        revisar(e, '"$texto"', color, 4.5);
      }
    });
  }
  for (final e in find.byType(EditableText).evaluate()) {
    final campo = e.widget as EditableText;
    if (campo.controller.text.isEmpty) continue;
    revisar(e, '"${campo.controller.text}"', campo.style.color!, 4.5);
  }

  expect(revisados, greaterThanOrEqualTo(minimo), reason: 'Casi nada visible');
  expect(fallos, isEmpty, reason: '\n${fallos.join('\n')}\n');
}

String _hex(Color c) =>
    '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';

/// Calls [ver] for every non-blank span with its inherited color.
void _visitarTramos(
  InlineSpan span,
  Color? heredado,
  void Function(String texto, Color color) ver,
) {
  if (span is! TextSpan) return;
  final color = span.style?.color ?? heredado;
  final texto = span.text;
  if (texto != null && texto.trim().isNotEmpty) {
    if (color == null) throw StateError('Texto sin color resuelto: "$texto"');
    ver(texto, color);
  }
  for (final hijo in span.children ?? const <InlineSpan>[]) {
    _visitarTramos(hijo, color, ver);
  }
}

/// Composited background behind [hoja] and its accumulated opacity, or `null`
/// when it is invisible, skipped, or belongs to a disabled
/// control.
({Color fondo, double opacidad})? _capasDe(
  Element hoja,
  Set<Element> omitidos,
) {
  final capas = <Color>[];
  var opacidad = 1.0;
  var fuera = false;
  hoja.visitAncestorElements((e) {
    final w = e.widget;
    if (omitidos.contains(e)) fuera = true;
    if (w is Opacity) opacidad *= w.opacity;
    if (w is AnimatedOpacity) opacidad *= w.opacity;
    if (w is FadeTransition) opacidad *= w.opacity.value;
    if (w is ButtonStyleButton && !w.enabled) fuera = true;
    if (w is IconButton && w.onPressed == null) fuera = true;
    if (w is InputDecorator && !w.decoration.enabled) fuera = true;
    final color = switch (w) {
      Material(type: MaterialType.transparency) => null,
      Material(:final color, type: MaterialType.canvas) =>
        color ?? Theme.of(e).canvasColor,
      Material(:final color) => color,
      ColoredBox(:final color) => color,
      DecoratedBox(:final decoration) ||
      Ink(:final Decoration decoration) => _relleno(decoration),
      InputDecorator(:final decoration) when decoration.filled ?? false =>
        decoration.fillColor,
      _ => null,
    };
    if (color != null) capas.add(color);
    return !fuera;
  });
  if (fuera || opacidad < 0.01) return null;
  final base = Theme.of(hoja).scaffoldBackgroundColor;
  return (
    fondo: capas.reversed.fold(base, (f, c) => Color.alphaBlend(c, f)),
    opacidad: opacidad,
  );
}

Color? _relleno(Decoration d) => switch (d) {
  BoxDecoration(:final color) => color,
  ShapeDecoration(:final color) => color,
  _ => null,
};
