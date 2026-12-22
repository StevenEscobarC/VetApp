import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:vetapp/core/theme/app_colors.dart';
import 'package:vetapp/core/theme/app_theme.dart';
import 'package:vetapp/core/theme/colores_tema.dart';

import 'helpers/contraste.dart';

/// Pumps a Builder under [tema] and returns its [BuildContext].
Future<BuildContext> _contexto(WidgetTester tester, ThemeData tema) async {
  late BuildContext capturado;
  await tester.pumpWidget(
    MaterialApp(
      theme: tema,
      home: Builder(
        builder: (context) {
          capturado = context;
          return const SizedBox.shrink();
        },
      ),
    ),
  );
  return capturado;
}

void main() {
  group('razonContraste', () {
    test('black on white is 21:1', () {
      expect(
        razonContraste(const Color(0xFF000000), const Color(0xFFFFFFFF)),
        closeTo(21.0, 0.01),
      );
    });

    test('same color is 1:1 and the order does not matter', () {
      expect(
        razonContraste(AppColors.primary, AppColors.primary),
        closeTo(1.0, 0.0001),
      );
      expect(
        razonContraste(AppColors.foreground, AppColors.background),
        closeTo(
          razonContraste(AppColors.background, AppColors.foreground),
          0.0001,
        ),
      );
    });

    test('onPrimary on primary is about 3.5..4.6', () {
      final r = razonContraste(AppColors.onPrimary, AppColors.primary);
      expect(r, greaterThan(3.0));
      expect(r, lessThan(4.7));
    });
  });

  group('colorDeTexto / fondoDeTexto', () {
    testWidgets('fondoDeTexto blends a translucent Container over the base', (
      tester,
    ) async {
      await tester.pumpWidget(
        const Directionality(
          textDirection: TextDirection.ltr,
          child: Center(
            child: ColoredBox(
              color: Color(0x80FFFFFF),
              child: Text('Hola', style: TextStyle(color: Color(0xFF000000))),
            ),
          ),
        ),
      );
      final fondo = fondoDeTexto(
        tester,
        find.text('Hola'),
        base: const Color(0xFF000000),
      );
      expect((fondo.a * 255).round(), 255);
      expect((fondo.r * 255).round(), inInclusiveRange(120, 135));
      expect(fondo.r, fondo.g);
      expect(fondo.g, fondo.b);
    });

    testWidgets('fondoDeTexto composites DecoratedBox and Material', (
      tester,
    ) async {
      await tester.pumpWidget(
        const Directionality(
          textDirection: TextDirection.ltr,
          child: Material(
            color: Color(0xFFFF0000),
            child: DecoratedBox(
              decoration: BoxDecoration(color: Color(0xFF00FF00)),
              child: Text('Verde'),
            ),
          ),
        ),
      );
      expect(
        fondoDeTexto(tester, find.text('Verde'), base: const Color(0xFF000000)),
        const Color(0xFF00FF00),
      );
    });

    testWidgets('colorDeTexto reads the inherited DefaultTextStyle color', (
      tester,
    ) async {
      await tester.pumpWidget(
        const Directionality(
          textDirection: TextDirection.ltr,
          child: DefaultTextStyle(
            style: TextStyle(color: Color(0xFF123456)),
            child: Text('Heredado'),
          ),
        ),
      );
      expect(
        colorDeTexto(tester, find.text('Heredado')),
        const Color(0xFF123456),
      );
    });
  });

  group('ColoresTema', () {
    testWidgets('warning notices: text reaches AA and icon 3:1', (
      tester,
    ) async {
      for (final tema in [AppTheme.light, AppTheme.dark]) {
        final context = await _contexto(tester, tema);
        await tester.pumpAndSettle(); // MaterialApp anima el cambio de tema
        final cs = tema.colorScheme;
        for (final fondo in [
          tema.scaffoldBackgroundColor,
          cs.surface,
          cs.surfaceContainerHighest,
        ]) {
          expect(
            razonContraste(ColoresTema.textoAviso(context), fondo),
            greaterThanOrEqualTo(4.5),
          );
          expect(
            razonContraste(ColoresTema.iconoAviso(context), fondo),
            greaterThanOrEqualTo(3),
          );
        }
      }
    });

    testWidgets('light maps to the light tokens', (tester) async {
      final context = await _contexto(tester, AppTheme.light);
      expect(ColoresTema.textoSecundario(context), AppColors.textSecondary);
      expect(ColoresTema.textoTenue(context), AppColors.textMuted);
      expect(ColoresTema.superficieSuave(context), AppColors.surfaceMuted);
      expect(ColoresTema.borde(context), AppColors.border);
      expect(ColoresTema.textoExito(context), AppColors.success);
      expect(ColoresTema.textoDinero(context), AppColors.primaryText);
    });

    testWidgets('dark maps to the existing dark twins', (tester) async {
      final context = await _contexto(tester, AppTheme.dark);
      expect(ColoresTema.textoSecundario(context), AppColors.textSecondaryDark);
      expect(ColoresTema.textoTenue(context), AppColors.mutedForegroundDark);
      expect(ColoresTema.superficieSuave(context), AppColors.mutedDark);
      expect(ColoresTema.borde(context), AppColors.borderDark);
      expect(ColoresTema.textoExito(context), AppColors.successBg);
      expect(ColoresTema.textoDinero(context), AppColors.primaryHover);
    });

    testWidgets('dark text tones reach AA on dark surfaces', (tester) async {
      final context = await _contexto(tester, AppTheme.dark);
      final fondos = [
        ColoresTema.superficieSuave(context),
        AppColors.surfaceDark,
      ];
      for (final fondo in fondos) {
        expect(
          razonContraste(ColoresTema.textoSecundario(context), fondo),
          greaterThanOrEqualTo(4.5),
        );
        expect(
          razonContraste(ColoresTema.textoTenue(context), fondo),
          greaterThanOrEqualTo(4.5),
        );
      }
      expect(
        razonContraste(ColoresTema.textoDinero(context), AppColors.surfaceDark),
        greaterThanOrEqualTo(4.5),
      );
    });
  });
}
