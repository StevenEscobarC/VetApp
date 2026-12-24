import 'dart:ui' show Tristate;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vetapp/core/data/cliente_con_copia.dart';
import 'package:vetapp/core/data/clock_provider.dart';
import 'package:vetapp/core/data/supabase_client_provider.dart';
import 'package:vetapp/features/appointments/presentation/providers/citas_providers.dart';
import 'package:vetapp/features/auth/data/repositories/supabase_auth_repository.dart';
import 'package:vetapp/features/auth/presentation/providers/auth_providers.dart';
import 'package:vetapp/features/clients/presentation/providers/clientes_providers.dart';
import 'package:vetapp/features/clinic/presentation/providers/clinica_providers.dart';
import 'package:vetapp/features/clinical_history/presentation/providers/consultas_providers.dart';
import 'package:vetapp/features/offline/data/cola_local.dart';
import 'package:vetapp/features/offline/data/envio_pendientes.dart';
import 'package:vetapp/features/offline/domain/registro_pendiente.dart';
import 'package:vetapp/features/offline/presentation/providers/descarga_providers.dart';
import 'package:vetapp/features/offline/presentation/providers/offline_providers.dart';
import 'package:vetapp/features/offline/presentation/providers/sincronizacion_provider.dart';
import 'package:vetapp/features/offline/presentation/screens/sin_conexion_screen.dart';
import 'package:vetapp/features/offline/presentation/widgets/aviso_conexion.dart';
import 'package:vetapp/features/patients/presentation/providers/mascotas_providers.dart';
import 'package:vetapp/features/team/presentation/providers/team_providers.dart';
import 'package:vetapp/features/vaccination/domain/entities/carne.dart';
import 'package:vetapp/features/vaccination/presentation/providers/vacuna_providers.dart';

import 'helpers/fake_auth.dart';
import 'helpers/fake_citas.dart';
import 'helpers/fake_clientes.dart';
import 'helpers/fake_clinica.dart';
import 'helpers/fake_consultas.dart';
import 'helpers/fake_mascotas.dart';
import 'helpers/fake_offline.dart';
import 'helpers/fake_plan.dart';
import 'helpers/fake_team.dart';
import 'helpers/fake_vacunas.dart';
import 'helpers/router_harness.dart';

final _ahora = DateTime.utc(2026, 12, 23, 15, 30);

RegistroPendiente _reg(String id, {String? error}) {
  final r = RegistroPendiente(
    id: id,
    rpc: 'registrar_consulta',
    params: {'p_mascota_id': 'm-1', 'p_id': id},
    titulo: 'Consulta de Rocky',
    creado: _ahora,
  );
  return error == null ? r : r.conError(error, fecha: false);
}

class _VacunasQueFallan extends FakeVacunaRepository {
  _VacunasQueFallan(this.fallos);

  int fallos;
  int resumenes = 0;

  @override
  Future<Carne> carne(String mascotaId) async => Carne(
    hoy: DateTime.utc(2026, 12, 23),
    mascotaId: mascotaId,
    mascotaNombre: 'Rocky',
    especie: 'perro',
    raza: '',
    duenoNombre: 'Ana',
    duenoTelefono: '',
    clinicaNombre: 'Clínica',
    clinicaCiudad: 'Bogotá',
    biologicos: const [],
    dosis: const [],
  );

  @override
  Future<ResumenVacunas> resumen() {
    resumenes++;
    if (fallos-- > 0) throw StateError('x');
    return super.resumen();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeCopiaLocal copia;
  late ClienteConCopia cliente;
  late FakeEnvio envio;
  late FakeConsultaRepository consultas;
  late _VacunasQueFallan vacunas;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    copia = FakeCopiaLocal();
    cliente = ClienteConCopia(
      MockClient((_) async => http.Response('[]', 200)),
      copia,
      usuarioId: () => 'vet-1',
    );
    envio = FakeEnvio();
    consultas = FakeConsultaRepository();
    vacunas = _VacunasQueFallan(0);
  });

  Future<void> guardar(List<RegistroPendiente> rs) async {
    final cola = ColaLocal(await SharedPreferences.getInstance(), 'vet-1');
    for (final r in rs) {
      await cola.guardar(r);
    }
  }

  List<Override> overrides({AuthProfile? perfil = vetProfile}) => [
    ...planOverrides(),
    authProfileProvider.overrideWith(
      () => FakeAuthProfileNotifier(profile: perfil),
    ),
    clockProvider.overrideWithValue(() => _ahora),
    copiaLocalProvider.overrideWithValue(copia),
    clienteConCopiaProvider.overrideWithValue(cliente),
    envioPendientesProvider.overrideWithValue(envio),
    consultaRepositoryProvider.overrideWithValue(consultas),
    mascotaRepositoryProvider.overrideWithValue(
      FakeMascotaRepository(mascotas: [mascotaRocky]),
    ),
    clienteRepositoryProvider.overrideWithValue(FakeClienteRepository()),
    citaRepositoryProvider.overrideWithValue(FakeCitaRepository()),
    vacunaRepositoryProvider.overrideWithValue(vacunas),
    teamRepositoryProvider.overrideWithValue(FakeTeamRepository()),
    clinicaRepositoryProvider.overrideWithValue(FakeClinicaRepository()),
  ];

  Future<void> abrir(WidgetTester tester, {double escala = 1}) async {
    tester.view.physicalSize = const Size(360, 1400);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = escala;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await tester.pumpWidget(
      routerHarness(
        initialLocation: '/',
        routes: [
          GoRoute(
            path: '/',
            builder: (_, _) =>
                const Scaffold(bottomNavigationBar: AvisoConexion()),
          ),
          GoRoute(
            path: rutaSinConexion,
            builder: (_, _) => const SinConexionScreen(),
          ),
        ],
        overrides: overrides(),
      ),
    );
    await tester.pumpAndSettle();
  }

  group('franja', () {
    testWidgets('con señal y al día no se ve', (tester) async {
      await abrir(tester);
      expect(find.byType(InkWell), findsNothing);
    });

    testWidgets('sin señal dice de cuándo son los datos y abre la pantalla', (
      tester,
    ) async {
      await guardar([_reg('a')]);
      await abrir(tester);
      expect(find.text('1 registro por subir'), findsOneWidget);
      cliente.estado.value = EstadoConexion(sinSenal: true, datosDe: _ahora);
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Sin conexión, datos del 23/12 10:30'),
        findsOneWidget,
      );
      await tester.tap(find.byType(InkWell));
      await tester.pumpAndSettle();
      expect(find.byType(SinConexionScreen), findsOneWidget);
    });

    testWidgets('avisa si el servidor rechazó uno', (tester) async {
      await guardar([_reg('a', error: 'x')]);
      await abrir(tester);
      expect(find.text('1 sin poder subir'), findsOneWidget);
    });
  });

  group('Trabajo sin conexión', () {
    Future<void> irA(WidgetTester tester, {double escala = 1}) async {
      await abrir(tester, escala: escala);
      GoRouter.of(tester.element(find.byType(Scaffold))).go(rutaSinConexion);
      await tester.pumpAndSettle();
    }

    testWidgets('guarda todo y deja la fecha', (tester) async {
      await irA(tester);
      expect(
        find.text('Aún no has guardado todos tus pacientes.'),
        findsOneWidget,
      );
      expect(find.text('Todo está al día.'), findsOneWidget);
      await tester.tap(find.text('Guardar en este celular'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Última vez: 23/12 10:30'), findsOneWidget);
      expect(copia.datos.keys, ['descarga_vet-1']);
    });

    testWidgets('si algo falla lo dice y no marca la descarga', (tester) async {
      consultas = FakeConsultaRepository(error: StateError('x'));
      await irA(tester);
      await tester.tap(find.text('Guardar en este celular'));
      await tester.pumpAndSettle();
      expect(find.textContaining('sin guardar'), findsOneWidget);
      expect(copia.datos, isEmpty);
    });

    testWidgets('descartar pide confirmar', (tester) async {
      await guardar([_reg('a', error: 'No tienes permiso.')]);
      await irA(tester);
      expect(find.text('No tienes permiso.'), findsOneWidget);
      await tester.tap(find.text('Descartar'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Conservar'));
      await tester.pumpAndSettle();
      expect(find.text('Consulta de Rocky'), findsOneWidget);
      await tester.tap(find.text('Descartar'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Descartar').last);
      await tester.pumpAndSettle();
      expect(find.text('Todo está al día.'), findsOneWidget);
      expect(envio.enviados, isEmpty);
    });

    testWidgets('subir ahora sin señal lo explica y no pierde nada', (
      tester,
    ) async {
      envio = FakeEnvio([const Aplazado()]);
      await guardar([_reg('a')]);
      await irA(tester);
      await tester.tap(find.text('Subir ahora'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Todavía no pudimos subirlo'), findsOneWidget);
      expect(find.text('Consulta de Rocky'), findsOneWidget);
      await tester.tap(find.text('Subir ahora'));
      await tester.pumpAndSettle();
      expect(find.text('Todo está al día.'), findsOneWidget);
    });

    testWidgets('letra al 200 % no se desborda', (tester) async {
      await guardar([_reg('a', error: 'No tienes permiso para esto.')]);
      await irA(tester, escala: 2);
      expect(tester.takeException(), isNull);
    });

    testWidgets('sin señal no deja iniciar la descarga', (tester) async {
      await irA(tester);
      cliente.estado.value = const EstadoConexion(sinSenal: true);
      await tester.pumpAndSettle();
      expect(
        tester
            .getSemantics(find.bySemanticsLabel('Guardar en este celular'))
            .flagsCollection
            .isEnabled,
        Tristate.isFalse,
      );
    });
  });

  group('sincronización', () {
    ProviderContainer contenedor({AuthProfile? perfil = vetProfile}) {
      final c = ProviderContainer(
        retry: (_, _) => null,
        overrides: overrides(perfil: perfil),
      );
      addTearDown(c.dispose);
      c.listen(sincronizacionOfflineProvider, (_, _) {});
      return c;
    }

    test('al abrir la app sube lo que quedó de antes', () async {
      await guardar([_reg('a')]);
      final c = contenedor();
      await pumpEventQueue();
      expect(envio.enviados.single.id, 'a');
      expect(c.read(pendientesProvider).value, isEmpty);
    });

    test('al volver la señal sube y relee la historia', () async {
      envio = FakeEnvio([const Aplazado()]);
      await guardar([_reg('a')]);
      final c = contenedor();
      cliente.estado.value = const EstadoConexion(sinSenal: true);
      await pumpEventQueue();
      expect(c.read(pendientesProvider).value, hasLength(1));
      cliente.estado.value = const EstadoConexion();
      await pumpEventQueue();
      expect(envio.enviados, hasLength(2));
      expect(c.read(pendientesProvider).value, isEmpty);
    });

    test(
      'al cerrar sesión borra la copia, pero no lo que falta subir',
      () async {
        envio = FakeEnvio([const Aplazado(), const Aplazado()]);
        await guardar([_reg('a')]);
        final c = contenedor();
        await pumpEventQueue();
        copia.datos['x'] = 'historia';
        await c.read(authProfileProvider.notifier).signOut();
        await pumpEventQueue();
        expect(copia.datos, isEmpty);
        final prefs = await SharedPreferences.getInstance();
        expect(ColaLocal(prefs, 'vet-1').leer(), hasLength(1));
      },
    );

    test('a quien retiran de la clínica se le borra la copia', () async {
      copia.datos['x'] = 'historia';
      contenedor(perfil: vetRetiradoProfile);
      await pumpEventQueue();
      expect(copia.datos, isEmpty);
    });

    test('un error al leer el perfil no borra la copia', () async {
      copia.datos['x'] = 'historia';
      final sin = ProviderContainer(
        retry: (_, _) => null,
        overrides: [
          copiaLocalProvider.overrideWithValue(copia),
          clienteConCopiaProvider.overrideWithValue(cliente),
          envioPendientesProvider.overrideWithValue(envio),
          authProfileProvider.overrideWith(
            () => FakeAuthProfileNotifier(error: Exception('red')),
          ),
        ],
      );
      addTearDown(sin.dispose);
      sin.listen(sincronizacionOfflineProvider, (_, _) {});
      await pumpEventQueue();
      expect(copia.datos, isNotEmpty);
    });

    test('una preparación incompleta se reintenta; una completa, no', () async {
      vacunas = _VacunasQueFallan(1);
      contenedor();
      await pumpEventQueue();
      expect(vacunas.resumenes, 1);
      for (var i = 0; i < 3; i++) {
        cliente.estado.value = const EstadoConexion(sinSenal: true);
        await pumpEventQueue();
        cliente.estado.value = const EstadoConexion();
        await pumpEventQueue();
      }
      // Falló, se reintentó con éxito y ya no volvió a bajar.
      expect(vacunas.resumenes, 2);
    });

    test('la descarga automática no se anuncia como completa', () async {
      final c = contenedor();
      await pumpEventQueue();
      expect((await c.read(descargaProvider.future)).ultima, isNull);
    });
  });
}
