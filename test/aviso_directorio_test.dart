import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vetapp/core/theme/app_theme.dart';
import 'package:vetapp/features/auth/data/repositories/supabase_auth_repository.dart'
    show AuthProfile;
import 'package:vetapp/features/auth/presentation/providers/auth_providers.dart';
import 'package:vetapp/features/clinic/domain/clinica.dart';
import 'package:vetapp/features/clinic/domain/clinica_failure.dart';
import 'package:vetapp/features/clinic/presentation/providers/clinica_providers.dart';
import 'package:vetapp/features/clinic/presentation/widgets/aviso_directorio_card.dart';

import 'helpers/contraste.dart';
import 'helpers/fake_auth.dart';
import 'helpers/fake_clinica.dart';

const _titulo = 'Tu clínica no aparece en el directorio';

final _oculta = clinicaDePrueba.copyWith(visibleEnDirectorio: false);

Clinica _conId(String id) => Clinica(
  id: id,
  nombre: 'Veterinaria La Ceiba',
  ciudad: 'Cali',
  direccion: '',
  telefono: '',
  visibleEnDirectorio: false,
);

Widget _app({
  AuthProfile profile = vetAdminProfile,
  FakeClinicaRepository? repo,
  ThemeData? tema,
}) => ProviderScope(
  // Scope nuevo en cada pump: así "reabrir la app" no reutiliza estado.
  key: UniqueKey(),
  retry: (_, _) => null,
  overrides: [
    authProfileProvider.overrideWith(
      () => FakeAuthProfileNotifier(profile: profile),
    ),
    clinicaRepositoryProvider.overrideWithValue(
      repo ?? FakeClinicaRepository(clinica: _oculta),
    ),
  ],
  child: MaterialApp.router(
    theme: tema ?? AppTheme.light,
    routerConfig: GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) =>
              Scaffold(body: ListView(children: const [AvisoDirectorioCard()])),
        ),
        GoRoute(
          path: '/mas/clinica',
          builder: (_, _) => const Text('PANTALLA DATOS'),
        ),
      ],
    ),
  ),
);

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('administrador con la clínica oculta: ve la tarjeta y "Ver '
      'opciones" abre Datos de la clínica sin publicar nada', (tester) async {
    final repo = FakeClinicaRepository(clinica: _oculta);
    await tester.pumpWidget(_app(repo: repo));
    await tester.pumpAndSettle();

    expect(find.text(_titulo), findsOneWidget);
    expect(find.textContaining('teléfono y dirección'), findsOneWidget);

    await tester.tap(find.text('Ver opciones'));
    await tester.pumpAndSettle();
    expect(find.text('PANTALLA DATOS'), findsOneWidget);
    expect(repo.llamadasActualizar, isEmpty);
  });

  testWidgets('"Ahora no" la oculta y sigue oculta al reabrir la app', (
    tester,
  ) async {
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ahora no'));
    await tester.pumpAndSettle();
    expect(find.text(_titulo), findsNothing);

    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();
    expect(find.text(_titulo), findsNothing);
  });

  testWidgets('descartarla en una clínica no la descarta en otra', (
    tester,
  ) async {
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ahora no'));
    await tester.pumpAndSettle();

    const otra = '3f2b1c4d-0000-4000-8000-000000000002';
    await tester.pumpWidget(
      _app(repo: FakeClinicaRepository(clinica: _conId(otra))),
    );
    await tester.pumpAndSettle();
    expect(find.text(_titulo), findsOneWidget);
  });

  testWidgets('no aparece si la clínica ya es visible', (tester) async {
    await tester.pumpWidget(_app(repo: FakeClinicaRepository()));
    await tester.pumpAndSettle();
    expect(find.text(_titulo), findsNothing);
  });

  testWidgets('no aparece para un colega que no es administrador', (
    tester,
  ) async {
    await tester.pumpWidget(_app(profile: vetColegaProfile));
    await tester.pumpAndSettle();
    expect(find.text(_titulo), findsNothing);
  });

  testWidgets('no aparece ni lanza si falla la lectura de la clínica', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        repo: FakeClinicaRepository(
          clinica: _oculta,
          error: const ClinicaFailure('Sin conexión.'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text(_titulo), findsNothing);
    expect(tester.takeException(), isNull);
  });

  for (final oscuro in [false, true]) {
    testWidgets(
      'textos legibles en modo ${oscuro ? 'oscuro' : 'claro'}, sin desbordar a 320 de '
      'ancho con letra al doble',
      (tester) async {
        tester.view.physicalSize = const Size(320, 900);
        tester.view.devicePixelRatio = 1;
        tester.platformDispatcher.textScaleFactorTestValue = 2;
        addTearDown(tester.view.reset);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

        final tema = oscuro ? AppTheme.dark : AppTheme.light;
        await tester.pumpWidget(_app(tema: tema));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        final base = tema.scaffoldBackgroundColor;
        for (final f in [
          find.text(_titulo),
          find.textContaining('teléfono y dirección'),
          find.text('Ver opciones'),
          find.text('Ahora no'),
        ]) {
          esperarContrasteAA(tester, f, base: base);
        }
      },
    );
  }
}
