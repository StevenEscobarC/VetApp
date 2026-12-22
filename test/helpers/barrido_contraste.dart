import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:vetapp/core/theme/app_colors.dart';
import 'package:vetapp/core/widgets/status/dosis_estado_chip.dart';
import 'package:vetapp/core/widgets/status/vet_avatar.dart';

import 'contraste.dart';

/// Walks every visible text and icon of the pumped screen and expects WCAG
/// AA: 4.5:1 for texts (typed text included) and 3:1 for icons.
///
/// Each entry of [textos] must be on screen, so a case cannot pass because
/// the state it wanted to cover was never rendered.
///
/// Skipped on purpose:
/// - disabled buttons and anything dimmed with [Opacity] to look inactive
///   (WCAG exempts inactive controls);
/// - white on terracota `primary` (pending user decision);
/// - [VetAvatar] and the icon of [DosisEstadoChip], which live in `core/`.
void esperarPantallaAA(WidgetTester tester, {List<String> textos = const []}) {
  for (final texto in textos) {
    expect(
      find.textContaining(texto, findRichText: true),
      findsWidgets,
      reason: 'El caso debía mostrar "$texto"',
    );
  }
  final fallos = <String>{};
  var revisados = 0;

  void revisar(
    Element element,
    String nombre,
    Color? color, {
    required bool icono,
  }) {
    if (color == null) {
      fallos.add('$nombre: sin color resuelto');
      return;
    }
    revisados++;
    final minimo = icono ? 3.0 : 4.5;
    for (final fondo in _fondosDe(tester, element)) {
      if (color == AppColors.onPrimary && fondo == AppColors.primary) continue;
      final razon = razonContraste(Color.alphaBlend(color, fondo), fondo);
      if (razon < minimo) {
        fallos.add(
          '$nombre: ${_hex(color)} sobre ${_hex(fondo)} = '
          '${razon.toStringAsFixed(2)}:1 (mínimo $minimo:1)',
        );
      }
    }
  }

  for (final element in find.byType(RichText).evaluate()) {
    if (_exento(element)) continue;
    final icono = element.findAncestorWidgetOfExactType<Icon>();
    if (icono != null) {
      if (element.findAncestorWidgetOfExactType<DosisEstadoChip>() != null) {
        continue;
      }
      final span = (element.widget as RichText).text;
      revisar(element, 'Icono ${icono.icon}', span.style?.color, icono: true);
      continue;
    }
    final parrafo = element.renderObject! as RenderParagraph;
    _porTramo(parrafo.text, null, (texto, color) {
      revisar(element, '"$texto"', color, icono: false);
    });
  }
  for (final element in find.byType(EditableText).evaluate()) {
    final campo = element.widget as EditableText;
    if (campo.controller.text.trim().isEmpty || _exento(element)) continue;
    revisar(
      element,
      'Campo "${campo.controller.text}"',
      campo.style.color,
      icono: false,
    );
  }

  expect(revisados, greaterThan(0), reason: 'No había nada que revisar');
  expect(
    fallos,
    isEmpty,
    reason: 'Contraste insuficiente:\n${fallos.join('\n')}',
  );
}

String _hex(Color c) =>
    '#${c.toARGB32().toRadixString(16).padLeft(8, '0').toUpperCase()}';

bool _exento(Element element) {
  if (element.findAncestorWidgetOfExactType<VetAvatar>() != null) return true;
  var exento = false;
  element.visitAncestorElements((e) {
    final w = e.widget;
    if (w is ButtonStyleButton && !w.enabled) exento = true;
    if (w is Opacity && w.opacity < 1) exento = true;
    if (w is FadeTransition && w.opacity.value == 0) exento = true;
    return !exento;
  });
  return exento;
}

/// Calls [ver] with each text run and its inherited color.
void _porTramo(
  InlineSpan span,
  Color? heredado,
  void Function(String texto, Color? color) ver,
) {
  final color = span.style?.color ?? heredado;
  if (span is! TextSpan) return;
  final texto = span.text?.trim() ?? '';
  if (texto.isNotEmpty) ver(texto, color);
  for (final hijo in span.children ?? const <InlineSpan>[]) {
    _porTramo(hijo, color, ver);
  }
}

/// Backgrounds behind [element]. Inside a text field there are two: the page
/// (helper and error lines sit there) and the field fill, which
/// `InputDecorator` paints without a widget of its own.
List<Color> _fondosDe(WidgetTester tester, Element element) {
  final fondo = fondoDeTexto(
    tester,
    find.byElementPredicate((e) => identical(e, element)),
    base: Theme.of(element).scaffoldBackgroundColor,
  );
  final decoracion = element
      .findAncestorWidgetOfExactType<InputDecorator>()
      ?.decoration;
  final relleno = decoracion?.filled == true ? decoracion?.fillColor : null;
  return [fondo, if (relleno != null) Color.alphaBlend(relleno, fondo)];
}
