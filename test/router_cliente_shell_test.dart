import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vetapp/core/router/app_router.dart';
import 'package:vetapp/features/client_portal/presentation/cliente_shell.dart';
import 'package:vetapp/features/client_portal/presentation/screens/cuenta_screen.dart';
import 'package:vetapp/features/client_portal/presentation/screens/mis_mascotas_screen.dart';
import 'package:vetapp/features/client_portal/presentation/screens/vincular_screen.dart';
import 'package:vetapp/features/clients/presentation/providers/clientes_providers.dart';
import 'package:vetapp/features/directory/domain/clinica_directorio.dart';
import 'package:vetapp/features/directory/presentation/screens/autores_bloqueados_screen.dart';
import 'package:vetapp/features/directory/presentation/screens/clinica_detalle_screen.dart';
import 'package:vetapp/features/directory/presentation/screens/directorio_screen.dart';
import 'package:vetapp/features/directory/presentation/screens/resenas_screen.dart';
import 'package:vetapp/features/directory/presentation/screens/solicitud_cita_screen.dart';
import 'package:vetapp/features/home/presentation/app_shell.dart';
import 'package:vetapp/features/inventory/presentation/providers/inventario_providers.dart';
import 'package:vetapp/features/vaccination/domain/entities/carne.dart';
import 'package:vetapp/features/vaccination/presentation/providers/vacuna_providers.dart';
import 'package:vetapp/features/vaccination/presentation/screens/carne_screen.dart';

import 'helpers/fake_auth.dart';
import 'helpers/fake_clientes.dart';
import 'helpers/fake_directorio.dart';
import 'helpers/fake_inventario.dart';
import 'helpers/fake_vacunas.dart';

const _c1 = ClinicaDirectorio(
  id: 'c1',
  nombre: 'Clínica Sol',
  ciudad: 'Bogotá',
  direccion: 'Calle 1',
  telefono: '',
);

FakeDirectorioRepository _directorio() => FakeDirectorioRepository(
  clinicas: [_c1],
  detalles: {'c1': const DetalleClinica(clinica: _c1, vinculado: false)},
);

final _carne = Carne(
  hoy: DateTime.utc(2026, 10, 2),
  mascotaId: 'm1',
  mascotaNombre: 'Luna',
  especie: 'perro',
  raza: '',
  duenoNombre: 'Carlos Pérez',
  duenoTelefono: '',
  clinicaNombre: 'Clínica Sol',
  clinicaCiudad: 'Bogotá',
  biologicos: const [],
  dosis: const [],
);

List<Override> _extra() => [
  inventarioRepositoryProvider.overrideWithValue(FakeInventarioRepository()),
  clienteRepositoryProvider.overrideWithValue(FakeClienteRepository()),
  clientesProvider.overrideWith(() => FakeClientesNotifier()),
  vacunaRepositoryProvider.overrideWithValue(
    FakeVacunaRepository(carnes: {'m1': _carne}),
  ),
];

ProviderContainer _container(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(MaterialApp)));

String _ubicacion(WidgetTester tester) => _container(
  tester,
).read(routerProvider).routeInformationProvider.value.uri.path;

void _ir(WidgetTester tester, String path) =>
    _container(tester).read(routerProvider).go(path);

void _empujar(WidgetTester tester, String path) =>
    _container(tester).read(routerProvider).push(path);

void _atras(WidgetTester tester) =>
    _container(tester).read(routerProvider).pop();

Future<void> _arrancar(WidgetTester tester, {required bool cliente}) async {
  await tester.pumpWidget(
    appUnderTest(
      profile: cliente ? clienteProfile : vetProfile,
      directorio: _directorio(),
      overrides: _extra(),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  group('CLIENTE', () {
    testWidgets('aterriza en /cliente con el directorio dentro del shell', (
      tester,
    ) async {
      await _arrancar(tester, cliente: true);

      expect(_ubicacion(tester), '/cliente');
      expect(find.byType(DirectorioScreen), findsOneWidget);
      expect(find.byType(ClienteShell), findsOneWidget);
      expect(find.byType(AppShell), findsNothing);
      expect(find.text('Clínica Sol'), findsOneWidget);
    });

    for (final (ruta, pantalla) in [
      ('/cliente/mascotas', MisMascotasScreen),
      ('/cliente/cuenta', CuentaScreen),
      ('/cliente/vincular', VincularScreen),
      ('/cliente/clinica/c1', ClinicaDetalleScreen),
    ]) {
      testWidgets('se queda en $ruta', (tester) async {
        await _arrancar(tester, cliente: true);

        _ir(tester, ruta);
        await tester.pumpAndSettle();
        expect(_ubicacion(tester), ruta);
        expect(find.byType(pantalla), findsOneWidget);
      });
    }

    testWidgets('/cliente/vincular es pantalla completa, fuera del shell', (
      tester,
    ) async {
      await _arrancar(tester, cliente: true);

      _ir(tester, '/cliente/vincular');
      await tester.pumpAndSettle();
      expect(find.byType(ClienteShell), findsNothing);
    });

    // W-01: las subpantallas tapan la barra (UI-SPEC §1).
    for (final (ruta, pantalla) in [
      ('/cliente/clinica/c1', ClinicaDetalleScreen),
      ('/cliente/clinica/c1/resenas', ResenasScreen),
      ('/cliente/clinica/c1/solicitar', SolicitudCitaScreen),
      ('/cliente/mascotas/m1/carne', CarneScreen),
      ('/cliente/bloqueados', AutoresBloqueadosScreen),
    ]) {
      testWidgets('$ruta es pantalla completa, fuera del shell', (
        tester,
      ) async {
        await _arrancar(tester, cliente: true);

        _ir(tester, ruta);
        await tester.pumpAndSettle();
        expect(_ubicacion(tester), ruta);
        expect(find.byType(pantalla), findsOneWidget);
        expect(find.byType(ClienteShell), findsNothing);
        expect(find.byType(NavigationBar), findsNothing);
      });
    }

    for (final (origen, raiz, destino) in [
      ('/cliente', DirectorioScreen, '/cliente/clinica/c1'),
      ('/cliente/mascotas', MisMascotasScreen, '/cliente/clinica/c1/solicitar'),
      ('/cliente/cuenta', CuentaScreen, '/cliente/clinica/c1'),
      ('/cliente/cuenta', CuentaScreen, '/cliente/bloqueados'),
    ]) {
      testWidgets('atrás desde $destino vuelve a $origen con la barra', (
        tester,
      ) async {
        await _arrancar(tester, cliente: true);
        _ir(tester, origen);
        await tester.pumpAndSettle();

        _empujar(tester, destino);
        await tester.pumpAndSettle();
        expect(find.byType(ClienteShell), findsNothing);

        _atras(tester);
        await tester.pumpAndSettle();
        expect(_ubicacion(tester), origen);
        expect(find.byType(raiz), findsOneWidget);
        expect(find.byType(ClienteShell), findsOneWidget);
        expect(find.byType(NavigationBar), findsOneWidget);
      });
    }

    testWidgets('el detalle muestra la clínica del fake', (tester) async {
      await _arrancar(tester, cliente: true);

      _ir(tester, '/cliente/clinica/c1');
      await tester.pumpAndSettle();
      expect(find.text('Clínica Sol'), findsWidgets);
    });

    for (final ruta in ['/clientes', '/inicio', '/agenda/solicitudes']) {
      testWidgets('$ruta lo devuelve a /cliente', (tester) async {
        await _arrancar(tester, cliente: true);

        _ir(tester, ruta);
        await tester.pumpAndSettle();
        expect(_ubicacion(tester), '/cliente');
        expect(find.byType(DirectorioScreen), findsOneWidget);
      });
    }

    testWidgets('el carné del dueño es de solo lectura', (tester) async {
      await _arrancar(tester, cliente: true);

      _ir(tester, '/cliente/mascotas/m1/carne');
      await tester.pumpAndSettle();
      expect(_ubicacion(tester), '/cliente/mascotas/m1/carne');
      final carne = tester.widget<CarneScreen>(find.byType(CarneScreen));
      expect(carne.soloLectura, isTrue);
      expect(find.text('Registrar dosis'), findsNothing);
    });

    testWidgets('las pestañas cambian de rama y el detalle tapa la barra', (
      tester,
    ) async {
      await _arrancar(tester, cliente: true);
      final barra = find.byType(NavigationBar);

      await tester.tap(
        find.descendant(of: barra, matching: find.text('Mis mascotas')),
      );
      await tester.pumpAndSettle();
      expect(_ubicacion(tester), '/cliente/mascotas');

      await tester.tap(
        find.descendant(of: barra, matching: find.text('Cuenta')),
      );
      await tester.pumpAndSettle();
      expect(_ubicacion(tester), '/cliente/cuenta');

      await tester.tap(
        find.descendant(of: barra, matching: find.text('Veterinarias')),
      );
      await tester.pumpAndSettle();
      expect(_ubicacion(tester), '/cliente');

      // `push` no cambia la URL reportada (optionURLReflectsImperativeAPIs).
      await tester.tap(find.text('Clínica Sol'));
      await tester.pumpAndSettle();
      expect(find.byType(ClinicaDetalleScreen), findsOneWidget);
      expect(barra, findsNothing);

      _atras(tester);
      await tester.pumpAndSettle();
      expect(_ubicacion(tester), '/cliente');
      expect(find.byType(ClinicaDetalleScreen), findsNothing);
      expect(barra, findsOneWidget);
    });
  });

  group('veterinario', () {
    for (final ruta in [
      '/cliente',
      '/cliente/mascotas',
      '/cliente/vincular',
      '/cliente/clinica/c1',
      '/cliente/mascotas/m1/carne',
    ]) {
      testWidgets('$ruta lo manda a /inicio', (tester) async {
        await _arrancar(tester, cliente: false);

        _ir(tester, ruta);
        await tester.pumpAndSettle();
        expect(_ubicacion(tester), '/inicio');
        expect(find.byType(ClienteShell), findsNothing);
      });
    }

    testWidgets('/clientes se queda en /clientes', (tester) async {
      await _arrancar(tester, cliente: false);

      _ir(tester, '/clientes');
      await tester.pumpAndSettle();
      expect(_ubicacion(tester), '/clientes');
      expect(find.byType(AppShell), findsOneWidget);
    });
  });
}
