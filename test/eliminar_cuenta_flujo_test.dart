import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vetapp/core/router/app_router.dart';
import 'package:vetapp/core/widgets/buttons/app_button.dart';
import 'package:vetapp/core/widgets/inputs/app_text_field.dart';
import 'package:vetapp/features/appointments/presentation/providers/citas_providers.dart';
import 'package:vetapp/features/appointments/presentation/providers/recordatorios_providers.dart';
import 'package:vetapp/features/auth/data/repositories/supabase_auth_repository.dart';
import 'package:vetapp/features/auth/data/repositories/supabase_cierre_repository.dart';
import 'package:vetapp/features/auth/presentation/providers/auth_providers.dart';
import 'package:vetapp/features/auth/presentation/providers/cierre_cuenta_providers.dart';
import 'package:vetapp/features/auth/presentation/providers/limpieza_local.dart';
import 'package:vetapp/features/inventory/presentation/providers/inventario_providers.dart';
import 'package:vetapp/main.dart';

import 'helpers/fake_auth.dart';
import 'helpers/fake_citas.dart';
import 'helpers/fake_gotrue.dart';
import 'helpers/fake_inicio.dart';
import 'helpers/fake_inventario.dart';
import 'helpers/fake_recordatorios.dart';

/// Eliminar la cuenta de punta a punta: router, notifier, repositorios y SDK
/// reales; solo el servidor es falso.

const _eliminar = '/rpc/eliminar_mi_cuenta';
const _funcion = '/functions/v1/borrar-acceso';

Widget _app(FakeGotrue servidor, FakeRecordatoriosService avisos) {
  SharedPreferences.setMockInitialValues({});
  return ProviderScope(
    retry: (_, _) => null,
    overrides: [
      authRepositoryProvider.overrideWithValue(
        SupabaseAuthRepository(servidor.cliente),
      ),
      cierreRepositoryProvider.overrideWithValue(
        SupabaseCierreRepository(servidor.cliente),
      ),
      vaciarCacheProvider.overrideWithValue(() async {}),
      citaRepositoryProvider.overrideWithValue(FakeCitaRepository()),
      recordatoriosServiceProvider.overrideWithValue(avisos),
      inventarioRepositoryProvider.overrideWithValue(
        FakeInventarioRepository(),
      ),
      ...inicioShellOverrides(),
      ...clienteShellOverrides(),
    ],
    child: const VetApp(),
  );
}

ProviderContainer _c(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(MaterialApp)));

String _ubicacion(WidgetTester tester) =>
    _c(tester).read(routerProvider).state.matchedLocation;

Finder _boton(String label) => find.widgetWithText(AppButton, label);

Finder _campo(String label) => find.descendant(
  of: find.widgetWithText(AppTextField, label),
  matching: find.byType(TextFormField),
);

Future<void> _tocar(WidgetTester tester, String label) async {
  await tester.ensureVisible(_boton(label));
  await tester.tap(_boton(label));
  await tester.pumpAndSettle();
}

/// Arranca la app con la sesión ya guardada.
Future<FakeRecordatoriosService> _conSesion(
  WidgetTester tester,
  FakeGotrue s,
) async {
  tester.view.physicalSize = const Size(500, 2600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await s.cliente.auth.signInWithPassword(
    email: 'ana@vetapp.co',
    password: s.clave,
  );
  s.peticiones.clear();
  final avisos = FakeRecordatoriosService();
  await tester.pumpWidget(_app(s, avisos));
  await tester.pumpAndSettle();
  return avisos;
}

Future<void> _abrirDesdePerfil(WidgetTester tester) async {
  _c(tester).read(routerProvider).go('/mas/perfil');
  await tester.pumpAndSettle();
  await _tocar(tester, 'Eliminar cuenta');
  expect(_ubicacion(tester), '/eliminar-cuenta');
}

Future<void> _confirmar(
  WidgetTester tester, {
  String clave = 'vieja-clave',
}) async {
  await tester.enterText(_campo('Contraseña'), clave);
  await tester.pump();
  await _tocar(tester, 'Eliminar mi cuenta');
}

Future<void> _reanudar(WidgetTester tester) async {
  for (final estado in [
    AppLifecycleState.inactive,
    AppLifecycleState.hidden,
    AppLifecycleState.paused,
    AppLifecycleState.hidden,
    AppLifecycleState.inactive,
    AppLifecycleState.resumed,
  ]) {
    tester.binding.handleAppLifecycleStateChanged(estado);
    await tester.pump();
  }
}

List<String> _cierre(FakeGotrue s) => [
  for (final p in s.peticiones)
    if (p.endsWith('/token') ||
        p.endsWith(_eliminar) ||
        p.endsWith(_funcion) ||
        p.endsWith('/logout'))
      p,
];

void _esperarEliminada(WidgetTester tester, FakeGotrue s) {
  expect(_ubicacion(tester), '/cuenta-eliminada');
  expect(find.text('Tu cuenta fue eliminada'), findsOneWidget);
  expect(s.cliente.auth.currentSession, isNull);
}

void main() {
  testWidgets('veterinario: contraseña mala, luego elimina y vuelve al login', (
    tester,
  ) async {
    final s = FakeGotrue();
    final avisos = await _conSesion(tester, s);
    await _abrirDesdePerfil(tester);

    await _confirmar(tester, clave: 'mala');
    expect(find.text('La contraseña no es correcta.'), findsOneWidget);
    expect(_ubicacion(tester), '/eliminar-cuenta');
    s.peticiones.clear();
    final cancelados = avisos.cancelarTodoLlamadas;

    await _confirmar(tester);
    expect(_cierre(s), [
      'POST /token',
      'POST $_eliminar',
      'POST $_funcion',
      'POST /logout',
    ]);
    expect(avisos.cancelarTodoLlamadas, greaterThan(cancelados));
    _esperarEliminada(tester, s);
    expect(find.textContaining('Nos faltó'), findsNothing);

    await _tocar(tester, 'Entendido');
    expect(_ubicacion(tester), '/login');
  });

  testWidgets('el ingreso repetido y reanudar no sacan de la pantalla', (
    tester,
  ) async {
    final s = FakeGotrue();
    await _conSesion(tester, s);
    await _abrirDesdePerfil(tester);
    final rpc = Completer<void>();
    s.esperas[_eliminar] = rpc.future;

    await tester.enterText(_campo('Contraseña'), 'vieja-clave');
    await tester.pump();
    await tester.tap(_boton('Eliminar mi cuenta'));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    // La base ya borró, pero la respuesta no ha llegado.
    s
      ..existe = false
      ..peticiones.clear();
    await _reanudar(tester);
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.text('Eliminar cuenta'), findsWidgets);
    expect(s.veces('GET /perfiles'), 0);
    expect(s.cliente.auth.currentSession, isNotNull);

    rpc.complete();
    await tester.pumpAndSettle();
    _esperarEliminada(tester, s);
  });

  testWidgets('una lectura del perfil anterior al envío no cierra la sesión', (
    tester,
  ) async {
    final s = FakeGotrue()..conRegistros = false;
    await _conSesion(tester, s);
    await _abrirDesdePerfil(tester);
    final lectura = Completer<void>();
    final rpc = Completer<void>();
    s.esperas['/perfiles'] = lectura.future;
    s.esperas[_eliminar] = rpc.future;
    await _reanudar(tester);
    await tester.enterText(_campo('Contraseña'), 'vieja-clave');
    await tester.pump();
    await tester.tap(_boton('Eliminar mi cuenta'));
    await tester.pump(const Duration(milliseconds: 50));
    s.existe = false;
    lectura.complete();
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(s.veces('POST /logout'), 0);
    expect(find.text('Eliminar cuenta'), findsWidgets);
    rpc.complete();
    await tester.pumpAndSettle();
    _esperarEliminada(tester, s);
  });

  testWidgets('dueño: desde Cuenta, borrado completo sin función', (
    tester,
  ) async {
    final s = FakeGotrue(rol: 'CLIENTE')
      ..caso = 'dueno'
      ..conRegistros = false;
    await _conSesion(tester, s);
    _c(tester).read(routerProvider).go('/cliente/cuenta');
    await tester.pumpAndSettle();
    await _tocar(tester, 'Eliminar cuenta');
    expect(_ubicacion(tester), '/cliente/cuenta/eliminar');
    await _confirmar(tester);
    expect(_cierre(s), ['POST /token', 'POST $_eliminar', 'POST /logout']);
    _esperarEliminada(tester, s);
  });

  testWidgets('veterinario retirado: entra desde acceso revocado y puede '
      'volver', (tester) async {
    final s = FakeGotrue()
      ..caso = 'retirado'
      ..activo = false;
    await _conSesion(tester, s);
    expect(_ubicacion(tester), '/acceso-revocado');
    await _tocar(tester, 'Eliminar cuenta');
    expect(_ubicacion(tester), '/eliminar-cuenta');
    await _reanudar(tester);
    await tester.pumpAndSettle();
    expect(_ubicacion(tester), '/eliminar-cuenta');
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(_ubicacion(tester), '/acceso-revocado');

    await _tocar(tester, 'Eliminar cuenta');
    await _confirmar(tester);
    _esperarEliminada(tester, s);
  });

  testWidgets('la función falla: queda eliminada y el próximo ingreso la '
      'repite', (tester) async {
    final s = FakeGotrue()
      ..fallar(_funcion, http.Response('{"error":"incompleto"}', 502));
    await _conSesion(tester, s);
    await _abrirDesdePerfil(tester);
    await _confirmar(tester);
    _esperarEliminada(tester, s);
    expect(find.textContaining('Nos faltó'), findsOneWidget);

    await _tocar(tester, 'Entendido');
    s.peticiones.clear();
    await tester.enterText(_campo('Correo electrónico'), 'ana@vetapp.co');
    await tester.enterText(_campo('Contraseña'), 'vieja-clave');
    await _tocar(tester, 'Iniciar sesión');
    expect(_cierre(s), ['POST /token', 'POST $_funcion', 'POST /logout']);
    _esperarEliminada(tester, s);
    expect(find.textContaining('Nos faltó'), findsNothing);
  });

  for (final rol in ['VETERINARIO', 'CLIENTE']) {
    testWidgets('sesión guardada de una cuenta cerrada ($rol): solo ve el '
        'aviso', (tester) async {
      final s = FakeGotrue(rol: rol)
        ..activo = false
        ..cerradaAt = '2026-12-22T15:00:00Z';
      final avisos = await _conSesion(tester, s);
      _esperarEliminada(tester, s);
      expect(_cierre(s), ['POST $_funcion', 'POST /logout']);
      // Programados en una ejecución anterior de la app.
      expect(avisos.cancelarTodoLlamadas, greaterThan(0));
      await _tocar(tester, 'Entendido');
      expect(_ubicacion(tester), '/login');
    });
  }

  for (final conRegistros in [true, false]) {
    testWidgets('respuesta perdida (con registros: $conRegistros): al '
        'recuperar la señal dice la verdad', (tester) async {
      final s = FakeGotrue()..conRegistros = conRegistros;
      await _conSesion(tester, s);
      await _abrirDesdePerfil(tester);
      s.respuestasPerdidas.add(_eliminar);
      final sinRed = http.ClientException('sin red');
      // Se lee una vez en el envío; el perfil tampoco responde.
      s
        ..fallar('/rpc/mi_cuenta_resumen', sinRed)
        ..fallar('/perfiles', sinRed);
      await tester.enterText(_campo('Contraseña'), 'vieja-clave');
      await tester.pump();
      await tester.tap(_boton('Eliminar mi cuenta'));
      await tester.pumpAndSettle();
      expect(find.text('No sabemos si se eliminó'), findsOneWidget);
      expect(_ubicacion(tester), '/eliminar-cuenta');
      await _reanudar(tester);
      await tester.pumpAndSettle();
      _esperarEliminada(tester, s);
      // Reintento interno de postgrest para la lectura que falló sin red.
      await tester.pump(const Duration(seconds: 1));
    });
  }

  testWidgets('fallo definitivo: sigue dentro y el perfil se relee', (
    tester,
  ) async {
    final s = FakeGotrue();
    await _conSesion(tester, s);
    await _abrirDesdePerfil(tester);
    s.fallar(_eliminar, FakeGotrue.errorSql('23503'));
    s.peticiones.clear();
    await _confirmar(tester);
    expect(find.textContaining('Sigue activa'), findsOneWidget);
    expect(_ubicacion(tester), '/eliminar-cuenta');
    expect(s.veces('GET /perfiles'), 1);
    expect(s.veces('POST /logout'), 0);
  });
}
