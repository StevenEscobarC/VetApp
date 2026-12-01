import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

/// WCAG 2.x contrast ratio between two opaque colors, from 1.0 to 21.0.
double razonContraste(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final claro = la > lb ? la : lb;
  final oscuro = la > lb ? lb : la;
  return (claro + 0.05) / (oscuro + 0.05);
}

/// Resolved color of the [texto] widget as painted, read from its
/// [RenderParagraph] so `DefaultTextStyle` inheritance is included.
Color colorDeTexto(WidgetTester tester, Finder texto) {
  final paragraph = tester.renderObject<RenderParagraph>(
    find.descendant(of: texto, matching: find.byType(RichText)).first,
  );
  final color = paragraph.text.style?.color;
  if (color == null) {
    throw StateError('El texto no tiene color resuelto: $texto');
  }
  return color;
}

/// Opaque background behind [texto]: composites, root to leaf, every
/// ancestor `Material` (not transparency, with a color), `ColoredBox` and
/// `DecoratedBox` with a `BoxDecoration.color` over [base].
Color fondoDeTexto(WidgetTester tester, Finder texto, {required Color base}) {
  final capas = <Color>[];
  tester.element(texto).visitAncestorElements((element) {
    final widget = element.widget;
    if (widget is Material &&
        widget.type != MaterialType.transparency &&
        widget.color != null) {
      capas.add(widget.color!);
    } else if (widget is ColoredBox) {
      capas.add(widget.color);
    } else if (widget is DecoratedBox) {
      final decoracion = widget.decoration;
      if (decoracion is BoxDecoration && decoracion.color != null) {
        capas.add(decoracion.color!);
      }
    }
    return true;
  });
  var resultado = base.withValues(alpha: 1);
  for (final capa in capas.reversed) {
    resultado = Color.alphaBlend(capa, resultado);
  }
  return resultado;
}

/// Expects [texto] to reach [minimo]:1 against its composited background.
void esperarContrasteAA(
  WidgetTester tester,
  Finder texto, {
  required Color base,
  double minimo = 4.5,
}) {
  final frente = colorDeTexto(tester, texto);
  final fondo = fondoDeTexto(tester, texto, base: base);
  final razon = razonContraste(Color.alphaBlend(frente, fondo), fondo);
  expect(
    razon,
    greaterThanOrEqualTo(minimo),
    reason:
        'Contraste de $texto: texto $frente sobre '
        '$fondo = ${razon.toStringAsFixed(2)}:1 (mínimo $minimo:1)',
  );
}
