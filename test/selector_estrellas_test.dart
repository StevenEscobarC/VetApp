import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vetapp/core/theme/app_colors.dart';
import 'package:vetapp/core/theme/app_theme.dart';
import 'package:vetapp/features/directory/presentation/widgets/selector_estrellas.dart';

Widget _host({
  required int valor,
  required ValueChanged<int> onCambio,
  ThemeData? theme,
}) => MaterialApp(
  theme: theme ?? AppTheme.light,
  home: Scaffold(
    body: Center(
      child: SelectorEstrellas(valor: valor, onCambio: onCambio),
    ),
  ),
);

Finder _estrella(int i) => find.byKey(ValueKey('estrella-$i'));

void main() {
  test('leyendaEstrellas devuelve las 6 leyendas exactas', () {
    expect(leyendaEstrellas(0), 'Toca una estrella para calificar');
    expect(leyendaEstrellas(1), '1 de 5 · Muy mala');
    expect(leyendaEstrellas(2), '2 de 5 · Mala');
    expect(leyendaEstrellas(3), '3 de 5 · Regular');
    expect(leyendaEstrellas(4), '4 de 5 · Buena');
    expect(leyendaEstrellas(5), '5 de 5 · Excelente');
  });

  testWidgets('5 objetivos de 48x48 contiguos, 240 de ancho', (tester) async {
    await tester.pumpWidget(_host(valor: 0, onCambio: (_) {}));
    for (var i = 1; i <= 5; i++) {
      expect(tester.getSize(_estrella(i)), const Size(48, 48));
    }
    for (var i = 1; i < 5; i++) {
      expect(
        tester.getTopRight(_estrella(i)).dx,
        tester.getTopLeft(_estrella(i + 1)).dx,
      );
    }
    expect(
      tester.getTopRight(_estrella(5)).dx - tester.getTopLeft(_estrella(1)).dx,
      240,
    );
  });

  for (final oscuro in [false, true]) {
    testWidgets('valor 3: llenas y vacías con su tono (oscuro: $oscuro)', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(
          valor: 3,
          onCambio: (_) {},
          theme: oscuro ? AppTheme.dark : AppTheme.light,
        ),
      );
      final llena = oscuro ? AppColors.primaryHover : AppColors.primaryStrong;
      final ctx = tester.element(_estrella(1));
      final tenue = oscuro
          ? Theme.of(ctx).colorScheme.onSurfaceVariant
          : AppColors.textMuted;
      for (var i = 1; i <= 5; i++) {
        final icono = tester.widget<Icon>(
          find.descendant(of: _estrella(i), matching: find.byType(Icon)),
        );
        expect(icono.size, 32);
        if (i <= 3) {
          expect(icono.icon, Icons.star_rounded);
          expect(icono.color, llena);
        } else {
          expect(icono.icon, Icons.star_outline_rounded);
          expect(icono.color, tenue);
        }
      }
    });
  }

  testWidgets('tocar la estrella 4 llama onCambio(4); repetir no', (
    tester,
  ) async {
    final cambios = <int>[];
    await tester.pumpWidget(_host(valor: 3, onCambio: cambios.add));
    await tester.tap(_estrella(4));
    await tester.tap(_estrella(3));
    await tester.pump();
    expect(cambios, [4]);
  });

  testWidgets('semántica por estrella, tooltip y leyenda live region', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(_host(valor: 2, onCambio: (_) {}));

    expect(
      tester.getSemantics(find.bySemanticsLabel(RegExp(r'^1 estrella$'))),
      containsSemantics(label: '1 estrella', isButton: true, isSelected: false),
    );
    expect(
      tester.getSemantics(find.bySemanticsLabel(RegExp(r'^2 estrellas$'))),
      containsSemantics(label: '2 estrellas', isButton: true, isSelected: true),
    );

    expect(find.byTooltip('1 estrella'), findsOneWidget);
    expect(find.byTooltip('5 estrellas'), findsOneWidget);

    expect(
      tester.getSemantics(find.text('2 de 5 · Mala')),
      containsSemantics(isLiveRegion: true),
    );
    handle.dispose();
  });
}
