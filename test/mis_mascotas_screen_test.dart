import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:vetapp/core/data/clock_provider.dart';
import 'package:vetapp/core/theme/app_theme.dart';
import 'package:vetapp/core/utils/formato_hora.dart';
import 'package:vetapp/core/utils/zona_bogota.dart';
import 'package:vetapp/core/widgets/status/app_bloque_error.dart';
import 'package:vetapp/features/client_portal/data/repositories/supabase_portal_cliente_repository.dart';
import 'package:vetapp/features/client_portal/domain/mis_mascotas.dart';
import 'package:vetapp/features/client_portal/domain/portal_failure.dart';
import 'package:vetapp/features/client_portal/presentation/screens/mis_mascotas_screen.dart';

import 'helpers/fake_portal_cliente.dart';

final _ahora = DateTime.utc(2026, 12, 2, 15);
final _hoy = diaBogota(_ahora);

ClinicaVinculada _clinica(
  String id,
  String nombre, {
  bool enDirectorio = true,
  bool? aceptaSolicitudes,
  String ciudad = 'Bogotá',
}) => ClinicaVinculada(
  id: id,
  nombre: nombre,
  ciudad: ciudad,
  telefono: '',
  enDirectorio: enDirectorio,
  aceptaSolicitudes: aceptaSolicitudes,
);

DateTime _nacidaHace(int anios) {
  final now = DateTime.now();
  return DateTime(
    now.year - anios,
    now.month,
    now.day,
  ).subtract(const Duration(days: 10));
}

MascotaCliente _luna() => MascotaCliente(
  id: 'm-luna',
  nombre: 'Luna',
  especie: 'perro',
  fechaNacimiento: _nacidaHace(3),
);

final _fechaSolicitud = deBogota(2026, 12, 10, 14);
final _fechaConfirmada = deBogota(2026, 12, 4, 15, 30);
final _fechaRechazo = deBogota(2026, 12, 1, 9);

CitaCliente _solicitada() => CitaCliente(
  id: 'c-sol',
  fechaHora: _fechaSolicitud,
  estado: 'solicitada',
  franjaPreferida: 'tarde',
  motivo: 'Vacuna',
  esSolicitud: true,
  nombresMascotas: const ['Luna'],
);

CitaCliente _confirmada() => CitaCliente(
  id: 'c-conf',
  fechaHora: _fechaConfirmada,
  estado: 'confirmada',
  motivo: 'Control',
  esSolicitud: false,
  nombresMascotas: const ['Luna'],
);

CitaCliente _rechazada({String? motivo}) => CitaCliente(
  id: 'c-rech-${motivo ?? 'x'}',
  fechaHora: _fechaRechazo,
  estado: 'cancelada',
  franjaPreferida: 'manana',
  motivo: 'Baño',
  motivoRechazo: motivo,
  esSolicitud: true,
  rechazada: true,
  nombresMascotas: const ['Luna'],
);

final _fechaVencida = deBogota(2026, 11, 30, 9);

CitaCliente _vencida() => CitaCliente(
  id: 'c-venc',
  fechaHora: _fechaVencida,
  estado: 'solicitada',
  franjaPreferida: 'manana',
  motivo: 'Desparasitar',
  esSolicitud: true,
  vencida: true,
  nombresMascotas: const ['Luna'],
);

GrupoMisMascotas _grupo(
  ClinicaVinculada clinica, {
  List<MascotaCliente>? mascotas,
  List<CitaCliente> citas = const [],
}) => GrupoMisMascotas(
  clinica: clinica,
  mascotas: mascotas ?? [_luna()],
  citas: citas,
);

Widget _stub(String texto) => Scaffold(body: Text(texto));

Widget _app(FakePortalClienteRepository repo, {ThemeData? tema}) {
  return ProviderScope(
    retry: (retryCount, error) => null,
    overrides: [
      ...portalOverrides(repo: repo),
      clockProvider.overrideWithValue(() => _ahora),
    ],
    child: MaterialApp.router(
      theme: tema ?? AppTheme.light,
      routerConfig: GoRouter(
        initialLocation: '/cliente/mascotas',
        routes: [
          GoRoute(path: '/cliente', builder: (_, _) => _stub('DIRECTORIO')),
          GoRoute(
            path: '/cliente/mascotas',
            builder: (_, _) => const MisMascotasScreen(),
          ),
          GoRoute(
            path: '/cliente/mascotas/:id/carne',
            builder: (_, s) => _stub('CARNE ${s.pathParameters['id']}'),
          ),
          GoRoute(
            path: '/cliente/clinica/:id',
            builder: (_, s) => _stub('CLINICA ${s.pathParameters['id']}'),
          ),
          GoRoute(
            path: '/cliente/clinica/:id/solicitar',
            builder: (_, s) => _stub('SOLICITAR ${s.pathParameters['id']}'),
          ),
          GoRoute(
            path: '/cliente/vincular',
            builder: (_, _) => _stub('VINCULAR'),
          ),
        ],
      ),
    ),
  );
}

Future<void> _pump(
  WidgetTester tester,
  FakePortalClienteRepository repo, {
  ThemeData? tema,
}) async {
  tester.view.physicalSize = const Size(800, 3000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(_app(repo, tema: tema));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('título y grupos ordenados A-Z sin tildes', (tester) async {
    final repo = FakePortalClienteRepository(
      grupos: [
        _grupo(_clinica('k-z', 'Veterinaria Zeta')),
        _grupo(_clinica('k-a', 'Clínica Árbol')),
      ],
    );
    await _pump(tester, repo);

    expect(find.text('Mis mascotas'), findsOneWidget);
    final arbol = tester.getTopLeft(find.text('Clínica Árbol')).dy;
    final zeta = tester.getTopLeft(find.text('Veterinaria Zeta')).dy;
    expect(arbol, lessThan(zeta));
  });

  testWidgets('tarjeta de mascota: especie · edad, Ver carné navega, sin '
      'edición ni menú', (tester) async {
    final repo = FakePortalClienteRepository(
      grupos: [_grupo(_clinica('k-1', 'Clínica Sol'))],
    );
    await _pump(tester, repo);

    expect(find.text('Luna'), findsOneWidget);
    expect(find.text('Perro · 3 años'), findsOneWidget);
    expect(find.text('Ver carné'), findsOneWidget);
    expect(find.byIcon(Icons.edit_outlined), findsNothing);
    expect(find.byIcon(Icons.more_vert), findsNothing);
    expect(find.byType(PopupMenuButton<String>), findsNothing);

    await tester.tap(find.text('Ver carné'));
    await tester.pumpAndSettle();
    expect(find.text('CARNE m-luna'), findsOneWidget);
  });

  testWidgets('sin edad conocida muestra solo la especie', (tester) async {
    final repo = FakePortalClienteRepository(
      grupos: [
        _grupo(
          _clinica('k-1', 'Clínica Sol'),
          mascotas: const [
            MascotaCliente(id: 'm-2', nombre: 'Michi', especie: 'gato'),
          ],
        ),
      ],
    );
    await _pump(tester, repo);
    expect(find.text('Gato'), findsOneWidget);
  });

  testWidgets('"Ver veterinaria" solo si recibe solicitudes y navega', (
    tester,
  ) async {
    final repo = FakePortalClienteRepository(
      grupos: [
        _grupo(_clinica('k-1', 'Clínica Sol', ciudad: 'Medellín')),
        _grupo(_clinica('k-2', 'Veterinaria Oculta', enDirectorio: false)),
      ],
    );
    await _pump(tester, repo);

    expect(find.text('Ver veterinaria'), findsOneWidget);
    expect(find.text('Medellín'), findsOneWidget);
    await tester.tap(find.text('Ver veterinaria'));
    await tester.pumpAndSettle();
    expect(find.text('CLINICA k-1'), findsOneWidget);
  });

  testWidgets('clínica oculta que recibe solicitudes: detalle y solicitud', (
    tester,
  ) async {
    final repo = FakePortalClienteRepository(
      grupos: [
        _grupo(
          _clinica(
            'k-2',
            'Veterinaria Oculta',
            enDirectorio: false,
            aceptaSolicitudes: true,
          ),
        ),
      ],
    );
    await _pump(tester, repo);

    await tester.tap(find.text('Agendar cita'));
    await tester.pumpAndSettle();
    expect(find.text('SOLICITAR k-2'), findsOneWidget);

    await _pump(tester, repo);
    await tester.tap(find.text('Ver veterinaria'));
    await tester.pumpAndSettle();
    expect(find.text('CLINICA k-2'), findsOneWidget);
  });

  testWidgets('con citas próximas también se puede agendar otra', (
    tester,
  ) async {
    final repo = FakePortalClienteRepository(
      grupos: [
        _grupo(_clinica('k-1', 'Clínica Sol'), citas: [_confirmada()]),
      ],
    );
    await _pump(tester, repo);

    expect(find.text('Luna · Control'), findsOneWidget);
    await tester.tap(find.text('Agendar cita'));
    await tester.pumpAndSettle();
    expect(find.text('SOLICITAR k-1'), findsOneWidget);
  });

  testWidgets('fila solicitada: día + franja, chip Solicitada, sin hora', (
    tester,
  ) async {
    final repo = FakePortalClienteRepository(
      grupos: [
        _grupo(_clinica('k-1', 'Clínica Sol'), citas: [_solicitada()]),
      ],
    );
    await _pump(tester, repo);

    expect(find.text('Próximas citas'), findsOneWidget);
    expect(find.text('Luna · Vacuna'), findsOneWidget);
    expect(
      find.text('${encabezadoDia(diaBogota(_fechaSolicitud), _hoy)} · Tarde'),
      findsOneWidget,
    );
    expect(find.text('Solicitada'), findsOneWidget);
    expect(find.textContaining('a. m.'), findsNothing);
    expect(find.textContaining('p. m.'), findsNothing);
  });

  testWidgets('fila confirmada: día + hora y chip Confirmada; no se toca', (
    tester,
  ) async {
    final repo = FakePortalClienteRepository(
      grupos: [
        _grupo(_clinica('k-1', 'Clínica Sol'), citas: [_confirmada()]),
      ],
    );
    await _pump(tester, repo);

    expect(
      find.text(
        '${encabezadoDia(diaBogota(_fechaConfirmada), _hoy)} · '
        '${hora12(aBogota(_fechaConfirmada))}',
      ),
      findsOneWidget,
    );
    expect(find.text('Confirmada'), findsOneWidget);

    await tester.tap(find.text('Luna · Control'));
    await tester.pumpAndSettle();
    expect(find.text('Mis mascotas'), findsOneWidget);
    expect(find.byIcon(Icons.edit_outlined), findsNothing);
  });

  testWidgets('solicitud rechazada: No aceptada y Motivo solo si lo hay', (
    tester,
  ) async {
    final repo = FakePortalClienteRepository(
      grupos: [
        _grupo(
          _clinica('k-1', 'Clínica Sol'),
          citas: [
            _rechazada(motivo: 'Sin agenda ese día'),
            _rechazada(),
          ],
        ),
      ],
    );
    await _pump(tester, repo);

    expect(find.text('No aceptada'), findsNWidgets(2));
    expect(find.text('Motivo: Sin agenda ese día'), findsOneWidget);
    expect(find.textContaining('Motivo:'), findsOneWidget);
    expect(
      find.text('${encabezadoDia(diaBogota(_fechaRechazo), _hoy)} · Mañana'),
      findsNWidgets(2),
    );
  });

  testWidgets('cita viva y solicitud vencida: ambas filas en el orden del '
      'servidor (09-24)', (tester) async {
    final repo = FakePortalClienteRepository(
      grupos: [
        _grupo(
          _clinica('k-1', 'Clínica Sol'),
          citas: [_confirmada(), _vencida()],
        ),
      ],
    );
    await _pump(tester, repo);

    expect(find.text('Confirmada'), findsOneWidget);
    expect(find.text('Vencida'), findsOneWidget);
    expect(
      find.text('Vencida sin respuesta. Si aún la necesitas, pide otra cita.'),
      findsOneWidget,
    );
    expect(
      find.text('${encabezadoDia(diaBogota(_fechaVencida), _hoy)} · Mañana'),
      findsOneWidget,
    );
    final viva = tester.getTopLeft(find.text('Luna · Control')).dy;
    final vencida = tester.getTopLeft(find.text('Luna · Desparasitar')).dy;
    expect(viva, lessThan(vencida));
  });

  testWidgets('grupo sin citas: texto vacío y "Agendar cita" solo si recibe '
      'solicitudes; sin mascotas: aviso', (tester) async {
    final repo = FakePortalClienteRepository(
      grupos: [
        _grupo(_clinica('k-1', 'Clínica Sol')),
        _grupo(
          _clinica('k-2', 'Veterinaria Oculta', enDirectorio: false),
          mascotas: const [],
        ),
      ],
    );
    await _pump(tester, repo);

    expect(
      find.text('No tienes citas próximas en esta veterinaria.'),
      findsNWidgets(2),
    );
    expect(find.text('Agendar cita'), findsOneWidget);
    expect(
      find.text('Tu veterinario aún no ha registrado mascotas a tu nombre.'),
      findsOneWidget,
    );

    await tester.tap(find.text('Agendar cita'));
    await tester.pumpAndSettle();
    expect(find.text('SOLICITAR k-1'), findsOneWidget);
  });

  testWidgets('vacío: copia exacta, Vincular empuja y Buscar va al '
      'directorio', (tester) async {
    final repo = FakePortalClienteRepository();
    await _pump(tester, repo);

    expect(find.text('Aún no ves tus mascotas aquí'), findsOneWidget);
    expect(
      find.text(
        'Pídele a tu veterinario el código de vinculación de 6 dígitos y '
        'escríbelo aquí.',
      ),
      findsOneWidget,
    );
    expect(find.text('Vincular otra veterinaria'), findsNothing);

    await tester.tap(find.text('Vincular con mi veterinario'));
    await tester.pumpAndSettle();
    expect(find.text('VINCULAR'), findsOneWidget);
  });

  testWidgets('vacío: "Buscar veterinarias" va al directorio', (tester) async {
    final repo = FakePortalClienteRepository();
    await _pump(tester, repo);

    await tester.tap(find.text('Buscar veterinarias'));
    await tester.pumpAndSettle();
    expect(find.text('DIRECTORIO'), findsOneWidget);
  });

  testWidgets('"Vincular otra veterinaria" al final empuja /cliente/vincular', (
    tester,
  ) async {
    final repo = FakePortalClienteRepository(
      grupos: [_grupo(_clinica('k-1', 'Clínica Sol'))],
    );
    await _pump(tester, repo);

    await tester.tap(find.text('Vincular otra veterinaria'));
    await tester.pumpAndSettle();
    expect(find.text('VINCULAR'), findsOneWidget);
  });

  testWidgets('cargando: esqueleto de un grupo con 2 mascotas', (tester) async {
    final bloqueo = Completer<void>();
    final repo = FakePortalClienteRepository(bloqueo: bloqueo);
    tester.view.physicalSize = const Size(800, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_app(repo));
    await tester.pump();

    final barra = find.byKey(const Key('esqueleto-grupo'));
    expect(barra, findsOneWidget);
    expect(tester.getSize(barra), const Size(160, 20));
    expect(find.byKey(const Key('esqueleto-mascota')), findsNWidgets(2));

    bloqueo.complete();
    await tester.pumpAndSettle();
  });

  testWidgets('error: AppBloqueError y Reintentar vuelve a leer', (
    tester,
  ) async {
    final repo = FakePortalClienteRepository(
      error: const PortalFailure(kErrorMisMascotas),
    );
    await _pump(tester, repo);

    expect(find.byType(AppBloqueError), findsOneWidget);
    expect(find.text('No pudimos cargar tus mascotas.'), findsOneWidget);
    expect(find.byIcon(Icons.error_outline), findsOneWidget);

    final antes = repo.llamadas.length;
    repo
      ..error = null
      ..grupos = [_grupo(_clinica('k-1', 'Clínica Sol'))];
    await tester.tap(find.text('Reintentar'));
    await tester.pumpAndSettle();

    expect(repo.llamadas.length, greaterThan(antes));
    expect(find.text('Clínica Sol'), findsOneWidget);
  });

  testWidgets('sin conexión: wifi_off y el texto offline', (tester) async {
    final repo = FakePortalClienteRepository(
      error: const PortalFailure(kMensajeSinConexionLectura, sinConexion: true),
    );
    await _pump(tester, repo);

    expect(find.byIcon(Icons.wifi_off), findsOneWidget);
    expect(find.text(kMensajeSinConexionLectura), findsOneWidget);
  });

  testWidgets('pull-to-refresh vuelve a leer', (tester) async {
    final repo = FakePortalClienteRepository(
      grupos: [_grupo(_clinica('k-1', 'Clínica Sol'))],
    );
    await _pump(tester, repo);
    final antes = repo.llamadas.length;

    // La vista de prueba mide 3000 px: el gesto debe superar su cuarto.
    await tester.fling(find.byType(ListView), const Offset(0, 1500), 1000);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();

    expect(repo.llamadas.length, greaterThan(antes));
  });

  testWidgets('tema oscuro sin excepciones', (tester) async {
    final repo = FakePortalClienteRepository(
      grupos: [
        _grupo(
          _clinica('k-1', 'Clínica Sol'),
          citas: [
            _solicitada(),
            _confirmada(),
            _rechazada(motivo: 'x'),
            _vencida(),
          ],
        ),
      ],
    );
    await _pump(tester, repo, tema: AppTheme.dark);
    expect(find.text('Clínica Sol'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
