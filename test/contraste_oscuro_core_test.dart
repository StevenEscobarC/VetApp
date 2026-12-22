import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:vetapp/core/theme/app_colors.dart';
import 'package:vetapp/core/theme/app_theme.dart';
import 'package:vetapp/core/theme/colores_tema.dart';
import 'package:vetapp/core/widgets/chips/app_filter_chip.dart';
import 'package:vetapp/core/widgets/status/app_status_chip.dart';

import 'helpers/contraste.dart';

Future<void> _pump(
  WidgetTester tester,
  Widget hijo, {
  required ThemeData tema,
  required Color fondo,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: tema,
      home: Scaffold(
        backgroundColor: fondo,
        body: Center(child: hijo),
      ),
    ),
  );
}

Widget _filtros() => Row(
  mainAxisSize: MainAxisSize.min,
  children: [
    AppFilterChip(label: 'Efectivo', selected: false, onTap: () {}),
    AppFilterChip(label: 'Nequi', selected: true, onTap: () {}),
  ],
);

BoxDecoration _decoracionDe(WidgetTester tester, String label) {
  final caja = tester.widget<Container>(
    find.ancestor(of: find.text(label), matching: find.byType(Container)).first,
  );
  return caja.decoration! as BoxDecoration;
}

const _estadosLight = {
  AppStatus.confirmed: (AppColors.success, 'Confirmada'),
  AppStatus.pending: (AppColors.warning, 'Pendiente'),
  AppStatus.cancelled: (AppColors.destructive, 'Cancelada'),
  AppStatus.completed: (AppColors.primary, 'Completada'),
  AppStatus.noShow: (AppColors.textMuted, 'No asistió'),
  AppStatus.requested: (AppColors.textSecondary, 'Solicitada'),
  AppStatus.rejected: (AppColors.destructive, 'No aceptada'),
  AppStatus.expired: (AppColors.textSecondary, 'Vencida'),
};

void main() {
  group('AppFilterChip', () {
    for (final fondo in [AppColors.surfaceDark, AppColors.backgroundDark]) {
      testWidgets('dark over $fondo: labels reach AA, fill is not cream', (
        tester,
      ) async {
        await _pump(tester, _filtros(), tema: AppTheme.dark, fondo: fondo);
        esperarContrasteAA(tester, find.text('Efectivo'), base: fondo);
        expect(
          _decoracionDe(tester, 'Efectivo').color,
          isNot(AppColors.surface),
        );
        // Selected keeps onPrimary on primary (the approved brand pair).
        expect(colorDeTexto(tester, find.text('Nequi')), AppColors.onPrimary);
        expect(_decoracionDe(tester, 'Nequi').color, AppColors.primary);
      });
    }

    testWidgets('light keeps surface/border and primary/onPrimary', (
      tester,
    ) async {
      await _pump(
        tester,
        _filtros(),
        tema: AppTheme.light,
        fondo: AppColors.background,
      );
      final noSel = _decoracionDe(tester, 'Efectivo');
      expect(noSel.color, AppColors.surface);
      expect((noSel.border! as Border).top.color, AppColors.border);
      final sel = _decoracionDe(tester, 'Nequi');
      expect(sel.color, AppColors.primary);
      expect((sel.border! as Border).top.color, AppColors.primary);
      expect(colorDeTexto(tester, find.text('Nequi')), AppColors.onPrimary);
      esperarContrasteAA(
        tester,
        find.text('Efectivo'),
        base: AppColors.background,
      );
    });

    // W-02: the chip is announced as a button with its selected state, and
    // the label is read once (no explicit Semantics label duplicating Text).
    testWidgets('announces button + selected state, label once', (
      tester,
    ) async {
      final semantica = tester.ensureSemantics();
      await _pump(
        tester,
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppFilterChip(label: 'Bogotá', selected: true, onTap: () {}),
            AppFilterChip(label: 'Cali', selected: false, onTap: () {}),
          ],
        ),
        tema: AppTheme.light,
        fondo: AppColors.background,
      );
      expect(
        tester.getSemantics(find.text('Bogotá')),
        isSemantics(
          label: 'Bogotá',
          isButton: true,
          hasSelectedState: true,
          isSelected: true,
          hasTapAction: true,
        ),
      );
      expect(
        tester.getSemantics(find.text('Cali')),
        isSemantics(
          label: 'Cali',
          isButton: true,
          hasSelectedState: true,
          isSelected: false,
          hasTapAction: true,
        ),
      );
      semantica.dispose();
    });
  });

  group('AppStatusChip', () {
    for (final fondo in [AppColors.surfaceDark, AppColors.backgroundDark]) {
      for (final entrada in _estadosLight.entries) {
        final etiqueta = entrada.value.$2;
        testWidgets('dark over $fondo: $etiqueta label AA, icon >= 3:1', (
          tester,
        ) async {
          await _pump(
            tester,
            AppStatusChip(status: entrada.key),
            tema: AppTheme.dark,
            fondo: fondo,
          );
          final texto = find.text(etiqueta);
          esperarContrasteAA(tester, texto, base: fondo);
          final fondoChip = fondoDeTexto(tester, texto, base: fondo);
          final icono = tester.widget<Icon>(find.byType(Icon));
          expect(
            razonContraste(icono.color!, fondoChip),
            greaterThanOrEqualTo(3),
            reason: 'Icono de $etiqueta',
          );
        });
      }
    }

    for (final entrada in _estadosLight.entries) {
      final (color, etiqueta) = entrada.value;
      testWidgets('light: $etiqueta label reaches AA and icon 3:1', (
        tester,
      ) async {
        await _pump(
          tester,
          AppStatusChip(status: entrada.key),
          tema: AppTheme.light,
          fondo: AppColors.background,
        );
        expect(find.text(etiqueta), findsOneWidget);
        // W-10: destructive labels use onSurface; warning and primary are too
        // light for text (VET-97), so those labels and icons use the darker
        // terracota tones. The tint always keeps the status color.
        final contexto = tester.element(find.text(etiqueta));
        final (texto, icono) = switch (entrada.key) {
          AppStatus.cancelled || AppStatus.rejected => (
            Theme.of(contexto).colorScheme.onSurface,
            color,
          ),
          AppStatus.pending || AppStatus.completed => (
            AppColors.primaryText,
            AppColors.primaryStrong,
          ),
          _ => (color, color),
        };
        expect(colorDeTexto(tester, find.text(etiqueta)), texto);
        expect(tester.widget<Icon>(find.byType(Icon)).color, icono);
        expect(
          _decoracionDe(tester, etiqueta).color,
          color.withValues(alpha: 0.1),
        );
        for (final base in [AppColors.background, AppColors.surface]) {
          final fondo = fondoDeTexto(tester, find.text(etiqueta), base: base);
          expect(razonContraste(texto, fondo), greaterThanOrEqualTo(4.5));
          expect(razonContraste(icono, fondo), greaterThanOrEqualTo(3));
        }
      });
    }

    testWidgets('light: No aceptada / Cancelada label is onSurface (W-10)', (
      tester,
    ) async {
      await _pump(
        tester,
        const Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppStatusChip(status: AppStatus.rejected),
            AppStatusChip(status: AppStatus.cancelled),
          ],
        ),
        tema: AppTheme.light,
        fondo: AppColors.background,
      );
      final onSurface = Theme.of(
        tester.element(find.text('Cancelada')),
      ).colorScheme.onSurface;
      for (final etiqueta in ['No aceptada', 'Cancelada']) {
        expect(colorDeTexto(tester, find.text(etiqueta)), onSurface);
        esperarContrasteAA(
          tester,
          find.text(etiqueta),
          base: AppColors.background,
        );
      }
      for (final icono in tester.widgetList<Icon>(find.byType(Icon))) {
        expect(icono.color, AppColors.destructive);
      }
    });
  });

  group('AppStatus requested / rejected (Fase 9)', () {
    const nuevos = {
      AppStatus.requested: (Icons.schedule_outlined, 'Solicitada'),
      AppStatus.rejected: (Icons.event_busy_outlined, 'No aceptada'),
      AppStatus.expired: (Icons.hourglass_disabled, 'Vencida'),
    };

    for (final entrada in nuevos.entries) {
      final (icono, etiqueta) = entrada.value;
      testWidgets('$etiqueta shows its icon and label', (tester) async {
        await _pump(
          tester,
          AppStatusChip(status: entrada.key),
          tema: AppTheme.light,
          fondo: AppColors.background,
        );
        expect(find.text(etiqueta), findsOneWidget);
        expect(find.byIcon(icono), findsOneWidget);
      });

      for (final fondo in [AppColors.surfaceDark, AppColors.backgroundDark]) {
        testWidgets('dark over $fondo: $etiqueta reaches AA', (tester) async {
          await _pump(
            tester,
            AppStatusChip(status: entrada.key),
            tema: AppTheme.dark,
            fondo: fondo,
          );
          esperarContrasteAA(tester, find.text(etiqueta), base: fondo);
        });
      }
    }

    for (final status in [AppStatus.requested, AppStatus.expired]) {
      testWidgets('light: $status label AA and icon >= 3:1 on its tint', (
        tester,
      ) async {
        await _pump(
          tester,
          AppStatusChip(status: status),
          tema: AppTheme.light,
          fondo: AppColors.background,
        );
        final texto = find.byType(Text);
        esperarContrasteAA(tester, texto, base: AppColors.background);
        final fondoChip = fondoDeTexto(
          tester,
          texto,
          base: AppColors.background,
        );
        final icono = tester.widget<Icon>(find.byType(Icon));
        expect(
          razonContraste(icono.color!, fondoChip),
          greaterThanOrEqualTo(3),
        );
      });
    }

    testWidgets('dark: expired uses textoSecundario like requested (09-24)', (
      tester,
    ) async {
      await _pump(
        tester,
        const AppStatusChip(status: AppStatus.expired),
        tema: AppTheme.dark,
        fondo: AppColors.surfaceDark,
      );
      expect(
        colorDeTexto(tester, find.text('Vencida')),
        AppColors.textSecondaryDark,
      );
      expect(
        tester.widget<Icon>(find.byType(Icon)).color,
        AppColors.textSecondaryDark,
      );
    });

    testWidgets('dark: requested uses textoSecundario, rejected = cancelled', (
      tester,
    ) async {
      await _pump(
        tester,
        const Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppStatusChip(status: AppStatus.requested),
            AppStatusChip(status: AppStatus.rejected),
            AppStatusChip(status: AppStatus.cancelled),
          ],
        ),
        tema: AppTheme.dark,
        fondo: AppColors.surfaceDark,
      );
      expect(
        colorDeTexto(tester, find.text('Solicitada')),
        AppColors.textSecondaryDark,
      );
      expect(
        colorDeTexto(tester, find.text('No aceptada')),
        colorDeTexto(tester, find.text('Cancelada')),
      );
    });
  });

  group('ColoresTema.acentoFuerte', () {
    Future<Color> acentoBajo(WidgetTester tester, ThemeData tema) async {
      late Color color;
      await tester.pumpWidget(
        MaterialApp(
          theme: tema,
          home: Builder(
            builder: (context) {
              color = ColoresTema.acentoFuerte(context);
              return const SizedBox();
            },
          ),
        ),
      );
      return color;
    }

    testWidgets('light is primaryStrong', (tester) async {
      expect(await acentoBajo(tester, AppTheme.light), AppColors.primaryStrong);
    });

    testWidgets('dark is primaryHover', (tester) async {
      expect(await acentoBajo(tester, AppTheme.dark), AppColors.primaryHover);
    });
  });
}
