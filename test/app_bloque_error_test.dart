import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vetapp/core/data/vinculacion_revision.dart';
import 'package:vetapp/core/theme/app_colors.dart';
import 'package:vetapp/core/theme/app_theme.dart';
import 'package:vetapp/core/widgets/status/app_bloque_error.dart';

import 'helpers/contraste.dart';

const _mensaje = 'No pudimos cargar las veterinarias.';

Future<void> _pump(
  WidgetTester tester, {
  bool offline = false,
  bool cargando = false,
  VoidCallback? onReintentar,
  ThemeData? tema,
  Color? fondo,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: tema ?? AppTheme.light,
      home: Scaffold(
        backgroundColor: fondo,
        body: Center(
          child: AppBloqueError(
            mensaje: _mensaje,
            offline: offline,
            cargando: cargando,
            onReintentar: onReintentar ?? () {},
          ),
        ),
      ),
    ),
  );
}

void main() {
  group('AppBloqueError', () {
    testWidgets('offline muestra wifi_off y el mensaje', (tester) async {
      await _pump(tester, offline: true);
      expect(find.byIcon(Icons.wifi_off), findsOneWidget);
      expect(find.byIcon(Icons.error_outline), findsNothing);
      expect(find.text(_mensaje), findsOneWidget);
    });

    testWidgets('sin offline muestra error_outline', (tester) async {
      await _pump(tester);
      expect(find.byIcon(Icons.error_outline), findsOneWidget);
      expect(find.byIcon(Icons.wifi_off), findsNothing);
    });

    testWidgets('Reintentar llama onReintentar una vez', (tester) async {
      var llamadas = 0;
      await _pump(tester, onReintentar: () => llamadas++);
      await tester.tap(find.text('Reintentar'));
      await tester.pump();
      expect(llamadas, 1);
    });

    testWidgets('cargando muestra spinner y deshabilita el botón', (
      tester,
    ) async {
      var llamadas = 0;
      await _pump(tester, cargando: true, onReintentar: () => llamadas++);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(
        tester.widget<TextButton>(find.byType(TextButton)).onPressed,
        isNull,
      );
      await tester.tap(find.byType(TextButton));
      await tester.pump();
      expect(llamadas, 0);
    });

    testWidgets('el mensaje es liveRegion y el icono no tiene semántica', (
      tester,
    ) async {
      await _pump(tester);
      final semanticas = tester.widgetList<Semantics>(
        find.ancestor(
          of: find.text(_mensaje),
          matching: find.byType(Semantics),
        ),
      );
      expect(semanticas.any((s) => s.properties.liveRegion == true), isTrue);
      expect(
        find.ancestor(
          of: find.byIcon(Icons.error_outline),
          matching: find.byType(ExcludeSemantics),
        ),
        findsWidgets,
      );
    });

    testWidgets('claro: el mensaje usa textoSecundario', (tester) async {
      await _pump(tester);
      expect(
        colorDeTexto(tester, find.text(_mensaje)),
        AppColors.textSecondary,
      );
    });

    testWidgets('oscuro sobre surfaceDark: el mensaje alcanza AA', (
      tester,
    ) async {
      await _pump(tester, tema: AppTheme.dark, fondo: AppColors.surfaceDark);
      expect(
        colorDeTexto(tester, find.text(_mensaje)),
        AppColors.textSecondaryDark,
      );
      esperarContrasteAA(
        tester,
        find.text(_mensaje),
        base: AppColors.surfaceDark,
      );
    });

    for (final escala in [1.0, 1.3, 1.5, 2.0]) {
      testWidgets('a 320 px y texto x$escala no se desborda', (tester) async {
        tester.view.physicalSize = const Size(320, 700);
        tester.view.devicePixelRatio = 1;
        tester.platformDispatcher.textScaleFactorTestValue = escala;
        addTearDown(tester.view.reset);
        addTearDown(tester.platformDispatcher.clearAllTestValues);
        await _pump(tester);
        expect(tester.takeException(), isNull);
        // El mensaje no queda en una columna de una palabra por línea.
        if (escala > 1) {
          expect(tester.getSize(find.text(_mensaje)).width, greaterThan(100));
        }
      });
    }
  });

  group('vinculacionRevisionProvider', () {
    test('empieza en 0 e incrementar suma 1', () {
      final contenedor = ProviderContainer();
      addTearDown(contenedor.dispose);
      expect(contenedor.read(vinculacionRevisionProvider), 0);
      contenedor.read(vinculacionRevisionProvider.notifier).incrementar();
      expect(contenedor.read(vinculacionRevisionProvider), 1);
    });
  });
}
