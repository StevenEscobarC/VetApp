import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vetapp/core/router/app_router.dart';
import 'package:vetapp/features/home/presentation/app_shell.dart';
import 'package:vetapp/features/appointments/presentation/providers/citas_providers.dart';
import 'package:vetapp/features/appointments/presentation/providers/recordatorios_providers.dart';
import 'package:vetapp/features/auth/domain/auth_failure.dart';
import 'package:vetapp/features/auth/presentation/providers/auth_providers.dart';
import 'package:vetapp/features/auth/presentation/screens/login_screen.dart';
import 'package:vetapp/features/home/data/supabase_inicio_repository.dart';
import 'package:vetapp/features/inventory/presentation/providers/inventario_providers.dart';
import 'package:vetapp/main.dart';

import 'helpers/fake_auth.dart';
import 'helpers/fake_auth_repository.dart';
import 'helpers/fake_citas.dart';
import 'helpers/fake_inicio.dart';
import 'helpers/fake_inventario.dart';
import 'helpers/fake_recordatorios.dart';

/// QA F6, arranque en frío: con sesión guardada y sin señal el perfil falla
/// por red. El router debe dejar al usuario en /sin-perfil (mensaje con
/// 'Reintentar'), nunca mandarlo al login ni mostrar la barra del veterinario:
/// sin perfil no se sabe si es dueño (09-25, F-OFF).

final _inventario = [
  inventarioRepositoryProvider.overrideWithValue(FakeInventarioRepository()),
];

ProviderContainer _container(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(MaterialApp)));

String _ubicacion(WidgetTester tester) => _container(
  tester,
).read(routerProvider).routeInformationProvider.value.uri.path;

Duration? _sinReintento(int retryCount, Object error) => null;

/// [VetApp] con el [AuthProfileNotifier] real sobre un [FakeAuthRepository].
/// [retry] null deja el reintento automático de Riverpod, como en la app.
Widget _appConRepo(FakeAuthRepository repo, {Retry? retry = _sinReintento}) {
  SharedPreferences.setMockInitialValues({});
  return ProviderScope(
    retry: retry,
    overrides: [
      authRepositoryProvider.overrideWithValue(repo),
      citaRepositoryProvider.overrideWithValue(FakeCitaRepository()),
      recordatoriosServiceProvider.overrideWithValue(
        FakeRecordatoriosService(),
      ),
      ...inicioShellOverrides(),
      ...clienteShellOverrides(),
      ..._inventario,
    ],
    child: const VetApp(),
  );
}

void main() {
  testWidgets(
    'error de red sin perfil previo -> /sin-perfil, sin barra ni login',
    (tester) async {
      await tester.pumpWidget(
        appUnderTest(
          error: const SocketException('sin red'),
          overrides: _inventario,
        ),
      );
      await tester.pumpAndSettle();

      expect(_ubicacion(tester), '/sin-perfil');
      expect(find.byType(AppShell), findsNothing);
      expect(find.text(kMensajeSinConexionLectura), findsOneWidget);
      expect(find.text('Reintentar'), findsOneWidget);
      expect(find.byType(LoginScreen), findsNothing);
    },
  );

  testWidgets('error de build no de red también muestra la tarjeta de perfil', (
    tester,
  ) async {
    await tester.pumpWidget(
      appUnderTest(error: const AuthFailure('x'), overrides: _inventario),
    );
    await tester.pumpAndSettle();

    expect(_ubicacion(tester), '/sin-perfil');
    expect(find.text('No pudimos cargar tu perfil.'), findsOneWidget);
    expect(find.text('Reintentar'), findsOneWidget);
  });

  testWidgets('perfil null sigue yendo a /login', (tester) async {
    await tester.pumpWidget(appUnderTest(overrides: _inventario));
    await tester.pumpAndSettle();
    expect(_ubicacion(tester), '/login');
    expect(find.byType(LoginScreen), findsOneWidget);
  });

  testWidgets(
    'notifier real: arranque sin red queda en /sin-perfil y Reintentar '
    'con señal enruta normal (cliente -> /cliente)',
    (tester) async {
      final repo = FakeAuthRepository(
        errorPerfil: const SocketException('sin red'),
      );
      await tester.pumpWidget(_appConRepo(repo));
      await tester.pumpAndSettle();

      expect(_ubicacion(tester), '/sin-perfil');
      expect(find.byType(AppShell), findsNothing);
      expect(find.text(kMensajeSinConexionLectura), findsOneWidget);
      expect(find.byType(LoginScreen), findsNothing);
      expect(repo.signOutLlamadas, 0);

      repo
        ..errorPerfil = null
        ..perfil = clienteProfile;
      await tester.tap(find.text('Reintentar'));
      await tester.pumpAndSettle();

      expect(_ubicacion(tester), '/cliente');
      expect(repo.signOutLlamadas, 0);
    },
  );

  testWidgets(
    'con el reintento automático en curso, Reintentar está visible y funciona',
    (tester) async {
      final repo = FakeAuthRepository(
        errorPerfil: const SocketException('sin red'),
      );
      await tester.pumpWidget(_appConRepo(repo, retry: null));
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }

      expect(_ubicacion(tester), '/sin-perfil');
      expect(find.text('Reintentar'), findsOneWidget);

      repo
        ..errorPerfil = null
        ..perfil = clienteProfile;
      await tester.tap(find.text('Reintentar'));
      await tester.pumpAndSettle();
      expect(_ubicacion(tester), '/cliente');
    },
  );

  testWidgets('notifier real: Reintentar con señal deja al vet en /inicio', (
    tester,
  ) async {
    final repo = FakeAuthRepository(
      errorPerfil: const SocketException('sin red'),
    );
    await tester.pumpWidget(_appConRepo(repo));
    await tester.pumpAndSettle();
    expect(_ubicacion(tester), '/sin-perfil');

    repo.errorPerfil = null;
    await tester.tap(find.text('Reintentar'));
    await tester.pumpAndSettle();

    expect(_ubicacion(tester), '/inicio');
    expect(find.text(kMensajeSinConexionLectura), findsNothing);
    expect(find.text('Ana Ramírez'), findsWidgets);
  });
}
