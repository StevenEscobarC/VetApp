import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vetapp/core/theme/app_colors.dart';
import 'package:vetapp/core/theme/app_theme.dart';
import 'package:vetapp/core/widgets/status/app_inicial.dart';
import 'package:vetapp/features/clinic/presentation/providers/clinica_providers.dart';
import 'package:vetapp/features/directory/domain/clinica_directorio.dart';
import 'package:vetapp/features/directory/presentation/widgets/clinica_directorio_card.dart';
import 'package:vetapp/features/directory/presentation/widgets/logo_clinica_directorio.dart';

import 'helpers/contraste.dart';

const _calificada = ClinicaDirectorio(
  id: 'c1',
  nombre: 'Clínica Sol',
  ciudad: 'Medellín',
  direccion: 'Calle 1',
  telefono: '',
  calificacion: 4.6,
  numResenas: 12,
);

const _sinResenas = ClinicaDirectorio(
  id: 'c2',
  nombre: 'Clínica Sol',
  ciudad: 'Medellín',
  direccion: 'Calle 1',
  telefono: '',
);

Widget _app(
  Widget child, {
  List<Override> overrides = const [],
  bool oscuro = false,
  double escala = 1,
}) {
  return ProviderScope(
    retry: (retryCount, error) => null,
    overrides: overrides,
    child: MaterialApp(
      theme: oscuro ? AppTheme.dark : AppTheme.light,
      home: Builder(
        builder: (context) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(escala)),
          child: Scaffold(
            body: ListView(padding: EdgeInsets.zero, children: [child]),
          ),
        ),
      ),
    ),
  );
}

void main() {
  group('LogoClinicaDirectorio', () {
    testWidgets('sin logoPath muestra la inicial y ninguna imagen', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(const LogoClinicaDirectorio(nombre: 'Clínica Sol')),
      );
      expect(find.byType(AppInicial), findsOneWidget);
      expect(find.text('C'), findsOneWidget);
      expect(find.byType(CachedNetworkImage), findsNothing);
    });

    testWidgets('si la URL firmada falla muestra la inicial, sin error', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          const LogoClinicaDirectorio(nombre: 'Sol', logoPath: 'c1/logo.jpg'),
          overrides: [
            clinicaLogoUrlProvider.overrideWith(
              (ref, path) => Future<String>.error(Exception('x')),
            ),
          ],
        ),
      );
      await tester.pump();
      await tester.pump();
      expect(find.byType(AppInicial), findsOneWidget);
      expect(find.byType(CachedNetworkImage), findsNothing);
      expect(find.byIcon(Icons.broken_image), findsNothing);
      expect(find.byIcon(Icons.error_outline), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('con URL firmada pinta la imagen de red de 48', (tester) async {
      await tester.pumpWidget(
        _app(
          const Align(
            alignment: Alignment.centerLeft,
            child: LogoClinicaDirectorio(
              nombre: 'Sol',
              logoPath: 'c1/logo.jpg',
            ),
          ),
          overrides: [
            clinicaLogoUrlProvider.overrideWith(
              (ref, path) async => 'https://example.test/logo',
            ),
          ],
        ),
      );
      await tester.pump();
      await tester.pump();
      expect(find.byType(CachedNetworkImage), findsOneWidget);
      expect(
        tester.getSize(find.byType(LogoClinicaDirectorio)),
        const Size(48, 48),
      );
      expect(tester.takeException(), isNull);
    });
  });

  group('ClinicaDirectorioCard', () {
    testWidgets('calificada: 4,6, (12) y estrella en acentoFuerte', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(ClinicaDirectorioCard(clinica: _calificada, onTap: () {})),
      );
      expect(find.text('Clínica Sol'), findsOneWidget);
      expect(find.text('Medellín'), findsOneWidget);
      expect(find.byIcon(Icons.location_on_outlined), findsOneWidget);
      expect(find.text('4,6'), findsOneWidget);
      expect(find.text('(12)'), findsOneWidget);
      expect(find.byIcon(Icons.chevron_right), findsOneWidget);
      final estrellas = find.byIcon(Icons.star_rounded);
      expect(estrellas, findsOneWidget);
      expect(tester.widget<Icon>(estrellas).color, AppColors.primaryStrong);
      expect(find.text('Sin reseñas'), findsNothing);
    });

    testWidgets('sin calificación muestra "Sin reseñas" y sin estrella', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(ClinicaDirectorioCard(clinica: _sinResenas, onTap: () {})),
      );
      expect(find.text('Sin reseñas'), findsOneWidget);
      expect(find.byIcon(Icons.star_rounded), findsNothing);
    });

    testWidgets('un solo nodo botón con la etiqueta completa', (tester) async {
      final semantica = tester.ensureSemantics();
      await tester.pumpWidget(
        _app(
          Column(
            children: [
              ClinicaDirectorioCard(clinica: _calificada, onTap: () {}),
              ClinicaDirectorioCard(clinica: _sinResenas, onTap: () {}),
            ],
          ),
        ),
      );
      final conResenas = find.bySemanticsLabel(
        'Clínica Sol, Medellín, calificación 4,6 de 5, 12 reseñas. '
        'Abre el detalle',
      );
      expect(conResenas, findsOneWidget);
      expect(
        tester.getSemantics(conResenas),
        isSemantics(isButton: true, hasTapAction: true),
      );
      expect(
        find.bySemanticsLabel(
          'Clínica Sol, Medellín, sin reseñas. Abre el detalle',
        ),
        findsOneWidget,
      );
      semantica.dispose();
    });

    testWidgets('el toque llama onTap y la tarjeta mide al menos 80', (
      tester,
    ) async {
      var toques = 0;
      await tester.pumpWidget(
        _app(
          ClinicaDirectorioCard(clinica: _calificada, onTap: () => toques++),
        ),
      );
      expect(
        tester.getSize(find.byType(ClinicaDirectorioCard)).height,
        greaterThanOrEqualTo(80),
      );
      await tester.tap(find.byType(ClinicaDirectorioCard));
      expect(toques, 1);
    });

    testWidgets('con texto 1.5x la calificación baja bajo la ciudad', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          ClinicaDirectorioCard(clinica: _calificada, onTap: () {}),
          escala: 1.5,
        ),
      );
      expect(tester.takeException(), isNull);
      final ciudad = tester.getRect(find.text('Medellín'));
      final nota = tester.getRect(find.text('4,6'));
      expect(nota.top, greaterThanOrEqualTo(ciudad.bottom));
    });

    testWidgets('con texto 1.0 la calificación queda a la derecha', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(ClinicaDirectorioCard(clinica: _calificada, onTap: () {})),
      );
      final ciudad = tester.getRect(find.text('Medellín'));
      final nota = tester.getRect(find.text('4,6'));
      expect(nota.left, greaterThan(ciudad.right));
    });

    testWidgets('oscuro: nombre y ciudad alcanzan AA sobre surfaceDark', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          ClinicaDirectorioCard(clinica: _calificada, onTap: () {}),
          oscuro: true,
        ),
      );
      expect(tester.takeException(), isNull);
      esperarContrasteAA(
        tester,
        find.text('Clínica Sol'),
        base: AppColors.surfaceDark,
      );
      esperarContrasteAA(
        tester,
        find.text('Medellín'),
        base: AppColors.surfaceDark,
      );
      expect(
        tester.widget<Icon>(find.byIcon(Icons.star_rounded)).color,
        AppColors.primaryHover,
      );
    });
  });
}
