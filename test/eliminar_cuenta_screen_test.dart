import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vetapp/core/data/supabase_client_provider.dart';
import 'package:vetapp/core/theme/app_theme.dart';
import 'package:vetapp/core/utils/lanzador_externo.dart';
import 'package:vetapp/core/widgets/buttons/app_button.dart';
import 'package:vetapp/features/appointments/presentation/providers/recordatorios_providers.dart';
import 'package:vetapp/features/auth/domain/cierre_cuenta.dart';
import 'package:vetapp/features/auth/presentation/eliminar_cuenta_textos.dart';
import 'package:vetapp/features/auth/presentation/providers/auth_providers.dart';
import 'package:vetapp/features/auth/presentation/providers/cierre_cuenta_providers.dart';
import 'package:vetapp/features/auth/presentation/providers/limpieza_local.dart';
import 'package:vetapp/features/auth/presentation/screens/cuenta_eliminada_screen.dart';
import 'package:vetapp/features/auth/presentation/screens/eliminar_cuenta_screen.dart';
import 'package:vetapp/features/plan/presentation/providers/plan_providers.dart';

import 'helpers/fake_auth.dart';
import 'helpers/fake_cierre.dart';
import 'helpers/fake_offline.dart';
import 'helpers/fake_recordatorios.dart';
import 'helpers/fake_url_launcher.dart';
import 'helpers/router_harness.dart';

const _casos = {
  CasoCierre.dueno: ResumenCuenta(
    caso: CasoCierre.dueno,
    resenas: 2,
    veterinariasVinculadas: 1,
  ),
  CasoCierre.colega: ResumenCuenta(
    caso: CasoCierre.colega,
    clinica: 'Clínica Patitas',
    colegas: 2,
    misCitasFuturas: 3,
  ),
  CasoCierre.retirado: ResumenCuenta(caso: CasoCierre.retirado),
  CasoCierre.cierraClinica: ResumenCuenta(
    caso: CasoCierre.cierraClinica,
    clinica: 'Clínica Patitas',
    pacientes: 12,
  ),
  CasoCierre.adminUnico: ResumenCuenta(
    caso: CasoCierre.adminUnico,
    clinica: 'Clínica Patitas',
    colegas: 2,
  ),
};

List<Override> _overrides(FakeCierreRepository repo) {
  SharedPreferences.setMockInitialValues({});
  return [
    ...cierreOverrides(repo),
    authProfileProvider.overrideWith(
      () => FakeAuthProfileNotifier(profile: vetProfile),
    ),
    recordatoriosServiceProvider.overrideWithValue(FakeRecordatoriosService()),
    copiaLocalProvider.overrideWithValue(FakeCopiaLocal()),
  ];
}

Future<ProviderContainer> _abrir(
  WidgetTester tester,
  FakeCierreRepository repo,
) async {
  tester.view.physicalSize = const Size(500, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    routerHarness(
      initialLocation: '/',
      routes: [
        GoRoute(
          path: '/',
          builder: (context, _) => Scaffold(
            body: TextButton(
              onPressed: () => context.push('/e'),
              child: const Text('abrir'),
            ),
          ),
        ),
        GoRoute(path: '/e', builder: (_, _) => const EliminarCuentaScreen()),
        GoRoute(
          path: '/mas/equipo',
          builder: (_, _) => const Scaffold(body: Text('equipo')),
        ),
      ],
      overrides: _overrides(repo),
    ),
  );
  await tester.tap(find.text('abrir'));
  await tester.pumpAndSettle();
  return ProviderScope.containerOf(tester.element(find.byType(Scaffold).last));
}

final _boton = find.widgetWithText(AppButton, 'Eliminar mi cuenta');

bool _activo(WidgetTester tester) =>
    tester.widget<AppButton>(_boton).onPressed != null;

Future<void> _enviar(WidgetTester tester) async {
  await tester.enterText(find.byType(TextFormField), 'mi-clave');
  await tester.pump();
  await tester.tap(_boton);
  await tester.pumpAndSettle();
}

void main() {
  group('textos', () {
    String texto(CasoCierre c) => bloquesCierre(
      _casos[c]!,
    ).expand((b) => [b.titulo, ...b.puntos]).join('\n');

    test('nunca usan la palabra vetada ni números de teléfono', () {
      for (final c in _casos.keys) {
        expect(texto(c).toLowerCase(), isNot(contains('factura')));
        expect(texto(c), isNot(matches(RegExp(r'\d{7}'))));
      }
    });

    test('dueño: reseñas, vínculos, archivo de la clínica y citas', () {
      final t = texto(CasoCierre.dueno);
      expect(t, contains('Tus 2 reseñas.'));
      expect(t, contains('Tu vínculo con 1 veterinaria.'));
      expect(t, contains('hacen parte de su archivo'));
      expect(t, contains('Las citas ya aceptadas siguen en pie'));
    });

    test('colega: autoría y destino de las citas; sin citas no se dice', () {
      final t = texto(CasoCierre.colega);
      expect(t, contains('Tu nombre y tu matrícula siguen como autor'));
      expect(t, contains('Tus 3 citas futuras pasan a otro veterinario'));
      expect(t, contains('le quedan a él'));
      expect(
        bloquesCierre(
          const ResumenCuenta(caso: CasoCierre.colega, misCitasFuturas: 1),
        ).expand((b) => b.puntos).join(),
        allOf(contains('Tu cita futura pasa'), contains('le queda a él')),
      );
      expect(
        bloquesCierre(
          const ResumenCuenta(caso: CasoCierre.colega),
        ).expand((b) => b.puntos).join(),
        isNot(contains('futura')),
      );
    });

    test('cierre de clínica: pacientes, 30 días, soporte y PDF', () {
      final t = texto(CasoCierre.cierraClinica);
      expect(t, contains('12 pacientes'));
      expect(t, contains('Qué se conserva 30 días'));
      expect(t, contains('enlaces públicos del carné dejan de abrir'));
      expect(t, contains('escríbele a soporte'));
      expect(t, contains('soporte borra los datos de la clínica para siempre'));
      expect(t, contains('Guarda en PDF'));
      expect(t, isNot(contains('Si la clínica está vacía')));
    });
  });

  testWidgets('el botón espera la contraseña', (tester) async {
    final repo = FakeCierreRepository(_casos[CasoCierre.colega]!);
    await _abrir(tester, repo);
    expect(_activo(tester), isFalse);
    await tester.enterText(find.byType(TextFormField), 'x');
    await tester.pump();
    expect(_activo(tester), isTrue);
  });

  testWidgets('cerrar la clínica exige además la casilla', (tester) async {
    final repo = FakeCierreRepository(_casos[CasoCierre.cierraClinica]!);
    await _abrir(tester, repo);
    await tester.enterText(find.byType(TextFormField), 'mi-clave');
    await tester.pump();
    expect(_activo(tester), isFalse);
    await tester.tap(find.byType(CheckboxListTile));
    await tester.pump();
    expect(_activo(tester), isTrue);
    await tester.tap(_boton);
    await tester.pumpAndSettle();
    expect(repo.eliminaciones, [(password: 'mi-clave', cerrarClinica: true)]);
  });

  testWidgets('la contraseña se muestra y se oculta', (tester) async {
    await _abrir(tester, FakeCierreRepository());
    bool oculta() =>
        tester.widget<EditableText>(find.byType(EditableText)).obscureText;
    expect(oculta(), isTrue);
    await tester.tap(find.text('Mostrar contraseña'));
    await tester.pump();
    expect(oculta(), isFalse);
    await tester.tap(find.text('Ocultar contraseña'));
    await tester.pump();
    expect(oculta(), isTrue);
  });

  testWidgets('único administrador: sin formulario, va a Equipo', (
    tester,
  ) async {
    await _abrir(tester, FakeCierreRepository(_casos[CasoCierre.adminUnico]!));
    expect(find.byType(TextFormField), findsNothing);
    expect(_boton, findsNothing);
    await tester.tap(find.text('Ir a Equipo'));
    await tester.pumpAndSettle();
    expect(find.text('equipo'), findsOneWidget);
  });

  testWidgets('enviando: un solo envío y atrás no sale', (tester) async {
    final envio = Completer<void>();
    final repo = FakeCierreRepository()..retener = envio.future;
    final c = await _abrir(tester, repo);
    await tester.enterText(find.byType(TextFormField), 'mi-clave');
    await tester.pump();
    await tester.tap(_boton);
    await tester.tap(_boton, warnIfMissed: false);
    await tester.pump();
    await tester.binding.handlePopRoute();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(EliminarCuentaScreen), findsOneWidget);
    expect(repo.eliminaciones, hasLength(1));

    envio.complete();
    await tester.pump();
    await tester.pump();
    expect(c.read(cierreCuentaProvider).fase, FaseCierre.eliminada);
  });

  testWidgets('contraseña mala: mensaje anunciado y se puede reintentar', (
    tester,
  ) async {
    final repo = FakeCierreRepository()
      ..errorEliminar = const CierreFailure(
        'La contraseña no es correcta.',
        MotivoCierre.contrasena,
      );
    final c = await _abrir(tester, repo);
    await _enviar(tester);
    final aviso = find.text('La contraseña no es correcta.');
    expect(
      tester.getSemantics(aviso),
      isSemantics(label: 'La contraseña no es correcta.', isLiveRegion: true),
    );
    expect(c.read(cierreCuentaProvider).fase, FaseCierre.ninguna);
    expect(_activo(tester), isTrue);
  });

  testWidgets('CU001 pide escribir otra vez la contraseña', (tester) async {
    final repo = FakeCierreRepository()
      ..errorEliminar = const CierreFailure(
        'Escribe de nuevo tu contraseña para continuar.',
        MotivoCierre.contrasenaReciente,
      );
    await _abrir(tester, repo);
    await _enviar(tester);
    expect(
      find.text('Escribe de nuevo tu contraseña para continuar.'),
      findsOneWidget,
    );
    expect(_activo(tester), isFalse);
  });

  testWidgets('CU003: relee el resumen y pide la casilla', (tester) async {
    final repo = FakeCierreRepository(_casos[CasoCierre.colega]!)
      ..errorEliminar = const CierreFailure(
        'Ahora eres el único veterinario.',
        MotivoCierre.cierraClinica,
      );
    await _abrir(tester, repo);
    repo.resumenActual = _casos[CasoCierre.cierraClinica]!;
    await _enviar(tester);
    expect(find.text('Ahora eres el único veterinario.'), findsOneWidget);
    expect(find.byType(CheckboxListTile), findsOneWidget);
    expect(_activo(tester), isFalse);
  });

  testWidgets('CU002: relee el resumen y manda a Equipo', (tester) async {
    final repo = FakeCierreRepository(_casos[CasoCierre.colega]!)
      ..errorEliminar = const CierreFailure('x', MotivoCierre.adminUnico);
    await _abrir(tester, repo);
    repo.resumenActual = _casos[CasoCierre.adminUnico]!;
    await _enviar(tester);
    expect(find.text('Ir a Equipo'), findsOneWidget);
    expect(_boton, findsNothing);
  });

  testWidgets('respuesta perdida: no afirma nada y deja comprobar', (
    tester,
  ) async {
    final repo = FakeCierreRepository()
      ..errorEliminar = const CierreFailure(
        'No sabemos.',
        MotivoCierre.incierto,
      );
    final c = await _abrir(tester, repo);
    await _enviar(tester);
    expect(find.text('No sabemos si se eliminó'), findsOneWidget);
    expect(_boton, findsNothing);
    await tester.tap(find.text('Comprobar'));
    await tester.pump();
    await tester.pump();
    expect(repo.comprobaciones, 1);
    expect(c.read(cierreCuentaProvider).fase, FaseCierre.eliminada);
  });

  testWidgets('tras un intento sin confirmar, reintentar pregunta primero', (
    tester,
  ) async {
    final repo = FakeCierreRepository()
      ..errorEliminar = const CierreFailure('x', MotivoCierre.sigueActiva);
    final c = await _abrir(tester, repo);
    await _enviar(tester);
    // El primer envío sí terminó, pero después de preguntar.
    await tester.tap(_boton);
    await tester.pump();
    await tester.pump();
    expect(repo.comprobaciones, 1);
    expect(repo.eliminaciones, hasLength(1));
    expect(c.read(cierreCuentaProvider).fase, FaseCierre.eliminada);
  });

  testWidgets('sin conexión al abrir: mensaje y reintento', (tester) async {
    final repo = FakeCierreRepository()
      ..errorResumen = const CierreFailure(
        'Sin conexión.',
        MotivoCierre.sinConexion,
      );
    await _abrir(tester, repo);
    expect(find.text('Sin conexión.'), findsOneWidget);
    repo.errorResumen = null;
    await tester.tap(find.text('Reintentar'));
    await tester.pumpAndSettle();
    expect(_boton, findsOneWidget);
  });

  testWidgets('una cuenta ya cerrada termina sin pedir nada', (tester) async {
    final repo = FakeCierreRepository(
      const ResumenCuenta(caso: CasoCierre.cerrada),
    );
    tester.view.physicalSize = const Size(500, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      routerHarness(
        initialLocation: '/',
        routes: [
          GoRoute(path: '/', builder: (_, _) => const EliminarCuentaScreen()),
        ],
        overrides: _overrides(repo),
      ),
    );
    for (var i = 0; i < 5; i++) {
      await tester.pump();
    }
    expect(repo.pasos, ['quitarAcceso', 'cerrarSesion']);
  });

  test('limpieza: recordatorios, preferencias de la cuenta y caché', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({
      'aviso_directorio_descartado_cli-1': true,
      'otra_app': 'se queda',
      'por_subir_user-1_a': '{}',
      'por_subir_user-2_b': '{}',
    });
    final avisos = FakeRecordatoriosService();
    final copia = FakeCopiaLocal()..datos['x'] = 'historia';
    var vaciadas = 0;
    final c = ProviderContainer(
      overrides: [
        recordatoriosServiceProvider.overrideWithValue(avisos),
        copiaLocalProvider.overrideWithValue(copia),
        vaciarCacheProvider.overrideWithValue(() async {
          vaciadas++;
          throw StateError('sin caché');
        }),
      ],
    );
    addTearDown(c.dispose);
    // Con los providers reales, por si alguien cambia el nombre de una clave.
    await c.read(anticipacionRecordatorioProvider.future);
    await c.read(anticipacionRecordatorioProvider.notifier).cambiar(15);

    await c.read(limpiezaLocalProvider)('user-1');

    expect(avisos.cancelarTodoLlamadas, 1);
    expect(vaciadas, 1);
    expect(copia.datos, isEmpty);
    expect(await c.read(anticipacionRecordatorioProvider.future), 60);
    expect((await SharedPreferences.getInstance()).getKeys(), {
      'otra_app',
      'por_subir_user-2_b',
    });
  });

  group('aviso final', () {
    Future<FakeLanzadorExterno> pump(
      WidgetTester tester,
      ResultadoCierre resultado, {
      bool acceso = true,
    }) async {
      final lanzador = FakeLanzadorExterno();
      final repo = FakeCierreRepository()..accesoQuitado = acceso;
      await tester.pumpWidget(
        routerHarness(
          initialLocation: '/',
          routes: [
            GoRoute(
              path: '/',
              builder: (_, _) => const CuentaEliminadaScreen(),
            ),
          ],
          overrides: [
            ..._overrides(repo),
            lanzadorExternoProvider.overrideWithValue(lanzador),
            soporteWhatsappProvider.overrideWithValue('570000000000'),
          ],
        ),
      );
      final c = ProviderScope.containerOf(
        tester.element(find.byType(CuentaEliminadaScreen)),
      );
      await tester.runAsync(
        () => c.read(cierreCuentaProvider.notifier).terminar(resultado),
      );
      await tester.pumpAndSettle();
      return lanzador;
    }

    testWidgets('eliminada del todo: sin función ni clínica', (tester) async {
      await pump(tester, const ResultadoCierre(accesoPendiente: false));
      expect(find.text('Tu cuenta fue eliminada'), findsOneWidget);
      expect(find.textContaining('Nos faltó'), findsNothing);
      expect(find.textContaining('clínica'), findsNothing);
      expect(find.text('Escribir a soporte'), findsNothing);
    });

    testWidgets('la función falló: sigue diciendo que se eliminó', (
      tester,
    ) async {
      await pump(
        tester,
        const ResultadoCierre(accesoPendiente: true),
        acceso: false,
      );
      expect(find.text('Tu cuenta fue eliminada'), findsOneWidget);
      expect(find.textContaining('Entra otra vez'), findsOneWidget);
    });

    testWidgets('clínica cerrada: plazo y contacto sin mostrar el número', (
      tester,
    ) async {
      final lanzador = await pump(
        tester,
        const ResultadoCierre(accesoPendiente: true, clinicaCerrada: true),
      );
      expect(find.textContaining('30 días'), findsOneWidget);
      expect(find.textContaining('57000'), findsNothing);
      await tester.ensureVisible(find.text('Escribir a soporte'));
      await tester.tap(find.text('Escribir a soporte'));
      await tester.pumpAndSettle();
      expect(lanzador.abiertos, hasLength(1));
    });
  });

  group('320 px con texto al doble', () {
    Future<void> pump(
      WidgetTester tester,
      Widget pantalla,
      FakeCierreRepository repo,
    ) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpWidget(
        ProviderScope(
          retry: (_, _) => null,
          overrides: _overrides(repo),
          child: MaterialApp(theme: AppTheme.light, home: pantalla),
        ),
      );
    }

    for (final e in _casos.entries) {
      testWidgets('${e.key.name} no desborda', (tester) async {
        final repo = FakeCierreRepository(e.value)
          ..errorEliminar = const CierreFailure('x', MotivoCierre.contrasena);
        await pump(tester, const EliminarCuentaScreen(), repo);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await tester.drag(
          find.byType(SingleChildScrollView),
          const Offset(0, -9000),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('error de carga y aviso final no desbordan', (tester) async {
      await pump(
        tester,
        const EliminarCuentaScreen(),
        FakeCierreRepository()
          ..errorResumen = const CierreFailure(
            'Sin conexión. Inténtalo de nuevo cuando tengas señal.',
            MotivoCierre.sinConexion,
          ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await pump(tester, const CuentaEliminadaScreen(), FakeCierreRepository());
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });
}
