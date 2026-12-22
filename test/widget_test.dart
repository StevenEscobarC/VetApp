import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vetapp/features/auth/presentation/providers/auth_providers.dart';

import 'helpers/fake_auth.dart';
import 'helpers/fake_auth_repository.dart';

void main() {
  testWidgets('sin sesión arranca en login', (WidgetTester tester) async {
    await tester.pumpWidget(appUnderTest());
    await tester.pumpAndSettle();

    expect(find.text('Bienvenido a VetApp'), findsOneWidget);
    expect(
      find.text('Gestiona tu clínica o cuida la salud de tus mascotas.'),
      findsOneWidget,
    );
    expect(find.text('Crear cuenta'), findsOneWidget);
    expect(find.text('Olvidé mi contraseña'), findsOneWidget);
  });

  testWidgets('veterinario aterriza en Inicio', (WidgetTester tester) async {
    await tester.pumpWidget(appUnderTest(profile: vetProfile));
    await tester.pumpAndSettle();

    expect(find.text('Hola,'), findsOneWidget);
    expect(find.text('Ana Ramírez'), findsOneWidget);
    expect(find.text('Clínica Patitas'), findsOneWidget);
    expect(find.byType(NavigationBar), findsOneWidget);
    final navigationBar = find.byType(NavigationBar);
    for (final label in ['Inicio', 'Pacientes', 'Agenda', 'Clientes', 'Más']) {
      expect(
        find.descendant(of: navigationBar, matching: find.text(label)),
        findsOneWidget,
      );
    }
    expect(find.text('Bienvenido a VetApp'), findsNothing);
  });

  testWidgets('cambiar de pestaña', (WidgetTester tester) async {
    await tester.pumpWidget(appUnderTest(profile: vetProfile));
    await tester.pumpAndSettle();

    final navigationBar = find.byType(NavigationBar);
    await tester.tap(
      find.descendant(of: navigationBar, matching: find.text('Agenda')),
    );
    await tester.pumpAndSettle();
    expect(
      find.descendant(of: find.byType(AppBar), matching: find.text('Agenda')),
      findsOneWidget,
    );
    expect(find.textContaining('Hoy, '), findsOneWidget);

    await tester.tap(
      find.descendant(of: navigationBar, matching: find.text('Inicio')),
    );
    await tester.pumpAndSettle();
    expect(find.text('Hola,'), findsOneWidget);
    expect(find.text('Ana Ramírez'), findsOneWidget);
  });

  testWidgets('cerrar sesión desde Más', (WidgetTester tester) async {
    await tester.pumpWidget(appUnderTest(profile: vetProfile));
    await tester.pumpAndSettle();

    final navigationBar = find.byType(NavigationBar);
    await tester.tap(
      find.descendant(of: navigationBar, matching: find.text('Más')),
    );
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Cerrar sesión'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cerrar sesión'));
    await tester.pumpAndSettle();

    expect(find.text('Bienvenido a VetApp'), findsOneWidget);
  });

  testWidgets('Más lista Recordatorios y abre su pantalla', (tester) async {
    await tester.pumpWidget(appUnderTest(profile: vetProfile));
    await tester.pumpAndSettle();

    await tester.tap(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('Más'),
      ),
    );
    await tester.pumpAndSettle();
    // La fila de Inventario empuja Recordatorios fuera de la vista inicial.
    await tester.ensureVisible(find.text('Recordatorios'));
    await tester.pumpAndSettle();
    expect(find.text('Recordatorios'), findsOneWidget);
    expect(find.text('1 hora antes'), findsOneWidget);

    await tester.tap(find.text('Recordatorios'));
    await tester.pumpAndSettle();
    expect(find.text('Avisarme antes de cada cita'), findsOneWidget);
  });

  testWidgets('cliente va a /cliente', (WidgetTester tester) async {
    await tester.pumpWidget(appUnderTest(profile: clienteProfile));
    await tester.pumpAndSettle();

    final navigationBar = find.byType(NavigationBar);
    expect(navigationBar, findsOneWidget);
    expect(
      find.descendant(
        of: navigationBar,
        matching: find.byType(NavigationDestination),
      ),
      findsNWidgets(3),
    );
    for (final label in ['Veterinarias', 'Mis mascotas', 'Cuenta']) {
      expect(
        find.descendant(of: navigationBar, matching: find.text(label)),
        findsOneWidget,
      );
    }
    // Título de la pestaña Veterinarias (además de su etiqueta en la barra).
    expect(find.text('Veterinarias'), findsNWidgets(2));
  });

  testWidgets('login muestra el bloque de marca', (WidgetTester tester) async {
    await tester.pumpWidget(appUnderTest());
    await tester.pumpAndSettle();

    expect(find.text('VetApp'), findsOneWidget);
    expect(
      find.text('Tu consultorio veterinario en el bolsillo'),
      findsOneWidget,
    );
  });

  testWidgets('crear cuenta navega y regresa a login', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(appUnderTest());
    await tester.pumpAndSettle();

    await tester.tap(find.text('Crear cuenta'));
    await tester.pumpAndSettle();
    expect(
      find.text('Solo necesitamos unos datos para comenzar.'),
      findsOneWidget,
    );

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Bienvenido a VetApp'), findsOneWidget);
  });

  testWidgets('olvidé mi contraseña navega a reset', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      appUnderTest(
        overrides: [
          authRepositoryProvider.overrideWithValue(FakeAuthRepository()),
        ],
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Olvidé mi contraseña'));
    await tester.pumpAndSettle();
    expect(find.text('Te enviaremos un código a tu correo.'), findsOneWidget);
  });

  testWidgets('iniciar sesión con campos vacíos muestra validación', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(appUnderTest());
    await tester.pumpAndSettle();

    await tester.tap(find.text('Iniciar sesión'));
    await tester.pumpAndSettle();

    expect(find.text('Ingresa tu correo y contraseña.'), findsOneWidget);
  });

  testWidgets('cliente cierra sesión', (WidgetTester tester) async {
    await tester.pumpWidget(appUnderTest(profile: clienteProfile));
    await tester.pumpAndSettle();

    await tester.tap(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('Cuenta'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Cerrar sesión'));
    await tester.tap(find.text('Cerrar sesión'));
    await tester.pumpAndSettle();

    expect(find.text('Bienvenido a VetApp'), findsOneWidget);
  });
}
