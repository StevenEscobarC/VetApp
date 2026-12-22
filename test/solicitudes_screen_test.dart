import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:vetapp/core/data/clock_provider.dart';
import 'package:vetapp/core/theme/app_theme.dart';
import 'package:vetapp/core/theme/colores_tema.dart';
import 'package:vetapp/core/utils/formato_hora.dart';
import 'package:vetapp/core/utils/lanzador_externo.dart';
import 'package:vetapp/core/utils/telefono_co.dart';
import 'package:vetapp/core/utils/zona_bogota.dart';
import 'package:vetapp/core/widgets/buttons/app_button.dart';
import 'package:vetapp/features/appointments/domain/cita_failure.dart';
import 'package:vetapp/features/appointments/domain/entities/cita.dart';
import 'package:vetapp/features/appointments/domain/entities/solicitud_cita.dart';
import 'package:vetapp/features/appointments/presentation/agenda_routes.dart';
import 'package:vetapp/features/appointments/presentation/providers/citas_providers.dart';
import 'package:vetapp/features/appointments/presentation/screens/cita_detail_screen.dart';
import 'package:vetapp/features/appointments/presentation/screens/solicitudes_screen.dart';
import 'package:vetapp/features/appointments/presentation/widgets/solicitud_card.dart';
import 'package:vetapp/features/auth/presentation/providers/auth_providers.dart';
import 'package:vetapp/features/plan/domain/mi_plan.dart';
import 'package:vetapp/features/plan/presentation/widgets/limite_plan_sheet.dart';
import 'package:vetapp/features/team/presentation/providers/team_providers.dart';

import 'helpers/fake_auth.dart';
import 'helpers/fake_citas.dart';
import 'helpers/fake_clientes.dart';
import 'helpers/fake_plan.dart';
import 'helpers/fake_team.dart';
import 'helpers/fake_url_launcher.dart';

final _hoy = DateTime.utc(2026, 9, 30);

SolicitudCita _s(
  String id, {
  required String mascota,
  required DateTime dia,
  FranjaSolicitud franja = FranjaSolicitud.tarde,
  required DateTime recibida,
  String motivo = 'Vacunas',
  String telefono = '',
}) => SolicitudCita(
  id: id,
  fechaPreferida: deBogota(dia.year, dia.month, dia.day, 14),
  franja: franja,
  motivo: motivo,
  recibidaEn: recibida,
  clienteNombre: 'Rita Gómez',
  clienteTelefono: telefono,
  mascotas: [MascotaDeCita(id: 'm-$id', nombre: mascota, especie: 'perro')],
  veterinarioId: 'vet-1',
);

final _luna = _s(
  's-a',
  mascota: 'Luna',
  dia: DateTime.utc(2026, 10, 2),
  recibida: deBogota(2026, 9, 29, 18, 20),
  telefono: clienteRita.telefono,
);
final _rocky = _s(
  's-b',
  mascota: 'Rocky',
  dia: DateTime.utc(2026, 10, 1),
  franja: FranjaSolicitud.manana,
  recibida: deBogota(2026, 9, 29, 12),
);
final _max = _s(
  's-c',
  mascota: 'Max',
  dia: DateTime.utc(2026, 10, 2),
  franja: FranjaSolicitud.manana,
  recibida: deBogota(2026, 9, 28, 8),
);

class _RepoLento extends FakeCitaRepository {
  @override
  Future<List<SolicitudCita>> solicitudes() =>
      Completer<List<SolicitudCita>>().future;
}

Widget _app(
  FakeCitaRepository repo, {
  MiPlan? plan,
  FakeLanzadorExterno? lanzador,
  bool oscuro = false,
  String inicio = '/agenda/solicitudes',
}) => ProviderScope(
  retry: (retryCount, error) => null,
  overrides: [
    citaRepositoryProvider.overrideWithValue(repo),
    teamRepositoryProvider.overrideWithValue(
      FakeTeamRepository(miembrosFixture: [miembroAna]),
    ),
    authProfileProvider.overrideWith(
      () => FakeAuthProfileNotifier(profile: vetProfile),
    ),
    lanzadorExternoProvider.overrideWithValue(
      lanzador ?? FakeLanzadorExterno(),
    ),
    clockProvider.overrideWithValue(() => deBogota(2026, 9, 30, 9, 35)),
    ...planOverrides(plan: plan),
  ],
  child: MaterialApp.router(
    theme: oscuro ? AppTheme.dark : AppTheme.light,
    routerConfig: GoRouter(initialLocation: inicio, routes: [agendaRoute]),
  ),
);

void _pantallaGrande(WidgetTester tester) {
  tester.view.physicalSize = const Size(800, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Finder _boton(String label) => find.widgetWithText(AppButton, label);

void main() {
  testWidgets('ruta: /agenda/solicitudes no se lee como id de cita', (
    tester,
  ) async {
    _pantallaGrande(tester);
    await tester.pumpWidget(_app(FakeCitaRepository()));
    await tester.pumpAndSettle();
    expect(find.byType(SolicitudesScreen), findsOneWidget);
    expect(find.byType(CitaDetailScreen), findsNothing);
    expect(find.text('Solicitudes de cita'), findsOneWidget);
  });

  testWidgets('ruta: /agenda/<uuid> sigue siendo el detalle', (tester) async {
    _pantallaGrande(tester);
    await tester.pumpWidget(
      _app(
        FakeCitaRepository(),
        inicio: '/agenda/5b1d2c9e-0000-4000-8000-000000000001',
      ),
    );
    await tester.pump();
    expect(find.byType(CitaDetailScreen), findsOneWidget);
    expect(find.byType(SolicitudesScreen), findsNothing);
  });

  testWidgets('agrupa por día preferido y ordena por recibida', (tester) async {
    _pantallaGrande(tester);
    final repo = FakeCitaRepository(solicitudesData: [_luna, _rocky, _max]);
    await tester.pumpWidget(_app(repo));
    await tester.pumpAndSettle();

    final dia1 = find.text(encabezadoDia(DateTime.utc(2026, 10, 1), _hoy));
    final dia2 = find.text(encabezadoDia(DateTime.utc(2026, 10, 2), _hoy));
    expect(dia1, findsOneWidget);
    expect(dia2, findsOneWidget);
    double y(Finder f) => tester.getTopLeft(f).dy;
    final rocky = find.text('Rocky · Rita Gómez');
    final max = find.text('Max · Rita Gómez');
    final luna = find.text('Luna · Rita Gómez');
    expect(y(dia1), lessThan(y(rocky)));
    expect(y(rocky), lessThan(y(dia2)));
    expect(y(dia2), lessThan(y(max)));
    expect(y(max), lessThan(y(luna)));
    expect(find.byType(SolicitudCard), findsNWidgets(3));
  });

  testWidgets('la tarjeta muestra franja, motivo y recibida, no la hora', (
    tester,
  ) async {
    _pantallaGrande(tester);
    final repo = FakeCitaRepository(solicitudesData: [_luna]);
    await tester.pumpWidget(_app(repo));
    await tester.pumpAndSettle();

    final r = _luna.recibidaEn;
    expect(find.text('Luna · Rita Gómez'), findsOneWidget);
    expect(find.text('Prefiere: Tarde'), findsOneWidget);
    expect(find.text('Motivo: Vacunas'), findsOneWidget);
    expect(
      find.text(
        'Recibida el ${fechaLarga(diaBogota(r))}, ${hora12(aBogota(r))}',
      ),
      findsOneWidget,
    );
    expect(find.textContaining('2:00 p. m.'), findsNothing);
  });

  testWidgets('Aceptar y Rechazar abren sus hojas', (tester) async {
    _pantallaGrande(tester);
    final repo = FakeCitaRepository(solicitudesData: [_luna]);
    await tester.pumpWidget(_app(repo));
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.event_outlined), findsOneWidget);
    expect(find.byIcon(Icons.lock_outline), findsNothing);
    await tester.tap(_boton('Aceptar'));
    await tester.pumpAndSettle();
    expect(find.text('Aceptar solicitud'), findsOneWidget);
    Navigator.of(tester.element(find.text('Aceptar solicitud'))).pop();
    await tester.pumpAndSettle();

    await tester.tap(_boton('Rechazar'));
    await tester.pumpAndSettle();
    expect(find.text('El dueño verá este motivo en su app.'), findsOneWidget);
  });

  testWidgets('solo lectura: candado y hoja del plan, sin hojas', (
    tester,
  ) async {
    _pantallaGrande(tester);
    final repo = FakeCitaRepository(solicitudesData: [_luna]);
    await tester.pumpWidget(_app(repo, plan: planSoloLectura));
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.lock_outline), findsNWidgets(2));
    await tester.tap(_boton('Aceptar'));
    await tester.pumpAndSettle();
    expect(find.byType(LimitePlanSheet), findsOneWidget);
    expect(find.text('Aceptar solicitud'), findsNothing);
    Navigator.of(tester.element(find.byType(LimitePlanSheet))).pop();
    await tester.pumpAndSettle();

    await tester.tap(_boton('Rechazar'));
    await tester.pumpAndSettle();
    expect(find.byType(LimitePlanSheet), findsOneWidget);
    expect(find.text('El dueño verá este motivo en su app.'), findsNothing);
  });

  testWidgets('llamar abre el marcador, también en solo lectura', (
    tester,
  ) async {
    _pantallaGrande(tester);
    final lanzador = FakeLanzadorExterno();
    final repo = FakeCitaRepository(solicitudesData: [_luna, _rocky]);
    await tester.pumpWidget(
      _app(repo, plan: planSoloLectura, lanzador: lanzador),
    );
    await tester.pumpAndSettle();

    final llamar = find.byTooltip('Llamar a Rita Gómez');
    // Solo Luna tiene teléfono.
    expect(llamar, findsOneWidget);
    expect(tester.getSize(llamar).height, greaterThanOrEqualTo(48));
    await tester.tap(llamar);
    await tester.pumpAndSettle();
    expect(lanzador.abiertos, [enlaceLlamada(clienteRita.telefono)!]);
  });

  testWidgets('vacío', (tester) async {
    _pantallaGrande(tester);
    await tester.pumpWidget(_app(FakeCitaRepository()));
    await tester.pumpAndSettle();
    expect(find.text('No tienes solicitudes pendientes.'), findsOneWidget);
    expect(find.byIcon(Icons.inbox_outlined), findsOneWidget);
  });

  for (final oscuro in [false, true]) {
    testWidgets(
      'vacío: ícono con textoSecundario (W-08, ${oscuro ? 'oscuro' : 'claro'})',
      (tester) async {
        _pantallaGrande(tester);
        await tester.pumpWidget(_app(FakeCitaRepository(), oscuro: oscuro));
        await tester.pumpAndSettle();
        final icono = find.byIcon(Icons.inbox_outlined);
        expect(
          tester.widget<Icon>(icono).color,
          ColoresTema.textoSecundario(tester.element(icono)),
        );
      },
    );
  }

  testWidgets('cargando: dos tarjetas esqueleto', (tester) async {
    _pantallaGrande(tester);
    await tester.pumpWidget(_app(_RepoLento()));
    await tester.pump();
    expect(find.byKey(const ValueKey('solicitud-esqueleto')), findsNWidgets(2));
  });

  testWidgets('error: bloque con reintento', (tester) async {
    _pantallaGrande(tester);
    final repo = FakeCitaRepository(
      errorSolicitudes: const CitaFailure('No pudimos cargar las solicitudes.'),
    );
    await tester.pumpWidget(_app(repo));
    await tester.pumpAndSettle();
    expect(find.text('No pudimos cargar las solicitudes.'), findsOneWidget);
    expect(find.byIcon(Icons.error_outline), findsOneWidget);
    expect(find.text('Reintentar'), findsOneWidget);
  });

  testWidgets('error sin conexión: wifi_off', (tester) async {
    _pantallaGrande(tester);
    final repo = FakeCitaRepository(
      errorSolicitudes: TimeoutException('sin red'),
    );
    await tester.pumpWidget(_app(repo));
    await tester.pumpAndSettle();
    expect(
      find.text('Sin conexión. Inténtalo de nuevo cuando tengas señal.'),
      findsOneWidget,
    );
    expect(find.byIcon(Icons.wifi_off), findsOneWidget);
  });

  testWidgets('deslizar para actualizar vuelve a leer', (tester) async {
    _pantallaGrande(tester);
    final repo = FakeCitaRepository(solicitudesData: [_luna]);
    await tester.pumpWidget(_app(repo));
    await tester.pumpAndSettle();
    final antes = repo.lecturasSolicitudes;
    // Arrastre largo: la pantalla de prueba mide 2400 px de alto.
    await tester.fling(find.byType(ListView), const Offset(0, 1000), 1000);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(repo.lecturasSolicitudes, greaterThan(antes));
  });

  testWidgets('texto grande: botones apilados con Aceptar primero', (
    tester,
  ) async {
    _pantallaGrande(tester);
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final repo = FakeCitaRepository(solicitudesData: [_luna]);
    await tester.pumpWidget(_app(repo));
    await tester.pumpAndSettle();
    expect(
      tester.getTopLeft(_boton('Aceptar')).dy,
      lessThan(tester.getTopLeft(_boton('Rechazar')).dy),
    );
  });

  testWidgets('modo oscuro sin excepciones', (tester) async {
    _pantallaGrande(tester);
    final repo = FakeCitaRepository(solicitudesData: [_luna, _rocky]);
    await tester.pumpWidget(_app(repo, oscuro: true));
    await tester.pumpAndSettle();
    expect(find.byType(SolicitudCard), findsNWidgets(2));
    expect(tester.takeException(), isNull);
  });
}
