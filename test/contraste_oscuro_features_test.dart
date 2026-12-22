import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:vetapp/core/data/clock_provider.dart';
import 'package:vetapp/core/theme/app_colors.dart';
import 'package:vetapp/core/theme/app_theme.dart';
import 'package:vetapp/core/utils/zona_bogota.dart';
import 'package:vetapp/core/widgets/chips/app_filter_chip.dart';
import 'package:vetapp/core/widgets/status/dosis_estado_chip.dart';
import 'package:vetapp/features/appointments/presentation/agenda_routes.dart';
import 'package:vetapp/features/appointments/presentation/providers/citas_providers.dart';
import 'package:vetapp/features/appointments/presentation/providers/recordatorios_providers.dart';
import 'package:vetapp/features/appointments/presentation/widgets/time_stepper.dart';
import 'package:vetapp/features/auth/presentation/providers/auth_providers.dart';
import 'package:vetapp/features/billing/presentation/providers/cobros_providers.dart';
import 'package:vetapp/features/billing/presentation/widgets/marcar_pagada_sheet.dart';
import 'package:vetapp/features/clients/domain/entities/cliente.dart';
import 'package:vetapp/features/clients/presentation/providers/clientes_providers.dart';
import 'package:vetapp/features/patients/domain/entities/mascota.dart';
import 'package:vetapp/features/patients/presentation/providers/mascota_foto_providers.dart';
import 'package:vetapp/features/patients/presentation/providers/mascotas_providers.dart';
import 'package:vetapp/features/patients/presentation/screens/pacientes_list_screen.dart';
import 'package:vetapp/features/team/domain/invitacion.dart';
import 'package:vetapp/features/team/domain/miembro.dart';
import 'package:vetapp/features/team/presentation/providers/team_providers.dart';
import 'package:vetapp/features/team/presentation/widgets/invitacion_card.dart';
import 'package:vetapp/features/vaccination/domain/entities/carne.dart';
import 'package:vetapp/features/vaccination/domain/entities/protocolo.dart';
import 'package:vetapp/features/vaccination/presentation/providers/vacuna_providers.dart';
import 'package:vetapp/features/vaccination/presentation/screens/carne_screen.dart';
import 'package:vetapp/features/vaccination/presentation/widgets/carne_clinica_header.dart';
import 'package:vetapp/features/vaccination/presentation/widgets/dosis_card.dart';

import 'helpers/contraste.dart';
import 'helpers/fake_auth.dart';
import 'helpers/fake_citas.dart';
import 'helpers/fake_clientes.dart';
import 'helpers/fake_cobros.dart';
import 'helpers/fake_fotos.dart';
import 'helpers/fake_mascotas.dart';
import 'helpers/fake_plan.dart';
import 'helpers/fake_recordatorios.dart';
import 'helpers/fake_team.dart';
import 'helpers/fake_vacunas.dart';

// ---------------------------------------------------------------- harness

/// Like `routerHarness`, but with the theme under test (dark or light).
Widget _router({
  required ThemeData tema,
  required String inicial,
  required List<RouteBase> rutas,
  List<Override> overrides = const [],
  Locale? locale,
}) => ProviderScope(
  retry: (retryCount, error) => null,
  overrides: overrides,
  child: MaterialApp.router(
    theme: tema,
    locale: locale,
    supportedLocales: locale == null ? const [Locale('en', 'US')] : [locale],
    localizationsDelegates: locale == null
        ? null
        : GlobalMaterialLocalizations.delegates,
    routerConfig: GoRouter(initialLocation: inicial, routes: rutas),
  ),
);

/// Single widget inside a Scaffold, with the theme under test.
Widget _suelto(
  Widget hijo, {
  required ThemeData tema,
  List<Override> overrides = const [],
}) => ProviderScope(
  overrides: overrides,
  child: MaterialApp(
    theme: tema,
    home: Scaffold(body: SingleChildScrollView(child: hijo)),
  ),
);

void _grande(WidgetTester tester) {
  tester.view.physicalSize = const Size(800, 3000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

/// Scaffold background of the pumped tree (the base every layer sits on).
Color _base(WidgetTester tester) => Theme.of(
  tester.element(find.byType(Scaffold).first),
).scaffoldBackgroundColor;

/// Fill of the nearest decorated Container above [hijo].
Color? _relleno(WidgetTester tester, Finder hijo) {
  for (final c in tester.widgetList<Container>(
    find.ancestor(of: hijo, matching: find.byType(Container)),
  )) {
    final d = c.decoration;
    if (d is BoxDecoration && d.color != null) return d.color;
  }
  return null;
}

/// Every unselected [AppFilterChip] label on screen reaches AA.
void _chipsSinSeleccionAA(WidgetTester tester, {int minimoChips = 1}) {
  final base = _base(tester);
  final sinSeleccion = tester
      .widgetList<AppFilterChip>(find.byType(AppFilterChip))
      .where((c) => !c.selected)
      .toList();
  expect(sinSeleccion.length, greaterThanOrEqualTo(minimoChips));
  for (final chip in sinSeleccion) {
    esperarContrasteAA(
      tester,
      find.descendant(of: find.byWidget(chip), matching: find.text(chip.label)),
      base: base,
    );
  }
}

// ---------------------------------------------------------------- equipo

final _ahora = DateTime.utc(2026, 10, 1, 15);

Widget _invitacion(
  ThemeData tema, {
  Duration vence = const Duration(hours: 48),
}) => _suelto(
  InvitacionCard(
    invitacion: Invitacion(
      id: 'inv-1',
      codigo: 'QJTXEENF',
      expiraEn: _ahora.add(vence),
    ),
    clinicaNombre: 'Clínica Norte',
  ),
  tema: tema,
  overrides: [clockProvider.overrideWithValue(() => _ahora)],
);

/// The code is a SelectableText (EditableText, no RichText): read its style.
Color _colorCodigo(WidgetTester tester) => tester
    .widget<EditableText>(
      find.descendant(
        of: find.byType(SelectableText),
        matching: find.byType(EditableText),
      ),
    )
    .style
    .color!;

// ---------------------------------------------------------------- carné

const _vet = VeterinarioDosis(
  nombre: 'Laura Gómez',
  matricula: '12345',
  activo: true,
);

DosisCarne _primeraDosis() => DosisCarne(
  id: 'd-ant',
  codigoProtocolo: 'antirrabica',
  biologicoNombre: 'Antirrábica',
  tipo: TipoDosis.vacuna,
  fechaAplicacion: DateTime.utc(2026, 9, 1),
  etiquetaDosis: 'Primera dosis',
  esUltima: true,
  externa: false,
  esRefuerzo: false,
  anulada: false,
  veterinario: _vet,
);

BiologicoCarne _bio(EstadoCarne estado) => BiologicoCarne(
  codigoProtocolo: 'antirrabica',
  biologicoNombre: 'Antirrábica',
  tipo: TipoDosis.vacuna,
  ultimaDosisId: 'd-ant',
  ultimaFecha: DateTime.utc(2026, 9, 1),
  posicion: 1,
  dosisSerie: 1,
  proximaFecha: DateTime.utc(2027, 9, 1),
  etiquetaProxima: '',
  estado: estado,
  diasVencida: 0,
  ventanaDias: 30,
  sugerirReiniciar: false,
);

Carne _carne(EstadoCarne estado) => Carne(
  hoy: DateTime.utc(2026, 10, 2),
  mascotaId: 'm-1',
  mascotaNombre: 'Luna',
  especie: 'perro',
  raza: '',
  duenoNombre: 'Rita',
  duenoTelefono: '',
  clinicaNombre: 'Clínica Norte',
  clinicaCiudad: 'Bogotá',
  biologicos: [_bio(estado)],
  dosis: [_primeraDosis()],
);

Widget _carneScreen(ThemeData tema, EstadoCarne estado) => _router(
  tema: tema,
  inicial: '/pacientes/m-1/carne',
  rutas: [
    GoRoute(
      path: '/pacientes/:id/carne',
      builder: (_, state) =>
          CarneScreen(mascotaId: state.pathParameters['id']!),
    ),
  ],
  overrides: [
    ...planOverrides(),
    authProfileProvider.overrideWith(
      () => FakeAuthProfileNotifier(profile: vetProfile),
    ),
    vacunaRepositoryProvider.overrideWithValue(
      FakeVacunaRepository(carnes: {'m-1': _carne(estado)}),
    ),
  ],
);

Widget _dosisCard(ThemeData tema) => _suelto(
  DosisCard(
    dosis: _primeraDosis(),
    mascotaId: 'm-1',
    hoy: DateTime.utc(2026, 10, 2),
    biologico: _bio(EstadoCarne.alDia),
  ),
  tema: tema,
);

// ---------------------------------------------------------------- pacientes

Widget _pacientes(ThemeData tema) => _router(
  tema: tema,
  inicial: '/pacientes',
  rutas: [
    GoRoute(path: '/pacientes', builder: (_, _) => const PacientesListScreen()),
  ],
  overrides: [
    authProfileProvider.overrideWith(
      () => FakeAuthProfileNotifier(profile: vetProfile),
    ),
    mascotaRepositoryProvider.overrideWithValue(
      FakeMascotaRepository(mascotas: [mascotaRocky]),
    ),
    vacunaRepositoryProvider.overrideWithValue(FakeVacunaRepository()),
    mascotaFotoDatasourceProvider.overrideWithValue(
      FakeMascotaFotoDatasource(),
    ),
  ],
);

final _secundaria = find.textContaining('Labrador');
final _dueno = find.text('Rita Gómez');

// ---------------------------------------------------------------- chips

const _maria = Cliente(
  id: 'c-maria',
  clinicaId: 'cli-1',
  nombre: 'María Pérez',
  telefono: '',
);
const _luna = Mascota(
  id: 'm-luna',
  duenoId: 'c-maria',
  clinicaId: 'cli-1',
  nombre: 'Luna',
  especie: Especie.perro,
);

Widget _citaForm() => _router(
  tema: AppTheme.dark,
  locale: const Locale('es', 'CO'),
  inicial: '/agenda/nueva?fecha=2026-09-30&clienteId=c-maria&mascotaId=m-luna',
  rutas: [agendaRoute],
  overrides: [
    ...planOverrides(plan: planBeta),
    citaRepositoryProvider.overrideWithValue(
      FakeCitaRepository(citas: citasSemanaFixture),
    ),
    clienteRepositoryProvider.overrideWithValue(
      FakeClienteRepository(clientes: [_maria]),
    ),
    mascotaRepositoryProvider.overrideWithValue(
      FakeMascotaRepository(mascotas: [_luna]),
    ),
    teamRepositoryProvider.overrideWithValue(FakeTeamRepository()),
    esClinicaMultiVetProvider.overrideWithValue(false),
    miembrosActivosProvider.overrideWithValue(const <Miembro>[]),
    indicesColorVetProvider.overrideWithValue(const <String, int>{}),
    authProfileProvider.overrideWith(
      () => FakeAuthProfileNotifier(profile: vetProfile),
    ),
    clockProvider.overrideWithValue(() => deBogota(2026, 9, 30, 9, 35)),
    recordatoriosServiceProvider.overrideWithValue(FakeRecordatoriosService()),
  ],
);

Widget _hojaPago() {
  final c = cobroDePrueba(
    numero: 12,
    fecha: DateTime.utc(2026, 11, 1),
    items: null,
  ).copyWith(totalCop: 120000);
  return _router(
    tema: AppTheme.dark,
    inicial: '/',
    rutas: [
      GoRoute(
        path: '/',
        builder: (context, _) => Scaffold(
          body: Center(
            child: GestureDetector(
              onTap: () => showMarcarPagadaSheet(context, c),
              child: const Text('abrir'),
            ),
          ),
        ),
      ),
    ],
    overrides: [
      ...planOverrides(),
      cobrosRepositoryProvider.overrideWithValue(
        FakeCobrosRepository(cobros: [c]),
      ),
      authProfileProvider.overrideWith(
        () => FakeAuthProfileNotifier(profile: vetProfile),
      ),
      clockProvider.overrideWithValue(() => DateTime.utc(2026, 11, 13, 17)),
    ],
  );
}

// ---------------------------------------------------------------- tests

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('equipo', () {
    testWidgets('dark: invitation card is dark and its texts reach AA', (
      tester,
    ) async {
      await tester.pumpWidget(_invitacion(AppTheme.dark));
      await tester.pumpAndSettle();
      final base = _base(tester);

      final titulo = find.text('Código de invitación');
      expect(_relleno(tester, titulo), isNot(AppColors.surfaceMuted));
      esperarContrasteAA(tester, titulo, base: base);
      esperarContrasteAA(tester, find.textContaining('Vence el'), base: base);

      final codigo = find.byType(SelectableText);
      expect(tester.widget<SelectableText>(codigo).data, 'QJTX-EENF');
      final fondoCodigo = fondoDeTexto(tester, codigo, base: base);
      expect(
        razonContraste(_colorCodigo(tester), fondoCodigo),
        greaterThanOrEqualTo(4.5),
      );

      final icono = find.byIcon(Icons.schedule);
      expect(
        razonContraste(
          tester.widget<Icon>(icono).color!,
          fondoDeTexto(tester, icono, base: base),
        ),
        greaterThanOrEqualTo(3),
      );
    });

    testWidgets('dark: por vencer, the warning icon reaches 3:1', (
      tester,
    ) async {
      await tester.pumpWidget(
        _invitacion(AppTheme.dark, vence: const Duration(hours: 2)),
      );
      await tester.pumpAndSettle();
      final icono = find.byIcon(Icons.warning_amber_outlined);
      expect(
        razonContraste(
          tester.widget<Icon>(icono).color!,
          fondoDeTexto(tester, icono, base: _base(tester)),
        ),
        greaterThanOrEqualTo(3),
      );
      esperarContrasteAA(
        tester,
        find.textContaining('Vence el'),
        base: _base(tester),
      );
    });
  });

  group('carne', () {
    testWidgets('dark: DosisCard tag and aplicador line reach AA', (
      tester,
    ) async {
      await tester.pumpWidget(_dosisCard(AppTheme.dark));
      await tester.pumpAndSettle();
      final base = _base(tester);

      final tag = find.text('Primera dosis');
      expect(_relleno(tester, tag), isNot(AppColors.surfaceMuted));
      esperarContrasteAA(tester, tag, base: base);
      esperarContrasteAA(
        tester,
        find.textContaining('Aplicó: Dr(a). Laura Gómez'),
        base: base,
      );
    });

    testWidgets('dark: clinic header line reaches AA', (tester) async {
      await tester.pumpWidget(
        _suelto(
          CarneClinicaHeader(carne: _carne(EstadoCarne.alDia)),
          tema: AppTheme.dark,
        ),
      );
      await tester.pumpAndSettle();
      esperarContrasteAA(
        tester,
        find.text('Clínica Norte · Bogotá'),
        base: _base(tester),
      );
    });

    testWidgets('dark: CarneScreen al día banner is dark and legible', (
      tester,
    ) async {
      _grande(tester);
      await tester.pumpWidget(_carneScreen(AppTheme.dark, EstadoCarne.alDia));
      await tester.pumpAndSettle();
      final base = _base(tester);

      final chipBanner = find.byType(DosisEstadoChip).first;
      final textoBanner = find.descendant(
        of: chipBanner,
        matching: find.text('Al día'),
      );
      final banner = tester
          .widgetList<Container>(
            find.ancestor(of: chipBanner, matching: find.byType(Container)),
          )
          .first;
      expect(
        (banner.decoration! as BoxDecoration).color,
        isNot(AppColors.surfaceMuted),
      );
      esperarContrasteAA(tester, textoBanner, base: base);
      esperarContrasteAA(
        tester,
        find.text('Clínica Norte · Bogotá'),
        base: base,
      );
      esperarContrasteAA(tester, find.text('Primera dosis'), base: base);
    });

    testWidgets('dark: CarneScreen pendientes line reaches AA', (tester) async {
      _grande(tester);
      await tester.pumpWidget(_carneScreen(AppTheme.dark, EstadoCarne.proxima));
      await tester.pumpAndSettle();
      esperarContrasteAA(
        tester,
        find.text('1 pendientes'),
        base: _base(tester),
      );
    });
  });

  group('pacientes', () {
    testWidgets('dark: secondary and dueño lines and filters reach AA', (
      tester,
    ) async {
      await tester.pumpWidget(_pacientes(AppTheme.dark));
      await tester.pumpAndSettle();
      final base = _base(tester);
      esperarContrasteAA(tester, _secundaria, base: base);
      esperarContrasteAA(tester, _dueno, base: base);
      esperarContrasteAA(
        tester,
        find.descendant(
          of: find.widgetWithText(AppFilterChip, 'Perros'),
          matching: find.text('Perros'),
        ),
        base: base,
      );
      _chipsSinSeleccionAA(tester, minimoChips: 3);
    });
  });

  group('chips en contexto', () {
    testWidgets('dark: cita form Motivo and Duración unselected chips', (
      tester,
    ) async {
      _grande(tester);
      await tester.pumpWidget(_citaForm());
      await tester.pumpAndSettle();
      expect(find.widgetWithText(AppFilterChip, 'Vacunación'), findsOneWidget);
      expect(find.widgetWithText(AppFilterChip, '45 min'), findsOneWidget);
      _chipsSinSeleccionAA(tester, minimoChips: 6);
    });

    testWidgets('dark: Marcar como pagada payment method chips', (
      tester,
    ) async {
      _grande(tester);
      await tester.pumpWidget(_hojaPago());
      await tester.pumpAndSettle();
      await tester.tap(find.text('abrir'));
      await tester.pumpAndSettle();
      for (final m in [
        'Efectivo',
        'Nequi',
        'Daviplata',
        'Transferencia',
        'Tarjeta',
        'Otro',
      ]) {
        expect(find.widgetWithText(AppFilterChip, m), findsOneWidget);
      }
      _chipsSinSeleccionAA(tester, minimoChips: 6);
    });
  });

  group('claro', () {
    testWidgets('InvitacionCard keeps surfaceMuted and primaryText', (
      tester,
    ) async {
      await tester.pumpWidget(_invitacion(AppTheme.light));
      await tester.pumpAndSettle();
      expect(
        _relleno(tester, find.text('Código de invitación')),
        AppColors.surfaceMuted,
      );
      expect(
        colorDeTexto(tester, find.textContaining('Vence el')),
        AppColors.primaryText,
      );
      expect(
        tester.widget<Icon>(find.byIcon(Icons.schedule)).color,
        AppColors.success,
      );
    });

    testWidgets('DosisCard tag keeps surfaceMuted, aplicador textSecondary', (
      tester,
    ) async {
      await tester.pumpWidget(_dosisCard(AppTheme.light));
      await tester.pumpAndSettle();
      expect(
        _relleno(tester, find.text('Primera dosis')),
        AppColors.surfaceMuted,
      );
      expect(
        colorDeTexto(tester, find.textContaining('Aplicó: Dr(a).')),
        AppColors.textSecondary,
      );
    });

    testWidgets('CarneScreen banner and header keep light values', (
      tester,
    ) async {
      _grande(tester);
      await tester.pumpWidget(_carneScreen(AppTheme.light, EstadoCarne.alDia));
      await tester.pumpAndSettle();
      final chipBanner = find.byType(DosisEstadoChip).first;
      final banner = tester
          .widgetList<Container>(
            find.ancestor(of: chipBanner, matching: find.byType(Container)),
          )
          .first;
      expect(
        (banner.decoration! as BoxDecoration).color,
        AppColors.surfaceMuted,
      );
      expect(
        colorDeTexto(tester, find.text('Clínica Norte · Bogotá')),
        AppColors.textSecondary,
      );
    });

    testWidgets('Pacientes secondary textSecondary, dueño textMuted', (
      tester,
    ) async {
      await tester.pumpWidget(_pacientes(AppTheme.light));
      await tester.pumpAndSettle();
      expect(colorDeTexto(tester, _secundaria), AppColors.textSecondary);
      expect(colorDeTexto(tester, _dueno), AppColors.textMuted);
    });
  });

  // 09-25: la hoja "Aceptar solicitud" muestra estas dos líneas.
  for (final oscuro in [false, true]) {
    testWidgets('TimeStepper: ayuda y fin legibles (oscuro: $oscuro)', (
      tester,
    ) async {
      final tema = oscuro ? AppTheme.dark : AppTheme.light;
      await tester.pumpWidget(
        MaterialApp(
          theme: tema,
          home: Scaffold(
            body: TimeStepper(
              minutos: 540,
              onCambio: (_) {},
              ayuda: 'Ayuda',
              fin: 'Termina a las 9:30 a. m.',
            ),
          ),
        ),
      );
      for (final texto in ['Ayuda', 'Termina a las 9:30 a. m.']) {
        esperarContrasteAA(
          tester,
          find.text(texto),
          base: tema.scaffoldBackgroundColor,
        );
      }
    });
  }
}
