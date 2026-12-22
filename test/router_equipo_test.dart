import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vetapp/core/router/app_router.dart';
import 'package:vetapp/features/clinic/presentation/screens/datos_clinica_screen.dart';
import 'package:vetapp/features/directory/presentation/screens/autores_bloqueados_screen.dart';
import 'package:vetapp/features/directory/presentation/screens/resenas_screen.dart';
import 'package:vetapp/features/home/presentation/screens/inicio_screen.dart';
import 'package:vetapp/features/team/presentation/screens/acceso_revocado_screen.dart';

import 'package:vetapp/features/inventory/presentation/providers/inventario_providers.dart';

import 'helpers/fake_auth.dart';
import 'helpers/fake_inventario.dart';

final _inventario = [
  inventarioRepositoryProvider.overrideWithValue(FakeInventarioRepository()),
];

ProviderContainer _container(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(MaterialApp)));

String _ubicacion(WidgetTester tester) => _container(
  tester,
).read(routerProvider).routeInformationProvider.value.uri.path;

void _ir(WidgetTester tester, String path) =>
    _container(tester).read(routerProvider).go(path);

void main() {
  testWidgets('retired vet lands on /acceso-revocado and cannot leave', (
    tester,
  ) async {
    await tester.pumpWidget(appUnderTest(profile: vetRetiradoProfile, overrides: _inventario));
    await tester.pumpAndSettle();
    expect(find.byType(AccesoRevocadoScreen), findsOneWidget);
    expect(_ubicacion(tester), '/acceso-revocado');

    _ir(tester, '/agenda');
    await tester.pumpAndSettle();
    expect(_ubicacion(tester), '/acceso-revocado');
    expect(find.byType(AccesoRevocadoScreen), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
  });

  testWidgets('active vet never sees /acceso-revocado', (tester) async {
    await tester.pumpWidget(appUnderTest(profile: vetProfile, overrides: _inventario));
    await tester.pumpAndSettle();
    expect(_ubicacion(tester), '/inicio');

    _ir(tester, '/acceso-revocado');
    await tester.pumpAndSettle();
    expect(_ubicacion(tester), '/inicio');
    expect(find.byType(AccesoRevocadoScreen), findsNothing);
  });

  testWidgets('vet opens the clinic reviews and the blocked authors', (
    tester,
  ) async {
    await tester.pumpWidget(
      appUnderTest(profile: vetColegaProfile, overrides: _inventario),
    );
    await tester.pumpAndSettle();
    _ir(tester, '/mas/clinica/resenas');
    await tester.pumpAndSettle();
    expect(find.byType(ResenasScreen), findsOneWidget);
    _ir(tester, '/mas/perfil/bloqueados');
    await tester.pumpAndSettle();
    expect(find.byType(AutoresBloqueadosScreen), findsOneWidget);
  });

  // The directory notice on Inicio pushes /mas/clinica over another branch.
  testWidgets('reviews pushed from Inicio go back step by step', (
    tester,
  ) async {
    await tester.pumpWidget(
      appUnderTest(profile: vetProfile, overrides: _inventario),
    );
    await tester.pumpAndSettle();
    final router = _container(tester).read(routerProvider);
    router.push('/mas/clinica');
    await tester.pumpAndSettle();
    router.push('/mas/clinica/resenas');
    await tester.pumpAndSettle();
    expect(find.byType(ResenasScreen), findsOneWidget);
    router.pop();
    await tester.pumpAndSettle();
    expect(find.byType(DatosClinicaScreen), findsOneWidget);
    router.pop();
    await tester.pumpAndSettle();
    expect(find.byType(InicioScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('cliente keeps its /cliente redirect', (tester) async {
    await tester.pumpWidget(appUnderTest(profile: clienteProfile, overrides: _inventario));
    await tester.pumpAndSettle();
    expect(_ubicacion(tester), '/cliente');
    _ir(tester, '/acceso-revocado');
    await tester.pumpAndSettle();
    expect(_ubicacion(tester), '/cliente');
    _ir(tester, '/mas/clinica/resenas');
    await tester.pumpAndSettle();
    expect(_ubicacion(tester), '/cliente');
  });
}
