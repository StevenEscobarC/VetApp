import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vetapp/core/theme/app_colors.dart';
import 'package:vetapp/core/theme/app_theme.dart';
import 'package:vetapp/core/widgets/status/app_inicial.dart';

void main() {
  group('inicialDe', () {
    const casos = {
      'bogotá vet': 'B',
      'Ángel': 'A',
      'ñapa': 'Ñ',
      'Ñandú': 'Ñ',
      '  maría': 'M',
      'élite': 'E',
      'ícaro': 'I',
      'óscar': 'O',
      'úrsula': 'U',
      'ümit': 'U',
      '': '?',
      '   ': '?',
    };
    for (final caso in casos.entries) {
      test('"${caso.key}" -> ${caso.value}', () {
        expect(inicialDe(caso.key), caso.value);
      });
    }
  });

  group('AppInicial', () {
    // Themes are built inside each test: AppTheme triggers google_fonts,
    // which needs the test binding.
    for (final (nombre, oscuro, relleno, letra) in [
      ('claro', false, AppColors.surfaceMuted, AppColors.primaryStrong),
      ('oscuro', true, AppColors.mutedDark, AppColors.primaryHover),
    ]) {
      testWidgets('$nombre: círculo 48 superficieSuave y letra acentoFuerte', (
        tester,
      ) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: oscuro ? AppTheme.dark : AppTheme.light,
            home: const Scaffold(
              body: Center(child: AppInicial(texto: 'Clínica Sol', size: 48)),
            ),
          ),
        );
        expect(tester.getSize(find.byType(AppInicial)), const Size(48, 48));
        final caja = tester.widget<DecoratedBox>(
          find.descendant(
            of: find.byType(AppInicial),
            matching: find.byType(DecoratedBox),
          ),
        );
        final decoracion = caja.decoration as BoxDecoration;
        expect(decoracion.shape, BoxShape.circle);
        expect(decoracion.color, relleno);
        final texto = tester.widget<Text>(find.text('C'));
        expect(texto.style?.color, letra);
      });
    }

    testWidgets('size <= 40 usa Label y > 40 usa Heading del tema', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: const Scaffold(
            body: Column(
              children: [
                AppInicial(texto: 'ana', size: 40),
                AppInicial(texto: 'beto', size: 64),
              ],
            ),
          ),
        ),
      );
      final chico = tester.widget<Text>(find.text('A')).style!;
      final grande = tester.widget<Text>(find.text('B')).style!;
      expect(chico.fontSize, AppTheme.light.textTheme.labelLarge!.fontSize);
      expect(grande.fontSize, AppTheme.light.textTheme.headlineSmall!.fontSize);
    });

    testWidgets('queda fuera del árbol semántico', (tester) async {
      final manejador = tester.ensureSemantics();
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: const Scaffold(
            body: Center(child: AppInicial(texto: 'Clínica Sol')),
          ),
        ),
      );
      expect(find.bySemanticsLabel('C'), findsNothing);
      expect(
        find.ancestor(
          of: find.text('C'),
          matching: find.byType(ExcludeSemantics),
        ),
        findsWidgets,
      );
      manejador.dispose();
    });
  });
}
