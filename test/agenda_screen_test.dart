import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:vetapp/core/data/clock_provider.dart';
import 'package:vetapp/core/utils/zona_bogota.dart';
import 'package:vetapp/features/appointments/domain/cita_failure.dart';
import 'package:vetapp/features/appointments/domain/entities/cita.dart';
import 'package:vetapp/features/appointments/domain/entities/solicitud_cita.dart';
import 'package:vetapp/features/appointments/presentation/agenda_routes.dart';
import 'package:vetapp/features/appointments/presentation/providers/citas_providers.dart';
import 'package:vetapp/features/appointments/presentation/providers/recordatorios_providers.dart';
import 'package:vetapp/features/appointments/presentation/screens/agenda_screen.dart';
import 'package:vetapp/features/appointments/presentation/screens/solicitudes_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:vetapp/core/widgets/status/vet_avatar.dart';
import 'package:vetapp/features/auth/presentation/providers/auth_providers.dart';
import 'package:vetapp/features/team/domain/miembro.dart';
import 'package:vetapp/features/team/presentation/providers/team_providers.dart';

import 'helpers/fake_auth.dart';
import 'helpers/fake_citas.dart';
import 'helpers/fake_plan.dart';
import 'helpers/fake_team.dart';
import 'helpers/fake_recordatorios.dart';
import 'helpers/router_harness.dart';

Widget _agenda(FakeCitaRepository repo, {DateTime? ahora}) => routerHarness(
  initialLocation: '/agenda',
  routes: [agendaRoute],
  overrides: [
    citaRepositoryProvider.overrideWithValue(repo),
    clockProvider.overrideWithValue(
      () => ahora ?? deBogota(2026, 9, 30, 9, 35),
    ),
  ],
);

Finder _celda(int y, int m, int d) => find.byKey(ValueKey('dia-$y-$m-$d'));

Widget _agendaEquipo(List<Cita> citas, {List<Miembro> equipo = const []}) =>
    routerHarness(
      initialLocation: '/agenda',
      routes: [agendaRoute],
      overrides: [
        citaRepositoryProvider.overrideWithValue(
          FakeCitaRepository(citas: citas),
        ),
        teamRepositoryProvider.overrideWithValue(
          FakeTeamRepository(miembrosFixture: equipo),
        ),
        authProfileProvider.overrideWith(
          () => FakeAuthProfileNotifier(profile: vetProfile),
        ),
        clockProvider.overrideWithValue(() => deBogota(2026, 9, 30, 9, 35)),
      ],
    );

void _pantallaGrande(WidgetTester tester) {
  tester.view.physicalSize = const Size(800, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

SolicitudCita _solicitudAviso(String id) => SolicitudCita(
  id: id,
  fechaPreferida: deBogota(2026, 10, 9, 14),
  franja: FranjaSolicitud.tarde,
  motivo: 'Control',
  recibidaEn: deBogota(2026, 9, 29, 10),
  clienteNombre: 'Rita Gómez',
  mascotas: const [
    MascotaDeCita(id: 'm-luna', nombre: 'Luna', especie: 'perro'),
  ],
  veterinarioId: 'vet-1',
);

Widget _agendaAviso(FakeCitaRepository repo, {bool soloLectura = false}) =>
    routerHarness(
      initialLocation: '/agenda',
      routes: [agendaRoute],
      overrides: [
        citaRepositoryProvider.overrideWithValue(repo),
        authProfileProvider.overrideWith(
          () => FakeAuthProfileNotifier(profile: vetProfile),
        ),
        teamRepositoryProvider.overrideWithValue(
          FakeTeamRepository(miembrosFixture: [miembroAna]),
        ),
        clockProvider.overrideWithValue(() => deBogota(2026, 9, 30, 9, 35)),
        ...planOverrides(plan: soloLectura ? planSoloLectura : null),
      ],
    );

/// Agenda que cambia entre lecturas: [bloqueo] retiene la siguiente y [fallo]
/// la hace fallar.
class _RepoRecarga extends FakeCitaRepository {
  _RepoRecarga({super.citas});

  Completer<void>? bloqueo;
  Object? fallo;

  @override
  Future<List<Cita>> entre(DateTime inicioUtc, DateTime finUtc) async {
    final citas = await super.entre(inicioUtc, finUtc);
    await bloqueo?.future;
    if (fallo != null) throw fallo!;
    return citas;
  }
}

void main() {
  group('AgendaScreen - aviso de solicitudes', () {
    testWidgets('0 solicitudes: no ocupa espacio', (tester) async {
      _pantallaGrande(tester);
      await tester.pumpWidget(_agendaAviso(FakeCitaRepository()));
      await tester.pumpAndSettle();
      expect(find.textContaining('solicitud'), findsNothing);
      expect(find.byIcon(Icons.inbox_outlined), findsNothing);
    });

    testWidgets('2 solicitudes: aviso arriba de la semana', (tester) async {
      _pantallaGrande(tester);
      final repo = FakeCitaRepository(
        solicitudesData: [_solicitudAviso('s-1'), _solicitudAviso('s-2')],
      );
      await tester.pumpWidget(_agendaAviso(repo));
      await tester.pumpAndSettle();
      final aviso = find.text('2 solicitudes de cita');
      expect(aviso, findsOneWidget);
      expect(
        tester.getTopLeft(aviso).dy,
        lessThan(tester.getTopLeft(_celda(2026, 9, 30)).dy),
      );
      expect(
        find.bySemanticsLabel(
          '2 solicitudes de cita pendientes de respuesta. Abre la lista',
        ),
        findsOneWidget,
      );
    });

    testWidgets('1 solicitud: singular', (tester) async {
      _pantallaGrande(tester);
      final repo = FakeCitaRepository(
        solicitudesData: [_solicitudAviso('s-1')],
      );
      await tester.pumpWidget(_agendaAviso(repo));
      await tester.pumpAndSettle();
      expect(find.text('1 solicitud de cita'), findsOneWidget);
    });

    testWidgets('error: el aviso se oculta', (tester) async {
      _pantallaGrande(tester);
      final repo = FakeCitaRepository(
        solicitudesData: [_solicitudAviso('s-1')],
        errorSolicitudes: const CitaFailure(
          'No pudimos cargar las solicitudes.',
        ),
      );
      await tester.pumpWidget(_agendaAviso(repo));
      await tester.pumpAndSettle();
      expect(find.textContaining('solicitud'), findsNothing);
    });

    testWidgets('tocar abre /agenda/solicitudes', (tester) async {
      _pantallaGrande(tester);
      final repo = FakeCitaRepository(
        solicitudesData: [_solicitudAviso('s-1')],
      );
      await tester.pumpWidget(_agendaAviso(repo));
      await tester.pumpAndSettle();
      await tester.tap(find.text('1 solicitud de cita'));
      await tester.pumpAndSettle();
      expect(find.byType(SolicitudesScreen), findsOneWidget);
    });

    testWidgets('solo lectura: visible y navegable', (tester) async {
      _pantallaGrande(tester);
      final repo = FakeCitaRepository(
        solicitudesData: [_solicitudAviso('s-1')],
      );
      await tester.pumpWidget(_agendaAviso(repo, soloLectura: true));
      await tester.pumpAndSettle();
      expect(find.text('1 solicitud de cita'), findsOneWidget);
      await tester.tap(find.text('1 solicitud de cita'));
      await tester.pumpAndSettle();
      expect(find.byType(SolicitudesScreen), findsOneWidget);
    });
  });

  group('AgendaScreen equipo', () {
    testWidgets('un solo vet: sin filtro ni marcas (D-00)', (tester) async {
      _pantallaGrande(tester);
      await tester.pumpWidget(
        _agendaEquipo(citasEquipoFixture, equipo: [miembroAna]),
      );
      await tester.pumpAndSettle();

      expect(find.text('Mías'), findsNothing);
      expect(find.text('Todas'), findsNothing);
      expect(find.byType(VetAvatar), findsNothing);
    });

    testWidgets('Mías por defecto oculta al colega y Todas lo muestra', (
      tester,
    ) async {
      _pantallaGrande(tester);
      await tester.pumpWidget(
        _agendaEquipo(citasEquipoFixture, equipo: [miembroAna, miembroLuis]),
      );
      await tester.pumpAndSettle();

      expect(find.text('Mías'), findsOneWidget);
      expect(find.text('Juan Gómez · Control colega'), findsNothing);
      expect(find.text('3 citas'), findsOneWidget);
      expect(find.byType(VetAvatar), findsNothing);
      expect(
        find.bySemanticsLabel('Mostrando: Mías, seleccionado'),
        findsOneWidget,
      );

      await tester.tap(find.text('Todas'));
      await tester.pumpAndSettle();

      expect(find.text('Juan Gómez · Control colega'), findsOneWidget);
      expect(find.text('Luis'), findsOneWidget);
      expect(find.byType(VetAvatar), findsWidgets);
      expect(find.text('Ana'), findsWidgets);
      // El banner Próxima sigue siendo solo mío.
      expect(
        find.text('Próxima: Luna 10:30 a. m. · en 55 min'),
        findsOneWidget,
      );
    });

    testWidgets('cruce solo entre citas del mismo vet', (tester) async {
      _pantallaGrande(tester);
      await tester.pumpWidget(
        _agendaEquipo(
          [citaLunaHoy, citaColegaFixture],
          equipo: [miembroAna, miembroLuis],
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Todas'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Se cruza con'), findsNothing);
    });

    testWidgets('cruce entre citas del mismo vet sí se avisa', (tester) async {
      _pantallaGrande(tester);
      await tester.pumpWidget(
        _agendaEquipo(
          [citaLunaHoy, citaColegaFixture.copyWith(veterinarioId: 'vet-1')],
          equipo: [miembroAna, miembroLuis],
        ),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('Se cruza con'), findsOneWidget);
    });

    testWidgets('dos citas a la misma hora se avisan entre sí (VET-7)', (
      tester,
    ) async {
      _pantallaGrande(tester);
      final colega = citaColegaFixture.copyWith(
        veterinarioId: 'vet-1',
        fechaHora: citaLunaHoy.fechaHora,
      );
      await tester.pumpWidget(_agendaEquipo([citaLunaHoy, colega]));
      await tester.pumpAndSettle();
      expect(find.text('Se cruza con Luna'), findsOneWidget);
      expect(find.text('Se cruza con Max'), findsOneWidget);
    });

    testWidgets('vet retirado: marcador y Sin atender', (tester) async {
      _pantallaGrande(tester);
      final huerfana = citaColegaFixture.copyWith(
        veterinarioId: 'vet-3',
        veterinarioNombre: 'Marta Ruiz',
      );
      await tester.pumpWidget(
        _agendaEquipo(
          [citaLunaHoy, huerfana],
          equipo: [miembroAna, miembroLuis, miembroRetirado],
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Todas'));
      await tester.pumpAndSettle();

      expect(find.text('Sin atender'), findsOneWidget);
      expect(find.text('Marta'), findsOneWidget);
    });

    testWidgets('Todas en día vacío usa el texto de la clínica', (
      tester,
    ) async {
      _pantallaGrande(tester);
      await tester.pumpWidget(
        _agendaEquipo([citaColegaFixture], equipo: [miembroAna, miembroLuis]),
      );
      await tester.pumpAndSettle();
      expect(
        find.text('Toca “Nueva cita” para agendar la primera.'),
        findsOneWidget,
      );

      await tester.tap(find.text('Todas'));
      await tester.pumpAndSettle();
      expect(find.text('Sin citas este día'), findsNothing);
      expect(find.text('Juan Gómez · Control colega'), findsOneWidget);
      await tester.tap(_celda(2026, 10, 1));
      await tester.pumpAndSettle();
      expect(find.text('La clínica no tiene citas este día.'), findsOneWidget);
    });
  });

  group('agendaSemanaProvider', () {
    test('consulta la semana Bogotá y ordena por fechaHora', () async {
      final repo = FakeCitaRepository(citas: citasSemanaFixture);
      final container = ProviderContainer(
        overrides: [citaRepositoryProvider.overrideWithValue(repo)],
      );
      addTearDown(container.dispose);

      final citas = await container.read(
        agendaSemanaProvider(DateTime.utc(2026, 9, 28)).future,
      );

      expect(repo.consultasEntre, hasLength(1));
      expect(repo.consultasEntre.single.inicio, DateTime.utc(2026, 9, 28, 5));
      expect(repo.consultasEntre.single.fin, DateTime.utc(2026, 10, 5, 5));
      final horas = citas.map((c) => c.fechaHora).toList();
      expect([...horas]..sort(), horas);
      expect(citas.first.id, citaLunaHoy.id);
    });
  });

  group('AgendaScreen - refresco (I-8)', () {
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
      }
      await tester.pump();
    }

    Future<void> deslizar(WidgetTester tester) async {
      await tester.fling(
        find.text('Hoy, mié 30/09'),
        const Offset(0, 1200),
        1000,
      );
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
    }

    testWidgets('al volver a primer plano relee la semana sin quitar lo que '
        'se ve', (tester) async {
      _pantallaGrande(tester);
      final repo = _RepoRecarga(citas: [citaLunaHoy]);
      await tester.pumpWidget(_agenda(repo));
      await tester.pumpAndSettle();
      expect(find.text('1 cita'), findsOneWidget);

      repo
        ..citas.add(citaRockyLunaHoy)
        ..bloqueo = Completer<void>();
      await reanudar(tester);
      expect(repo.consultasEntre, hasLength(2));
      expect(find.text('1 cita'), findsOneWidget);
      expect(find.text('Luna'), findsOneWidget);

      repo.bloqueo!.complete();
      await tester.pumpAndSettle();
      expect(find.text('2 citas'), findsOneWidget);
    });

    testWidgets('deslizar relee la semana y las solicitudes', (tester) async {
      _pantallaGrande(tester);
      final repo = _RepoRecarga(citas: [citaLunaHoy]);
      await tester.pumpWidget(_agenda(repo));
      await tester.pumpAndSettle();
      final solicitudes = repo.lecturasSolicitudes;

      repo
        ..citas.add(citaRockyLunaHoy)
        ..bloqueo = Completer<void>();
      await deslizar(tester);
      expect(find.byType(RefreshProgressIndicator), findsOneWidget);
      expect(find.text('1 cita'), findsOneWidget);

      repo.bloqueo!.complete();
      await tester.pumpAndSettle();
      expect(find.text('2 citas'), findsOneWidget);
      expect(repo.lecturasSolicitudes, greaterThan(solicitudes));
      expect(find.byType(RefreshProgressIndicator), findsNothing);
    });

    testWidgets('un día vacío también se puede deslizar', (tester) async {
      _pantallaGrande(tester);
      final repo = _RepoRecarga();
      await tester.pumpWidget(_agenda(repo));
      await tester.pumpAndSettle();
      await deslizar(tester);
      await tester.pumpAndSettle();
      expect(repo.consultasEntre, hasLength(2));
    });

    testWidgets('si el refresco falla avisa sin borrar las citas, y '
        'Reintentar lo quita', (tester) async {
      const aviso = 'No pudimos cargar la agenda. Intenta de nuevo.';
      _pantallaGrande(tester);
      final repo = _RepoRecarga(citas: [citaLunaHoy]);
      await tester.pumpWidget(_agenda(repo));
      await tester.pumpAndSettle();

      repo.fallo = const CitaFailure('sin red');
      await deslizar(tester);
      await tester.pumpAndSettle();
      expect(find.text(aviso), findsOneWidget);
      expect(find.text('Luna'), findsOneWidget);
      expect(find.text('1 cita'), findsOneWidget);
      expect(find.byType(RefreshProgressIndicator), findsNothing);

      repo.fallo = null;
      await tester.tap(find.text('Reintentar'));
      await tester.pumpAndSettle();
      expect(find.text(aviso), findsNothing);
      expect(find.text('Luna'), findsOneWidget);
    });

    testWidgets('con los reintentos automáticos de la app el aviso sale al '
        'primer fallo y el indicador no se queda girando', (tester) async {
      _pantallaGrande(tester);
      final repo = _RepoRecarga(citas: [citaLunaHoy]);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            citaRepositoryProvider.overrideWithValue(repo),
            clockProvider.overrideWithValue(() => deBogota(2026, 9, 30, 9, 35)),
          ],
          child: MaterialApp.router(
            routerConfig: GoRouter(
              initialLocation: '/agenda',
              routes: [agendaRoute],
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.text('Luna'), findsOneWidget);

      repo.fallo = const CitaFailure('sin red');
      await deslizar(tester);
      await tester.pump(const Duration(seconds: 1));
      expect(
        find.text('No pudimos cargar la agenda. Intenta de nuevo.'),
        findsOneWidget,
      );
      expect(find.text('Luna'), findsOneWidget);
      expect(find.byType(RefreshProgressIndicator), findsNothing);

      // La señal vuelve: el reintento automático quita el aviso solo.
      repo.fallo = null;
      await tester.pump(const Duration(seconds: 7));
      await tester.pump();
      expect(find.textContaining('No pudimos'), findsNothing);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(minutes: 1));
    });
  });

  group('AgendaScreen', () {
    testWidgets('abre en hoy con conteos sin contar canceladas', (
      tester,
    ) async {
      await tester.pumpWidget(
        _agenda(FakeCitaRepository(citas: citasSemanaFixture)),
      );
      await tester.pumpAndSettle();

      expect(find.text('Hoy, mié 30/09'), findsOneWidget);
      expect(find.text('3 citas'), findsOneWidget);
      expect(find.text('28 sep – 4 oct'), findsOneWidget);
      expect(
        find.descendant(of: _celda(2026, 9, 30), matching: find.text('3')),
        findsOneWidget,
      );
      expect(
        // Número del día + insignia de conteo.
        find.descendant(of: _celda(2026, 10, 1), matching: find.text('1')),
        findsNWidgets(2),
      );
    });

    testWidgets('lista las citas de hoy con su detalle', (tester) async {
      tester.view.physicalSize = const Size(800, 2000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        _agenda(FakeCitaRepository(citas: citasSemanaFixture)),
      );
      await tester.pumpAndSettle();

      expect(find.text('10:30 – 11:00 a. m.'), findsOneWidget);
      expect(find.text('Luna'), findsOneWidget);
      expect(find.text('María Pérez · Consulta general'), findsOneWidget);
      expect(find.text('En consultorio'), findsWidgets);
      expect(find.text('Calle 10 # 20-30'), findsOneWidget);
      expect(find.text('Cancelada'), findsOneWidget);
      // 23:30 Bogotá cae en hoy, no en mañana.
      expect(find.text('11:30 – 12:00 p. m.'), findsNothing);
      expect(find.text('11:30 p. m. – 12:00 a. m.'), findsOneWidget);
    });

    testWidgets('muestra el banner de próxima cita solo hoy', (tester) async {
      await tester.pumpWidget(
        _agenda(FakeCitaRepository(citas: citasSemanaFixture)),
      );
      await tester.pumpAndSettle();

      expect(
        find.text('Próxima: Luna 10:30 a. m. · en 55 min'),
        findsOneWidget,
      );

      await tester.tap(_celda(2026, 10, 1));
      await tester.pumpAndSettle();
      expect(find.textContaining('Próxima:'), findsNothing);
      expect(find.text('Mañana, jue 01/10'), findsOneWidget);
    });

    testWidgets('navega de semana y vuelve con Hoy', (tester) async {
      await tester.pumpWidget(
        _agenda(FakeCitaRepository(citas: citasSemanaFixture)),
      );
      await tester.pumpAndSettle();

      expect(find.text('Hoy'), findsNothing);
      await tester.tap(find.byTooltip('Semana siguiente'));
      await tester.pumpAndSettle();
      expect(find.text('5 – 11 oct'), findsOneWidget);
      expect(find.text('Hoy'), findsOneWidget);

      await tester.tap(find.text('Hoy'));
      await tester.pumpAndSettle();
      expect(find.text('Hoy, mié 30/09'), findsOneWidget);
      expect(find.text('28 sep – 4 oct'), findsOneWidget);
    });

    testWidgets('día sin citas muestra el estado vacío', (tester) async {
      await tester.pumpWidget(
        _agenda(FakeCitaRepository(citas: citasSemanaFixture)),
      );
      await tester.pumpAndSettle();

      await tester.tap(_celda(2026, 10, 2));
      await tester.pumpAndSettle();
      expect(find.text('Sin citas este día'), findsOneWidget);
      expect(
        find.text('Toca “Nueva cita” para agendar la primera.'),
        findsOneWidget,
      );

      await tester.tap(_celda(2026, 9, 29));
      await tester.pumpAndSettle();
      expect(find.text('No hubo citas este día.'), findsOneWidget);
    });

    testWidgets('error muestra mensaje y Reintentar re-consulta', (
      tester,
    ) async {
      final repo = FakeCitaRepository(
        error: const CitaFailure(
          'No pudimos cargar la agenda. Intenta de nuevo.',
        ),
      );
      await tester.pumpWidget(_agenda(repo));
      await tester.pumpAndSettle();

      expect(
        find.text('No pudimos cargar la agenda. Intenta de nuevo.'),
        findsOneWidget,
      );
      final antes = repo.consultasEntre.length;
      await tester.tap(find.text('Reintentar'));
      await tester.pumpAndSettle();
      expect(repo.consultasEntre.length, greaterThan(antes));
    });
  });

  group('AgendaScreen - nueva cita y cruces', () {
    testWidgets('Nueva cita abre el formulario con el día seleccionado', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(800, 2000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        _agenda(FakeCitaRepository(citas: citasSemanaFixture)),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithText(ElevatedButton, 'Nueva cita'));
      await tester.pumpAndSettle();

      expect(find.text('Guardar cita'), findsOneWidget);
      expect(find.text('mié 30/09/2026'), findsOneWidget);
    });

    testWidgets('/agenda?dia= abre con ese día seleccionado', (tester) async {
      await tester.pumpWidget(
        routerHarness(
          initialLocation: '/agenda?dia=2026-10-02',
          routes: [agendaRoute],
          overrides: [
            citaRepositoryProvider.overrideWithValue(
              FakeCitaRepository(citas: citasSemanaFixture),
            ),
            clockProvider.overrideWithValue(() => deBogota(2026, 9, 30, 9, 35)),
          ],
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('vie 02/10'), findsOneWidget);
    });

    testWidgets('marca "Se cruza con" en la cita pendiente que se solapa', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(800, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final maxCruce = citaCanceladaHoy.copyWith(
        fechaHora: deBogota(2026, 9, 30, 10, 45),
        estado: EstadoCita.pendiente,
      );
      await tester.pumpWidget(
        _agenda(FakeCitaRepository(citas: [citaLunaHoy, maxCruce])),
      );
      await tester.pumpAndSettle();

      expect(find.text('Se cruza con Luna'), findsOneWidget);
      expect(find.byIcon(Icons.warning_amber_outlined), findsOneWidget);
    });

    testWidgets('una cita cancelada que se solapa no muestra el cruce', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(800, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final maxCancelada = citaCanceladaHoy.copyWith(
        fechaHora: deBogota(2026, 9, 30, 10, 45),
      );
      await tester.pumpWidget(
        _agenda(FakeCitaRepository(citas: [citaLunaHoy, maxCancelada])),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('Se cruza con'), findsNothing);
    });
  });

  group('AgendaScreen - banner de notificaciones', () {
    Widget conServicio(FakeRecordatoriosService fake) => routerHarness(
      initialLocation: '/agenda',
      routes: [agendaRoute],
      overrides: [
        citaRepositoryProvider.overrideWithValue(
          FakeCitaRepository(citas: citasSemanaFixture),
        ),
        clockProvider.overrideWithValue(() => deBogota(2026, 9, 30, 9, 35)),
        recordatoriosServiceProvider.overrideWithValue(fake),
      ],
    );

    setUp(
      () => SharedPreferences.setMockInitialValues({
        'permiso_notificaciones_explicado': true,
      }),
    );

    testWidgets('sin permiso y ya explicado muestra el banner persistente', (
      tester,
    ) async {
      await tester.pumpWidget(
        conServicio(FakeRecordatoriosService()..permiso = false),
      );
      await tester.pumpAndSettle();

      expect(find.text('Recordatorios desactivados'), findsOneWidget);
      expect(
        find.text(
          'Activa las notificaciones para que te avisemos antes de cada cita.',
        ),
        findsOneWidget,
      );
      expect(find.widgetWithText(TextButton, 'Activar'), findsOneWidget);
      expect(find.byIcon(Icons.close), findsNothing);
    });

    testWidgets('con permiso no hay banner', (tester) async {
      await tester.pumpWidget(conServicio(FakeRecordatoriosService()));
      await tester.pumpAndSettle();
      expect(find.text('Recordatorios desactivados'), findsNothing);
    });

    testWidgets('sin explicar todavía no hay banner', (tester) async {
      SharedPreferences.setMockInitialValues({});
      await tester.pumpWidget(
        conServicio(FakeRecordatoriosService()..permiso = false),
      );
      await tester.pumpAndSettle();
      expect(find.text('Recordatorios desactivados'), findsNothing);
    });

    testWidgets('Activar sin éxito abre ajustes una vez', (tester) async {
      final fake = FakeRecordatoriosService()
        ..permiso = false
        ..resultadoSolicitud = false;
      await tester.pumpWidget(conServicio(fake));
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithText(TextButton, 'Activar'));
      await tester.pumpAndSettle();

      expect(fake.solicitudes, 1);
      expect(fake.ajustesAbiertos, 1);
      expect(find.text('Recordatorios desactivados'), findsOneWidget);
    });

    testWidgets('desaparece al conceder el permiso', (tester) async {
      final fake = FakeRecordatoriosService()..permiso = false;
      await tester.pumpWidget(conServicio(fake));
      await tester.pumpAndSettle();
      expect(find.text('Recordatorios desactivados'), findsOneWidget);

      fake.permiso = true;
      ProviderScope.containerOf(
        tester.element(find.byType(AgendaScreen)),
      ).invalidate(permisoNotificacionesProvider);
      await tester.pumpAndSettle();

      expect(find.text('Recordatorios desactivados'), findsNothing);
    });
  });
}
