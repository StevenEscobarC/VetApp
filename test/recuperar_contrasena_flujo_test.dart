import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vetapp/core/router/app_router.dart';
import 'package:vetapp/core/theme/app_theme.dart';
import 'package:vetapp/core/widgets/buttons/app_button.dart';
import 'package:vetapp/core/widgets/inputs/app_text_field.dart';
import 'package:vetapp/features/appointments/presentation/providers/citas_providers.dart';
import 'package:vetapp/features/appointments/presentation/providers/recordatorios_providers.dart';
import 'package:vetapp/features/auth/data/repositories/supabase_auth_repository.dart';
import 'package:vetapp/features/auth/presentation/providers/auth_providers.dart';
import 'package:vetapp/features/auth/presentation/screens/login_screen.dart';
import 'package:vetapp/features/auth/presentation/screens/reset_password_screen.dart';
import 'package:vetapp/features/inventory/presentation/providers/inventario_providers.dart';
import 'package:vetapp/main.dart';

import 'helpers/fake_auth.dart';
import 'helpers/fake_citas.dart';
import 'helpers/fake_gotrue.dart';
import 'helpers/fake_inicio.dart';
import 'helpers/fake_inventario.dart';
import 'helpers/fake_recordatorios.dart';

/// Recuperación de contraseña de punta a punta: router, notifier, repositorio
/// y cliente gotrue reales; solo el servidor es falso.

const _correo = 'ana@vetapp.co';
const _neutro =
    'Si hay una cuenta con $_correo, te llegará un código. Revisa también el '
    'correo no deseado.';

Widget _app(FakeGotrue servidor) {
  SharedPreferences.setMockInitialValues({});
  return ProviderScope(
    retry: (_, _) => null,
    overrides: [
      authRepositoryProvider.overrideWithValue(
        SupabaseAuthRepository(servidor.cliente),
      ),
      citaRepositoryProvider.overrideWithValue(FakeCitaRepository()),
      recordatoriosServiceProvider.overrideWithValue(
        FakeRecordatoriosService(),
      ),
      inventarioRepositoryProvider.overrideWithValue(
        FakeInventarioRepository(),
      ),
      ...inicioShellOverrides(),
      ...clienteShellOverrides(),
    ],
    child: const VetApp(),
  );
}

String _ubicacion(WidgetTester tester) => ProviderScope.containerOf(
  tester.element(find.byType(MaterialApp)),
).read(routerProvider).state.matchedLocation;

Finder _campo(String label) => find.descendant(
  of: find.widgetWithText(AppTextField, label),
  matching: find.byType(TextFormField),
);

Finder _boton(String label) => find.widgetWithText(AppButton, label);

Future<void> _tocar(WidgetTester tester, String label) async {
  await tester.ensureVisible(_boton(label));
  await tester.tap(_boton(label));
  await tester.pumpAndSettle();
}

void _pantalla(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

/// Desde el login hasta el segundo paso, con el correo ya enviado.
Future<void> _pedirCodigo(WidgetTester tester, FakeGotrue servidor) async {
  _pantalla(tester, const Size(500, 1600));
  await tester.pumpWidget(_app(servidor));
  await tester.pumpAndSettle();
  await _tocar(tester, 'Olvidé mi contraseña');
  expect(_ubicacion(tester), '/reset-password');
  await tester.enterText(_campo('Correo electrónico'), _correo);
  await _tocar(tester, 'Enviar código');
}

Future<void> _llenar(
  WidgetTester tester, {
  String? codigo = '123456',
  String clave = 'nueva-clave',
  String? repetir,
}) async {
  if (codigo != null) {
    await tester.enterText(_campo('Código del correo'), codigo);
  }
  await tester.enterText(_campo('Contraseña nueva'), clave);
  await tester.enterText(_campo('Repite la contraseña'), repetir ?? clave);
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
  await tester.pumpAndSettle();
}

void main() {
  for (final (rol, inicio) in [
    ('VETERINARIO', '/inicio'),
    ('CLIENTE', '/cliente'),
  ]) {
    group(rol, () {
      testWidgets('cambia la contraseña y entra a $inicio con la nueva', (
        tester,
      ) async {
        final servidor = FakeGotrue(rol: rol);
        final pausa = Completer<void>();
        servidor.esperas['/user'] = pausa.future;
        await _pedirCodigo(tester, servidor);
        expect(find.text(_neutro), findsOneWidget);

        await _llenar(tester);
        await tester.ensureVisible(_boton('Guardar contraseña'));
        await tester.tap(_boton('Guardar contraseña'));
        for (var i = 0; i < 10; i++) {
          await tester.pump(const Duration(milliseconds: 50));
        }
        // El código ya abrió sesión y updateUser sigue en vuelo.
        expect(servidor.veces('PUT /user'), 1);
        expect(servidor.cliente.auth.currentSession, isNotNull);
        expect(_ubicacion(tester), '/reset-password');
        expect(servidor.veces('GET /perfiles'), 0);

        pausa.complete();
        await tester.pumpAndSettle();
        expect(servidor.clave, 'nueva-clave');
        expect(_ubicacion(tester), inicio);
        expect(servidor.cliente.auth.currentSession, isNotNull);
        expect(
          servidor.cliente.auth.currentSession!.refreshToken,
          'refresco-password',
        );
      });

      testWidgets('clave rechazada: sigue en la pantalla, aun al volver a la '
          'app, y reintenta sin código', (tester) async {
        final servidor = FakeGotrue(rol: rol)
          ..fallar(
            '/user',
            FakeGotrue.error(
              422,
              'same_password',
              'New password should be different from the old password.',
            ),
          );
        await _pedirCodigo(tester, servidor);
        await _llenar(tester, clave: 'vieja-clave');
        await _tocar(tester, 'Guardar contraseña');

        expect(
          find.text('Elige una contraseña distinta de la anterior.'),
          findsOneWidget,
        );
        expect(_campo('Código del correo'), findsNothing);
        expect(_boton('Reenviar código'), findsNothing);
        await _reanudar(tester);
        expect(_ubicacion(tester), '/reset-password');

        await _llenar(tester, codigo: null);
        await _tocar(tester, 'Guardar contraseña');
        expect(_ubicacion(tester), inicio);
        expect(servidor.veces('POST /verify'), 1);
      });

      testWidgets('abandonar tras verificar cierra la sesión', (tester) async {
        final servidor = FakeGotrue(rol: rol)
          ..fallar('/user', http.ClientException('sin red'));
        await _pedirCodigo(tester, servidor);
        await _llenar(tester);
        await _tocar(tester, 'Guardar contraseña');
        expect(
          find.text('Sin conexión. Inténtalo de nuevo cuando tengas señal.'),
          findsOneWidget,
        );
        expect(servidor.cliente.auth.currentSession, isNotNull);

        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(find.byType(LoginScreen), findsOneWidget);
        expect(servidor.cliente.auth.currentSession, isNull);
        expect(servidor.veces('POST /logout'), 1);
        await _reanudar(tester);
        expect(find.byType(LoginScreen), findsOneWidget);
      });
    });
  }

  testWidgets('si la clave cambió pero no se pudo entrar, lo dice y lleva al '
      'login', (tester) async {
    final servidor = FakeGotrue()
      ..fallar('/token', http.ClientException('sin red'));
    await _pedirCodigo(tester, servidor);
    await _llenar(tester);
    await _tocar(tester, 'Guardar contraseña');
    expect(servidor.clave, 'nueva-clave');
    expect(find.text('Contraseña cambiada'), findsOneWidget);
    await _tocar(tester, 'Iniciar sesión');
    expect(find.byType(LoginScreen), findsOneWidget);
  });

  testWidgets('código malo: muestra el error y deja corregirlo', (
    tester,
  ) async {
    final servidor = FakeGotrue();
    await _pedirCodigo(tester, servidor);
    await _llenar(tester, codigo: '000000');
    await _tocar(tester, 'Guardar contraseña');
    expect(
      find.text('El código no es válido o ya venció. Revísalo o pide otro.'),
      findsOneWidget,
    );
    await _llenar(tester);
    await _tocar(tester, 'Guardar contraseña');
    expect(_ubicacion(tester), '/inicio');
  });

  testWidgets('valida antes de gastar el código', (tester) async {
    final servidor = FakeGotrue();
    await _pedirCodigo(tester, servidor);
    for (final (codigo, clave, repetir, mensaje) in [
      ('123', 'nueva-clave', null, 'Escribe el código completo del correo.'),
      (
        '123456',
        'corta',
        null,
        'La contraseña debe tener al menos 8 caracteres.',
      ),
      ('123456', 'nueva-clave', 'otra-clave', 'Las contraseñas no coinciden.'),
    ]) {
      await _llenar(tester, codigo: codigo, clave: clave, repetir: repetir);
      await _tocar(tester, 'Guardar contraseña');
      expect(find.text(mensaje), findsOneWidget);
    }
    expect(servidor.veces('POST /verify'), 0);
  });

  testWidgets('el código admite 10 dígitos y descarta espacios al pegar', (
    tester,
  ) async {
    final servidor = FakeGotrue()..codigo = '1234567890';
    await _pedirCodigo(tester, servidor);
    await _llenar(tester, codigo: ' 12345 67890 ');
    await _tocar(tester, 'Guardar contraseña');
    expect(_ubicacion(tester), '/inicio');
  });

  testWidgets('Reenviar código muestra la espera del servidor', (tester) async {
    final servidor = FakeGotrue();
    await _pedirCodigo(tester, servidor);
    servidor.fallar(
      '/recover',
      FakeGotrue.error(
        429,
        'over_email_send_rate_limit',
        'For security purposes, you can only request this after 57 seconds.',
      ),
    );
    await _tocar(tester, 'Reenviar código');
    expect(
      find.text('Espera 57 segundos antes de pedir otro correo.'),
      findsOneWidget,
    );
    await _tocar(tester, 'Reenviar código');
    expect(
      find.text('Listo. Usa el código del correo más reciente.'),
      findsOneWidget,
    );
    expect(servidor.veces('POST /recover'), 3);
  });

  testWidgets('primer paso con espera por cuenta: mismo mensaje neutro', (
    tester,
  ) async {
    final servidor = FakeGotrue()
      ..fallar(
        '/recover',
        FakeGotrue.error(
          429,
          'over_email_send_rate_limit',
          'For security purposes, you can only request this after 57 seconds.',
        ),
      );
    await _pedirCodigo(tester, servidor);
    expect(find.text(_neutro), findsOneWidget);
    expect(find.textContaining('Espera'), findsNothing);
  });

  testWidgets('primer paso: correo vacío y sin red se quedan en el paso 1', (
    tester,
  ) async {
    final servidor = FakeGotrue()
      ..fallar('/recover', http.ClientException('sin red'));
    _pantalla(tester, const Size(500, 1600));
    await tester.pumpWidget(_app(servidor));
    await tester.pumpAndSettle();
    await _tocar(tester, 'Olvidé mi contraseña');
    await _tocar(tester, 'Enviar código');
    expect(find.text('Ingresa tu correo.'), findsOneWidget);
    expect(servidor.peticiones, isEmpty);

    await tester.enterText(_campo('Correo electrónico'), _correo);
    await _tocar(tester, 'Enviar código');
    expect(
      find.text('Sin conexión. Inténtalo de nuevo cuando tengas señal.'),
      findsOneWidget,
    );
    expect(_boton('Enviar código'), findsOneWidget);
  });

  testWidgets('abrir la pantalla y volver sin tocar nada no falla', (
    tester,
  ) async {
    final servidor = FakeGotrue();
    _pantalla(tester, const Size(500, 1600));
    await tester.pumpWidget(_app(servidor));
    await tester.pumpAndSettle();
    await _tocar(tester, 'Olvidé mi contraseña');
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byType(LoginScreen), findsOneWidget);
    expect(servidor.peticiones, isEmpty);
  });

  testWidgets('Usar otro correo tras verificar cierra la sesión y vuelve al '
      'paso 1', (tester) async {
    final servidor = FakeGotrue()
      ..fallar('/user', http.ClientException('sin red'));
    await _pedirCodigo(tester, servidor);
    await _llenar(tester);
    await _tocar(tester, 'Guardar contraseña');
    await _tocar(tester, 'Usar otro correo');
    expect(servidor.cliente.auth.currentSession, isNull);
    expect(_boton('Enviar código'), findsOneWidget);
    expect(_ubicacion(tester), '/reset-password');
  });

  // El tema se pide dentro del test: google_fonts falla fuera de su zona.
  for (final nombre in ['claro', 'oscuro']) {
    testWidgets('320 px con letra al doble no se desborda ($nombre)', (
      tester,
    ) async {
      _pantalla(tester, const Size(320, 640));
      final servidor = FakeGotrue()
        ..fallar('/user', http.ClientException('sin red'));
      await tester.pumpWidget(
        ProviderScope(
          retry: (_, _) => null,
          overrides: [
            authRepositoryProvider.overrideWithValue(
              SupabaseAuthRepository(servidor.cliente),
            ),
          ],
          child: MaterialApp(
            theme: nombre == 'claro' ? AppTheme.light : AppTheme.dark,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: const TextScaler.linear(2)),
              child: child!,
            ),
            home: const ResetPasswordScreen(),
          ),
        ),
      );
      await tester.enterText(_campo('Correo electrónico'), _correo);
      await _tocar(tester, 'Enviar código');
      expect(tester.takeException(), isNull);
      await _llenar(tester, repetir: 'otra-clave');
      await _tocar(tester, 'Guardar contraseña');
      // El error queda junto al botón, no arriba fuera de la pantalla.
      final error = tester.getRect(find.text('Las contraseñas no coinciden.'));
      expect(error.top, greaterThanOrEqualTo(0));
      expect(error.bottom, lessThanOrEqualTo(640));

      await _llenar(tester);
      await _tocar(tester, 'Guardar contraseña');
      expect(find.textContaining('Tu código ya quedó'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
