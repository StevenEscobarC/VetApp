import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:vetapp/core/data/clock_provider.dart';
import 'package:vetapp/core/theme/app_colors.dart';
import 'package:vetapp/core/theme/app_theme.dart';
import 'package:vetapp/core/utils/zona_bogota.dart';
import 'package:vetapp/features/appointments/domain/entities/cita.dart';
import 'package:vetapp/features/appointments/domain/cita_failure.dart';
import 'package:vetapp/features/appointments/domain/entities/solicitud_cita.dart';
import 'package:vetapp/features/appointments/presentation/widgets/solicitudes_aviso.dart';
import 'package:vetapp/features/home/presentation/widgets/accesos_rapidos.dart';
import 'package:vetapp/features/home/presentation/widgets/proximas_citas.dart';
import 'package:vetapp/features/team/domain/miembro.dart';
import 'package:vetapp/features/team/presentation/providers/team_providers.dart';

import 'package:vetapp/features/inventory/domain/entities/producto.dart';
import 'package:vetapp/features/inventory/presentation/providers/inventario_providers.dart';
import 'package:vetapp/core/widgets/buttons/app_button.dart';
import 'package:vetapp/features/auth/data/repositories/supabase_auth_repository.dart';
import 'package:vetapp/features/auth/domain/auth_failure.dart';
import 'package:vetapp/features/auth/presentation/providers/auth_providers.dart';
import 'package:vetapp/features/plan/domain/mi_plan.dart';
import 'package:vetapp/features/home/data/supabase_inicio_repository.dart'
    show kErrorResumenInicio, kMensajeSinConexionLectura;
import 'package:vetapp/features/home/domain/inicio_failure.dart';
import 'package:vetapp/features/home/presentation/providers/inicio_providers.dart'
    show kErrorProximasCitas;
import 'package:vetapp/features/home/domain/resumen_inicio.dart';
import 'package:vetapp/features/home/presentation/screens/inicio_screen.dart';
import 'package:vetapp/features/home/presentation/widgets/bloque_error.dart';
import 'package:vetapp/features/home/presentation/widgets/inicio_encabezado.dart';
import 'package:vetapp/features/home/presentation/widgets/metricas_mes.dart';
import 'package:vetapp/core/theme/app_spacing.dart';
import 'package:vetapp/core/widgets/app_bar/app_top_bar.dart';
import 'package:vetapp/features/plan/presentation/widgets/plan_banner.dart';
import 'package:vetapp/core/widgets/cards/app_card.dart';
import 'package:vetapp/features/patients/presentation/providers/mascota_foto_providers.dart';
import 'package:vetapp/features/patients/presentation/providers/mascotas_providers.dart';
import 'package:vetapp/features/vaccination/domain/entities/carne.dart';
import 'package:vetapp/features/vaccination/presentation/providers/vacuna_providers.dart';

import 'helpers/fake_inventario.dart';
import 'helpers/fake_auth.dart';
import 'helpers/fake_auth_repository.dart';
import 'helpers/fake_citas.dart';
import 'helpers/fake_clinica.dart';
import 'helpers/fake_fotos.dart';
import 'helpers/fake_inicio.dart';
import 'helpers/fake_mascotas.dart';
import 'helpers/fake_plan.dart';
import 'helpers/fake_vacunas.dart';
import 'helpers/router_harness.dart';

Widget _appUnderTest({
  AuthProfile? profile,
  Object? error,
  FakeVacunaRepository? vacunas,
  FakeInicioRepository? inicio,
  FakeInventarioRepository? inventario,
  FakeCitaRepository? citas,
  MiPlan? plan,
  ThemeData? tema,
  FakeAuthRepository? authRepo,
  FakeClinicaRepository? clinica,
}) {
  final routes = <RouteBase>[
    GoRoute(path: '/', builder: (_, _) => const InicioScreen()),
    GoRoute(
      path: '/vacunas',
      builder: (_, _) => const Text('PANTALLA VACUNAS'),
    ),
    GoRoute(path: '/cobros', builder: (_, _) => const Text('PANTALLA COBROS')),
    GoRoute(
      path: '/pacientes',
      builder: (_, _) => const Text('PANTALLA PACIENTES'),
    ),
    GoRoute(
      path: '/dosis/nueva',
      builder: (_, state) =>
          Text('DOSIS ${state.uri.queryParameters['mascotaId']}'),
    ),
    GoRoute(path: '/agenda', builder: (_, _) => const Text('PANTALLA AGENDA')),
    GoRoute(
      path: '/agenda/:id',
      builder: (_, state) => Text('DETALLE ${state.pathParameters['id']}'),
    ),
  ];
  final overrides = [
    ...planOverrides(plan: plan),
    // Con [authRepo] corre el AuthProfileNotifier real (QA F6).
    if (authRepo != null) ...[
      authRepositoryProvider.overrideWithValue(authRepo),
    ] else
      authProfileProvider.overrideWith(
        () => FakeAuthProfileNotifier(profile: profile, error: error),
      ),
    vacunaRepositoryProvider.overrideWithValue(
      vacunas ?? FakeVacunaRepository(),
    ),
    inventarioRepositoryProvider.overrideWithValue(
      inventario ?? FakeInventarioRepository(),
    ),
    mascotaRepositoryProvider.overrideWithValue(FakeMascotaRepository()),
    mascotaFotoDatasourceProvider.overrideWithValue(
      FakeMascotaFotoDatasource(),
    ),
    ...inicioOverrides(inicio: inicio, citas: citas, clinica: clinica),
    clockProvider.overrideWithValue(() => _ahora),
    esClinicaMultiVetProvider.overrideWithValue(false),
    miembrosActivosProvider.overrideWithValue(const <Miembro>[]),
    indicesColorVetProvider.overrideWithValue(const <String, int>{}),
  ];
  if (tema == null) {
    return routerHarness(
      initialLocation: '/',
      routes: routes,
      overrides: overrides,
    );
  }
  return ProviderScope(
    retry: (retryCount, error) => null,
    overrides: overrides,
    child: MaterialApp.router(
      theme: tema,
      routerConfig: GoRouter(initialLocation: '/', routes: routes),
    ),
  );
}

/// Lunes 16/11/2026 9:00 a. m. Bogotá.
final _ahora = DateTime.utc(2026, 11, 16, 14);

FakeCitaRepository _unaProxima({Object? error}) => FakeCitaRepository(
  error: error,
  citas: [
    Cita(
      id: 'cita-prox',
      clinicaId: 'cli-1',
      clienteId: 'c-maria',
      veterinarioId: 'vet-1',
      fechaHora: deBogota(2026, 11, 16, 10),
      duracionMin: 30,
      modalidad: ModalidadCita.consultorio,
      motivo: 'Control',
      estado: EstadoCita.confirmada,
      clienteNombre: 'María Pérez',
      mascotas: const [
        MascotaDeCita(id: 'm-luna', nombre: 'Luna', especie: 'perro'),
      ],
    ),
  ],
);

final _solicitud = SolicitudCita(
  id: 's-1',
  fechaPreferida: deBogota(2026, 11, 20, 14),
  franja: FranjaSolicitud.tarde,
  motivo: 'Control',
  recibidaEn: deBogota(2026, 11, 15, 10),
  clienteNombre: 'Rita Gómez',
  mascotas: const [
    MascotaDeCita(id: 'm-luna', nombre: 'Luna', especie: 'perro'),
  ],
  veterinarioId: 'vet-1',
);

void _alto(WidgetTester tester) {
  tester.view.physicalSize = const Size(400, 2400);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
}

const _conVacunas = ResumenVacunas(
  vencidas: 3,
  proximas: 5,
  ocultasAntiguas: 0,
);

FakeInicioRepository _inicio42() => FakeInicioRepository(
  resumenData: const ResumenInicio(
    consultasMes: 42,
    ingresosMes: 3849999,
    pacientesNuevos: 7,
  ),
);

int _resumenes(List<({String metodo, Map<String, Object?> args})> l) =>
    l.where((c) => c.metodo == 'resumen').length;

double _top(WidgetTester tester, Finder f) => tester.getTopLeft(f).dy;

void main() {
  _sinConexionTests();
  _avisoRefrescoTests();

  testWidgets('el aviso del directorio va al final y solo con la clínica '
      'oculta', (tester) async {
    const titulo = 'Tu clínica no aparece en el directorio';
    SharedPreferences.setMockInitialValues({});
    _alto(tester);
    await tester.pumpWidget(
      _appUnderTest(
        profile: vetProfile,
        vacunas: FakeVacunaRepository(resumenData: _conVacunas),
        clinica: FakeClinicaRepository(
          clinica: clinicaDePrueba.copyWith(visibleEnDirectorio: false),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text(titulo), findsOneWidget);
    expect(
      _top(tester, find.text(titulo)),
      greaterThan(_top(tester, find.text('Vacunas pendientes'))),
    );
  });

  group('solicitudes de cita en Inicio (I-4)', () {
    testWidgets('el aviso va tras el del plan y antes de las cifras, con el '
        'ancho de los demás bloques', (tester) async {
      _alto(tester);
      await tester.pumpWidget(
        _appUnderTest(
          profile: vetProfile,
          plan: planGratis,
          citas: FakeCitaRepository(solicitudesData: [_solicitud]),
        ),
      );
      await tester.pumpAndSettle();

      final aviso = find.descendant(
        of: find.byType(SolicitudesAviso),
        matching: find.byType(AppCard),
      );
      expect(find.text('1 solicitud de cita'), findsOneWidget);
      expect(
        _top(tester, aviso),
        greaterThan(tester.getBottomLeft(find.byType(PlanBanner)).dy),
      );
      expect(
        _top(tester, find.byType(MetricasMes)) -
            tester.getBottomLeft(aviso).dy,
        AppSpacing.lg,
      );
      expect(tester.getTopLeft(aviso).dx, AppSpacing.md);
      expect(tester.getSize(aviso).width, 400 - 2 * AppSpacing.md);
    });

    testWidgets('sin solicitudes, o si fallan, no deja hueco', (tester) async {
      _alto(tester);
      for (final citas in [
        FakeCitaRepository(),
        FakeCitaRepository(
          solicitudesData: [_solicitud],
          errorSolicitudes: const CitaFailure('x'),
        ),
      ]) {
        await tester.pumpWidget(const SizedBox());
        await tester.pumpWidget(
          _appUnderTest(profile: vetProfile, citas: citas),
        );
        await tester.pumpAndSettle();
        expect(find.textContaining('solicitud'), findsNothing);
        expect(
          _top(tester, find.byType(MetricasMes)) -
              tester.getBottomLeft(find.byType(InicioEncabezado)).dy,
          AppSpacing.lg,
        );
      }
    });

    testWidgets('deslizar Inicio relee las solicitudes', (tester) async {
      _alto(tester);
      final citas = FakeCitaRepository();
      await tester.pumpWidget(_appUnderTest(profile: vetProfile, citas: citas));
      await tester.pumpAndSettle();
      expect(find.text('1 solicitud de cita'), findsNothing);

      citas.solicitudesData.add(_solicitud);
      unawaited(
        tester
            .state<RefreshIndicatorState>(find.byType(RefreshIndicator))
            .show(),
      );
      await tester.pumpAndSettle();
      expect(find.text('1 solicitud de cita'), findsOneWidget);
    });
  });

  testWidgets('muestra nombre y clínica cuando hay perfil', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_appUnderTest(profile: vetProfile));
    await tester.pumpAndSettle();

    expect(find.text('Hola,'), findsOneWidget);
    expect(find.text('Ana Ramírez'), findsOneWidget);
    expect(find.text('Clínica Patitas'), findsOneWidget);
    expect(find.byType(AppTopBar), findsNothing);
  });

  testWidgets('muestra mensaje de sin clínica cuando clinicaNombre es null', (
    WidgetTester tester,
  ) async {
    const profile = AuthProfile(
      id: 'vet-2',
      nombre: 'Ana Ramírez',
      email: 'ana@vetapp.co',
      rol: 'VETERINARIO',
      telefono: '',
      clinicaId: null,
      clinicaNombre: null,
    );
    await tester.pumpWidget(_appUnderTest(profile: profile));
    await tester.pumpAndSettle();

    expect(find.text('Sin clínica asignada'), findsOneWidget);
  });

  testWidgets('muestra estado sin sesión cuando el perfil es null', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_appUnderTest(profile: null));
    await tester.pumpAndSettle();

    expect(find.text('Sin sesión activa'), findsOneWidget);
    expect(
      find.text('Vuelve a iniciar sesión para ver tu información.'),
      findsOneWidget,
    );
  });

  testWidgets('muestra mensaje de error cuando build lanza AuthFailure', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      _appUnderTest(error: const AuthFailure('No encontramos tu perfil.')),
    );
    await tester.pumpAndSettle();

    expect(find.text('No pudimos cargar tu perfil.'), findsOneWidget);
    expect(find.text('Reintentar'), findsOneWidget);
  });

  testWidgets('tarjeta Vacunas pendientes con conteos y navega a /vacunas', (
    tester,
  ) async {
    final vacunas = FakeVacunaRepository(
      resumenData: const ResumenVacunas(
        vencidas: 3,
        proximas: 5,
        ocultasAntiguas: 0,
      ),
    );
    _alto(tester);
    await tester.pumpWidget(
      _appUnderTest(profile: vetProfile, vacunas: vacunas),
    );
    await tester.pumpAndSettle();

    expect(find.text('Vacunas pendientes'), findsOneWidget);
    expect(find.text('3 vencidas'), findsOneWidget);
    expect(find.text('5 próximas'), findsOneWidget);

    await tester.tap(find.text('Vacunas pendientes'));
    await tester.pumpAndSettle();
    expect(find.text('PANTALLA VACUNAS'), findsOneWidget);
  });

  testWidgets('en Inicio la tarjeta de vacunas se oculta con 0/0', (
    tester,
  ) async {
    _alto(tester);
    await tester.pumpWidget(_appUnderTest(profile: vetProfile));
    await tester.pumpAndSettle();

    expect(find.text('Vacunas pendientes'), findsNothing);
    expect(find.text('Todo al día'), findsNothing);
  });

  testWidgets('error de la tarjeta muestra mensaje y Reintentar', (
    tester,
  ) async {
    _alto(tester);
    await tester.pumpWidget(
      _appUnderTest(
        profile: vetProfile,
        vacunas: FakeVacunaRepository(error: Exception('boom')),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('No pudimos cargar las vacunas.'), findsOneWidget);
    expect(find.text('Reintentar'), findsOneWidget);
  });

  testWidgets('acción Vacunar abre la hoja ¿A quién vacuna?', (tester) async {
    await tester.pumpWidget(_appUnderTest(profile: vetProfile));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Vacunar'));
    await tester.pumpAndSettle();

    expect(find.text('¿A quién vacuna?'), findsOneWidget);
    expect(find.text('Buscar mascota o dueño'), findsOneWidget);
  });

  testWidgets('el aviso de plan va debajo del saludo y arriba de las cifras', (
    tester,
  ) async {
    await tester.pumpWidget(
      _appUnderTest(profile: vetProfile, plan: planGratisAlTope),
    );
    await tester.pumpAndSettle();

    final aviso = find.text('Llegaste a los 50 pacientes');
    expect(aviso, findsOneWidget);
    expect(
      _top(tester, aviso),
      greaterThan(_top(tester, find.text('Ana Ramírez'))),
    );
    expect(_top(tester, aviso), lessThan(_top(tester, find.text('Consultas'))));
  });

  testWidgets('sin aviso de plan Inicio queda igual', (tester) async {
    await tester.pumpWidget(_appUnderTest(profile: vetProfile));
    await tester.pumpAndSettle();
    expect(find.text('Ver mi plan'), findsNothing);
  });

  group('solo lectura (colega sin plan vigente)', () {
    testWidgets('el acceso "Vacunar" muestra candado y abre la hoja de solo '
        'lectura en vez del buscador', (tester) async {
      final semantics = tester.ensureSemantics();
      _alto(tester);
      await tester.pumpWidget(
        _appUnderTest(profile: vetProfile, plan: planSoloLectura),
      );
      await tester.pumpAndSettle();

      final acceso = find.widgetWithText(AccesoRapido, 'Vacunar');
      expect(
        find.descendant(of: acceso, matching: find.byIcon(Icons.lock_outline)),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: acceso,
          matching: find.byIcon(Icons.vaccines_outlined),
        ),
        findsNothing,
      );
      expect(
        find.bySemanticsLabel('Vacunar, bloqueado, solo lectura'),
        findsOneWidget,
      );
      // Conserva su relleno.
      expect(
        tester.widget<AccesoRapido>(acceso).relleno,
        AppColors.primaryStrong,
      );

      await tester.ensureVisible(acceso);
      await tester.tap(acceso);
      await tester.pumpAndSettle();

      expect(find.text('¿A quién vacuna?'), findsNothing);
      // El aviso de Inicio y la hoja comparten el mismo título.
      expect(find.text('Tu cuenta está en solo lectura'), findsNWidgets(2));
      expect(find.text('Ahora no'), findsOneWidget);
      semantics.dispose();
    });

    testWidgets('el banner de solo lectura se muestra en Inicio', (
      tester,
    ) async {
      await tester.pumpWidget(
        _appUnderTest(profile: vetProfile, plan: planSoloLectura),
      );
      await tester.pumpAndSettle();

      expect(find.text('Tu cuenta está en solo lectura'), findsOneWidget);
    });

    testWidgets('con plan Beta el acceso "Vacunar" conserva el ícono y abre '
        'el buscador', (tester) async {
      await tester.pumpWidget(
        _appUnderTest(profile: vetProfile, plan: planBeta),
      );
      await tester.pumpAndSettle();

      final acceso = find.widgetWithText(AccesoRapido, 'Vacunar');
      expect(
        find.descendant(of: acceso, matching: find.byIcon(Icons.lock_outline)),
        findsNothing,
      );
      expect(
        find.descendant(
          of: acceso,
          matching: find.byIcon(Icons.vaccines_outlined),
        ),
        findsOneWidget,
      );
      await tester.tap(acceso);
      await tester.pumpAndSettle();
      expect(find.text('¿A quién vacuna?'), findsOneWidget);
    });
  });

  group('Inicio fase 8 (slice 1)', () {
    testWidgets('orden D-12: saludo, aviso, cifras, accesos, próximas, '
        'vacunas y stock', (tester) async {
      tester.view.physicalSize = const Size(400, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        _appUnderTest(
          profile: vetProfile,
          inicio: _inicio42(),
          vacunas: FakeVacunaRepository(resumenData: _conVacunas),
          inventario: FakeInventarioRepository(
            resumenData: const ResumenInventario(bajos: 2),
          ),
          citas: _unaProxima(),
          plan: planGratisAlTope,
        ),
      );
      await tester.pumpAndSettle();

      final orden = [
        find.byType(InicioEncabezado),
        find.text('Llegaste a los 50 pacientes'),
        find.byType(MetricasMes),
        find.byType(AccesosRapidos),
        find.byType(ProximasCitas),
        find.byType(ProximaCitaFila),
        find.text('Vacunas pendientes'),
        find.text('2 productos con stock bajo'),
      ];
      for (var i = 1; i < orden.length; i++) {
        expect(_top(tester, orden[i]), greaterThan(_top(tester, orden[i - 1])));
      }
      expect(find.text('42'), findsOneWidget);
      expect(find.text('\$ 3,8 M'), findsOneWidget);
      expect(find.text('7'), findsOneWidget);
    });

    testWidgets('sin aviso de plan el hueco saludo-cifras es exactamente lg', (
      tester,
    ) async {
      await tester.pumpWidget(
        _appUnderTest(profile: vetProfile, inicio: _inicio42()),
      );
      await tester.pumpAndSettle();

      final finEncabezado = tester
          .getBottomLeft(find.byType(InicioEncabezado))
          .dy;
      expect(
        _top(tester, find.byType(MetricasMes)) - finEncabezado,
        AppSpacing.lg,
      );
    });

    testWidgets('las cifras navegan igual en solo lectura (D-06)', (
      tester,
    ) async {
      await tester.pumpWidget(
        _appUnderTest(
          profile: vetProfile,
          plan: planSoloLectura,
          inicio: _inicio42(),
        ),
      );
      await tester.pumpAndSettle();
      // Las cifras no se bloquean: ningún candado dentro de ellas.
      expect(
        find.descendant(
          of: find.byType(MetricasMes),
          matching: find.byIcon(Icons.lock_outline),
        ),
        findsNothing,
      );
      await tester.tap(find.text('Ingresos'));
      await tester.pumpAndSettle();
      expect(find.text('PANTALLA COBROS'), findsOneWidget);
    });

    testWidgets('deslizar hacia abajo recarga resumen, vacunas y stock sin '
        'parpadeo de esqueleto', (tester) async {
      final inicio = _inicio42();
      final vacunas = FakeVacunaRepository(resumenData: _conVacunas);
      final inventario = FakeInventarioRepository(
        resumenData: const ResumenInventario(bajos: 2),
      );
      await tester.pumpWidget(
        _appUnderTest(
          profile: vetProfile,
          inicio: inicio,
          vacunas: vacunas,
          inventario: inventario,
        ),
      );
      await tester.pumpAndSettle();
      expect(inicio.llamadas, ['resumen']);
      final vacunasAntes = _resumenes(vacunas.llamadas);
      final stockAntes = _resumenes(inventario.llamadas);

      final bloqueo = Completer<void>();
      inicio.bloqueo = bloqueo;
      await tester.fling(find.byType(ListView), const Offset(0, 400), 1000);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));

      expect(inicio.llamadas, ['resumen', 'resumen']);
      // Las cifras viejas siguen a la vista mientras recarga.
      expect(find.text('42'), findsOneWidget);
      expect(find.byKey(const ValueKey('metrica-esqueleto')), findsNothing);

      bloqueo.complete();
      await tester.pumpAndSettle();
      expect(_resumenes(vacunas.llamadas), greaterThan(vacunasAntes));
      expect(_resumenes(inventario.llamadas), greaterThan(stockAntes));
      expect(find.byType(RefreshIndicator), findsOneWidget);
    });

    testWidgets('error del resumen: solo su bloque falla', (tester) async {
      await tester.pumpWidget(
        _appUnderTest(
          profile: vetProfile,
          inicio: FakeInicioRepository(
            error: const InicioFailure('No pudimos cargar el resumen del mes.'),
          ),
          vacunas: FakeVacunaRepository(resumenData: _conVacunas),
          citas: _unaProxima(),
        ),
      );
      _alto(tester);
      await tester.pumpAndSettle();

      expect(find.byType(BloqueError), findsOneWidget);
      expect(
        find.text('No pudimos cargar el resumen del mes.'),
        findsOneWidget,
      );
      expect(find.text('Ana Ramírez'), findsOneWidget);
      expect(find.byType(AccesosRapidos), findsOneWidget);
      // Las próximas citas siguen a la vista (aislamiento de bloques).
      expect(find.byType(ProximaCitaFila), findsOneWidget);
      expect(find.text('Vacunas pendientes'), findsOneWidget);
    });

    testWidgets('error de vacunas no oculta las cifras', (tester) async {
      _alto(tester);
      await tester.pumpWidget(
        _appUnderTest(
          profile: vetProfile,
          inicio: _inicio42(),
          vacunas: FakeVacunaRepository(error: Exception('boom')),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('No pudimos cargar las vacunas.'), findsOneWidget);
      expect(find.text('42'), findsOneWidget);
      expect(find.byType(BloqueError), findsNothing);
    });

    testWidgets('Reintentar del perfil vuelve a pedirlo', (tester) async {
      await tester.pumpWidget(
        _appUnderTest(error: const AuthFailure('No encontramos tu perfil.')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Reintentar'));
      await tester.pumpAndSettle();
      expect(find.text('No pudimos cargar tu perfil.'), findsOneWidget);
    });

    testWidgets('error de próximas citas: solo su bloque falla y las cifras '
        'siguen', (tester) async {
      _alto(tester);
      await tester.pumpWidget(
        _appUnderTest(
          profile: vetProfile,
          inicio: _inicio42(),
          citas: _unaProxima(error: Exception('boom')),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(BloqueError), findsOneWidget);
      expect(
        find.text('No pudimos cargar las próximas citas.'),
        findsOneWidget,
      );
      expect(find.text('42'), findsOneWidget);
      expect(find.byType(AccesosRapidos), findsOneWidget);
      expect(find.text('Ver agenda'), findsOneWidget);
    });

    testWidgets('no queda un botón Vacunar suelto (D-10)', (tester) async {
      _alto(tester);
      await tester.pumpWidget(_appUnderTest(profile: vetProfile));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(AppButton, 'Vacunar'), findsNothing);
      expect(find.widgetWithText(AccesoRapido, 'Vacunar'), findsOneWidget);
    });

    testWidgets('huecos lg antes de los accesos y de las próximas citas', (
      tester,
    ) async {
      _alto(tester);
      await tester.pumpWidget(
        _appUnderTest(profile: vetProfile, inicio: _inicio42()),
      );
      await tester.pumpAndSettle();
      expect(
        _top(tester, find.byType(AccesosRapidos)) -
            tester.getBottomLeft(find.byType(MetricasMes)).dy,
        AppSpacing.lg,
      );
      expect(
        _top(tester, find.byType(ProximasCitas)) -
            tester.getBottomLeft(find.byType(AccesosRapidos)).dy,
        AppSpacing.lg,
      );
    });

    testWidgets('deslizar hacia abajo también recarga las próximas citas', (
      tester,
    ) async {
      final citas = _unaProxima();
      await tester.pumpWidget(
        _appUnderTest(profile: vetProfile, inicio: _inicio42(), citas: citas),
      );
      await tester.pumpAndSettle();
      final antes = citas.consultasProximas.length;

      await tester.fling(find.byType(ListView), const Offset(0, 400), 1000);
      await tester.pumpAndSettle();
      expect(citas.consultasProximas.length, greaterThan(antes));
      expect(find.byType(ProximaCitaFila), findsOneWidget);
    });

    testWidgets('tocar una próxima cita abre su detalle', (tester) async {
      _alto(tester);
      await tester.pumpWidget(
        _appUnderTest(profile: vetProfile, citas: _unaProxima()),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byType(ProximaCitaFila));
      await tester.pumpAndSettle();
      expect(find.text('DETALLE cita-prox'), findsOneWidget);
    });

    testWidgets('modo oscuro: sin excepción y cifras en primaryHover', (
      tester,
    ) async {
      _alto(tester);
      await tester.pumpWidget(
        _appUnderTest(
          profile: vetProfile,
          inicio: _inicio42(),
          citas: _unaProxima(),
          tema: AppTheme.dark,
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(
        tester.widget<Text>(find.text('42')).style?.color,
        AppColors.primaryHover,
      );
      expect(find.byType(ProximaCitaFila), findsOneWidget);
    });

    testWidgets('Inicio nunca dice Factura', (tester) async {
      await tester.pumpWidget(
        _appUnderTest(profile: vetProfile, inicio: _inicio42()),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining(RegExp('[Ff]actur')), findsNothing);
    });
  });

  testWidgets('tarjeta de stock bajo en Inicio navega a Bajos', (tester) async {
    _alto(tester);
    await tester.pumpWidget(
      _appInicioConInventario(
        FakeInventarioRepository(
          resumenData: const ResumenInventario(bajos: 2),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('2 productos con stock bajo'), findsOneWidget);
    // Con 0/0 la tarjeta de vacunas no ocupa espacio en Inicio.
    expect(find.text('Vacunas pendientes'), findsNothing);

    await tester.tap(find.text('2 productos con stock bajo'));
    await tester.pumpAndSettle();
    expect(find.text('PANTALLA INVENTARIO bajos'), findsOneWidget);
  });

  testWidgets('sin bajos Inicio no muestra la tarjeta de stock', (
    tester,
  ) async {
    _alto(tester);
    await tester.pumpWidget(
      _appInicioConInventario(FakeInventarioRepository()),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('stock bajo'), findsNothing);
  });
}

/// Citas cuyas lecturas fallan por red solo cuando [sinRed] está activo, o
/// con [fallo] (cualquier otro error) cuando está asignado.
class _CitasCortables extends FakeCitaRepository {
  _CitasCortables({super.citas});

  bool sinRed = false;
  Object? fallo;

  @override
  Future<List<Cita>> proximas({
    required DateTime desdeUtc,
    int limite = 5,
  }) async {
    if (sinRed) throw const SocketException('sin red');
    final f = fallo;
    if (f != null) throw f;
    return super.proximas(desdeUtc: desdeUtc, limite: limite);
  }
}

void _sinConexionTests() {
  group('sin conexión (F6)', () {
    /// Monta Inicio con el AuthProfileNotifier real. Con [conDatos] los
    /// bloques cargan cifras y citas antes de perder la red; sin él, los
    /// bloques ya arrancan sin conexión (sin valor previo). Después, el
    /// perfil también falla por red.
    Future<({FakeAuthRepository auth, FakeInicioRepository inicio})> montar(
      WidgetTester tester, {
      required bool conDatos,
    }) async {
      _alto(tester);
      final auth = FakeAuthRepository();
      final inicio = _inicio42();
      final citas = _CitasCortables(citas: _unaProxima().citas);
      const sinRed = InicioFailure(
        kMensajeSinConexionLectura,
        sinConexion: true,
      );
      if (!conDatos) {
        inicio.error = sinRed;
        citas.sinRed = true;
      }
      await tester.pumpWidget(
        _appUnderTest(authRepo: auth, inicio: inicio, citas: citas),
      );
      await tester.pumpAndSettle();
      expect(find.text('Ana Ramírez'), findsOneWidget);

      auth.errorPerfil = const SocketException('sin red');
      inicio.error = sinRed;
      citas.sinRed = true;
      return (auth: auth, inicio: inicio);
    }

    void esperarSesionViva(
      WidgetTester tester,
      FakeAuthRepository auth, {
      required int lecturasAntes,
      required bool conDatos,
    }) {
      expect(auth.lecturasPerfil, greaterThan(lecturasAntes));
      expect(auth.signOutLlamadas, 0);
      expect(find.text('Ana Ramírez'), findsOneWidget);
      expect(find.byType(AccesosRapidos), findsOneWidget);
      if (conDatos) {
        // Con datos previos los bloques conservan lo último que se vio.
        expect(find.text('42'), findsOneWidget);
        expect(find.byType(ProximaCitaFila), findsOneWidget);
      } else {
        // Métricas y próximas citas: cada bloque con su error sin conexión.
        expect(find.text(kMensajeSinConexionLectura), findsNWidgets(2));
        expect(find.text('Reintentar'), findsNWidgets(2));
      }
    }

    Future<void> reanudar(WidgetTester tester) async {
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

    for (final conDatos in [false, true]) {
      final caso = conDatos ? 'con datos previos' : 'bloques sin datos';

      testWidgets('deslizar sin red no cierra sesión ($caso)', (tester) async {
        final m = await montar(tester, conDatos: conDatos);
        final lecturas = m.auth.lecturasPerfil;
        final resumenes = m.inicio.llamadas.length;

        // Vista alta (2400): el indicador pide ~25 % del alto para disparar.
        await tester.fling(find.byType(ListView), const Offset(0, 1000), 1000);
        await tester.pumpAndSettle();

        expect(m.inicio.llamadas.length, greaterThan(resumenes));
        esperarSesionViva(
          tester,
          m.auth,
          lecturasAntes: lecturas,
          conDatos: conDatos,
        );
      });

      testWidgets('reanudar sin red no cierra sesión ($caso)', (tester) async {
        final m = await montar(tester, conDatos: conDatos);
        final lecturas = m.auth.lecturasPerfil;

        await reanudar(tester);

        esperarSesionViva(
          tester,
          m.auth,
          lecturasAntes: lecturas,
          conDatos: conDatos,
        );
      });
    }

    testWidgets('deslizar y luego reanudar sin red no cierra sesión', (
      tester,
    ) async {
      // Tras el pull el notifier se reconstruye y su escucha del ciclo de
      // vida queda detrás de la de Inicio: reanudar no debe tropezar.
      final m = await montar(tester, conDatos: true);
      final lecturas = m.auth.lecturasPerfil;
      await tester.fling(find.byType(ListView), const Offset(0, 1000), 1000);
      await tester.pumpAndSettle();
      await reanudar(tester);

      esperarSesionViva(
        tester,
        m.auth,
        lecturasAntes: lecturas + 1,
        conDatos: true,
      );
    });
  });
}

Widget _appInicioConInventario(FakeInventarioRepository inventario) {
  return routerHarness(
    initialLocation: '/',
    routes: [
      GoRoute(path: '/', builder: (_, _) => const InicioScreen()),
      GoRoute(
        path: '/inventario',
        builder: (_, state) =>
            Text('PANTALLA INVENTARIO ${state.uri.queryParameters['filtro']}'),
      ),
    ],
    overrides: [
      ...planOverrides(),
      authProfileProvider.overrideWith(
        () => FakeAuthProfileNotifier(profile: vetProfile),
      ),
      vacunaRepositoryProvider.overrideWithValue(FakeVacunaRepository()),
      inventarioRepositoryProvider.overrideWithValue(inventario),
      mascotaRepositoryProvider.overrideWithValue(FakeMascotaRepository()),
      mascotaFotoDatasourceProvider.overrideWithValue(
        FakeMascotaFotoDatasource(),
      ),
      ...inicioOverrides(),
      esClinicaMultiVetProvider.overrideWithValue(false),
      miembrosActivosProvider.overrideWithValue(const <Miembro>[]),
      indicesColorVetProvider.overrideWithValue(const <String, int>{}),
    ],
  );
}

/// Aviso al deslizar (08-21, D-14): si el refresco falla y los bloques aún
/// muestran sus cifras, un único SnackBar lo dice; las cifras se quedan.
void _avisoRefrescoTests() {
  group('aviso de refresco fallido con datos a la vista (08-21)', () {
    Future<({FakeInicioRepository inicio, _CitasCortables citas})> montar(
      WidgetTester tester, {
      bool conDatos = true,
    }) async {
      _alto(tester);
      final inicio = _inicio42();
      final citas = _CitasCortables(citas: _unaProxima().citas);
      if (!conDatos) {
        inicio.error = const InicioFailure(
          kMensajeSinConexionLectura,
          sinConexion: true,
        );
        citas.sinRed = true;
      }
      await tester.pumpWidget(
        _appUnderTest(profile: vetProfile, inicio: inicio, citas: citas),
      );
      await tester.pumpAndSettle();
      return (inicio: inicio, citas: citas);
    }

    Future<void> deslizar(WidgetTester tester) async {
      await tester.fling(find.byType(ListView), const Offset(0, 1000), 1000);
      await tester.pumpAndSettle();
    }

    void cifrasIntactas() {
      expect(find.text('42'), findsOneWidget);
      expect(find.byType(ProximaCitaFila), findsOneWidget);
      expect(find.byType(BloqueError), findsNothing);
    }

    Finder enSnackBar(String texto) =>
        find.descendant(of: find.byType(SnackBar), matching: find.text(texto));

    testWidgets('sin red: un solo SnackBar con el texto D-14 y las cifras '
        'se quedan', (tester) async {
      final m = await montar(tester);
      m.inicio.error = const InicioFailure(
        kMensajeSinConexionLectura,
        sinConexion: true,
      );
      m.citas.sinRed = true;

      await deslizar(tester);

      expect(find.byType(SnackBar), findsOneWidget);
      expect(enSnackBar(kMensajeSinConexionLectura), findsOneWidget);
      cifrasIntactas();
    });

    testWidgets('error de red crudo en el resumen también da el texto D-14', (
      tester,
    ) async {
      final m = await montar(tester);
      m.inicio.error = const SocketException('host secreto');

      await deslizar(tester);

      expect(find.byType(SnackBar), findsOneWidget);
      expect(enSnackBar(kMensajeSinConexionLectura), findsOneWidget);
      expect(find.textContaining('secreto'), findsNothing);
      cifrasIntactas();
    });

    testWidgets('fallo que no es de red en el resumen: texto genérico del '
        'bloque, nunca el de la excepción', (tester) async {
      final m = await montar(tester);
      m.inicio.error = StateError('detalle interno');

      await deslizar(tester);

      expect(find.byType(SnackBar), findsOneWidget);
      expect(enSnackBar(kErrorResumenInicio), findsOneWidget);
      expect(find.textContaining('detalle interno'), findsNothing);
      cifrasIntactas();
    });

    testWidgets('fallo que no es de red en próximas citas: su texto genérico', (
      tester,
    ) async {
      final m = await montar(tester);
      m.citas.fallo = StateError('detalle interno');

      await deslizar(tester);

      expect(find.byType(SnackBar), findsOneWidget);
      expect(enSnackBar(kErrorProximasCitas), findsOneWidget);
      expect(find.textContaining('detalle interno'), findsNothing);
      cifrasIntactas();
    });

    testWidgets('deslizar con éxito no muestra SnackBar', (tester) async {
      final m = await montar(tester);
      final antes = m.inicio.llamadas.length;

      await deslizar(tester);

      expect(m.inicio.llamadas.length, greaterThan(antes));
      expect(find.byType(SnackBar), findsNothing);
      cifrasIntactas();
    });

    testWidgets('bloques sin datos previos siguen con BloqueError y sin '
        'SnackBar', (tester) async {
      await montar(tester, conDatos: false);
      expect(find.byType(BloqueError), findsNWidgets(2));

      await deslizar(tester);

      expect(find.byType(BloqueError), findsNWidgets(2));
      expect(find.text(kMensajeSinConexionLectura), findsNWidgets(2));
      expect(find.byType(SnackBar), findsNothing);
    });
  });
}
