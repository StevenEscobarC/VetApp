import 'dart:io' show SocketException;

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vetapp/core/data/clock_provider.dart';
import 'package:vetapp/core/errors/limite_plan.dart';
import 'package:vetapp/core/theme/app_theme.dart';
import 'package:vetapp/core/theme/colores_tema.dart';
import 'package:vetapp/core/utils/formato_hora.dart';
import 'package:vetapp/core/utils/lanzador_externo.dart';
import 'package:vetapp/core/utils/telefono_co.dart';
import 'package:vetapp/core/utils/whatsapp_uri.dart';
import 'package:vetapp/core/utils/zona_bogota.dart';
import 'package:vetapp/core/widgets/buttons/app_button.dart';
import 'package:vetapp/features/appointments/domain/cita_failure.dart';
import 'package:vetapp/features/appointments/domain/entities/cita.dart';
import 'package:vetapp/features/appointments/domain/entities/solicitud_cita.dart';
import 'package:vetapp/features/appointments/domain/motivos_cita.dart';
import 'package:vetapp/features/appointments/presentation/providers/citas_providers.dart';
import 'package:vetapp/features/appointments/presentation/widgets/aceptar_solicitud_sheet.dart';
import 'package:vetapp/features/appointments/presentation/widgets/rechazar_solicitud_sheet.dart';
import 'package:vetapp/features/auth/presentation/providers/auth_providers.dart';
import 'package:vetapp/features/plan/presentation/widgets/limite_plan_sheet.dart';
import 'package:vetapp/features/team/domain/miembro.dart';
import 'package:vetapp/features/team/presentation/providers/team_providers.dart';

import 'helpers/fake_auth.dart';
import 'helpers/fake_citas.dart';
import 'helpers/fake_clientes.dart';
import 'helpers/fake_plan.dart';
import 'helpers/fake_team.dart';
import 'helpers/fake_url_launcher.dart';

final _dia = DateTime.utc(2026, 10, 2);

SolicitudCita _solicitud({
  FranjaSolicitud franja = FranjaSolicitud.tarde,
  String telefono = '',
}) => SolicitudCita(
  id: 's-1',
  fechaPreferida: deBogota(2026, 10, 2, 14),
  franja: franja,
  motivo: 'Vacunación',
  recibidaEn: deBogota(2026, 9, 29, 18, 20),
  clienteNombre: 'Rita Gómez',
  clienteTelefono: telefono,
  mascotas: const [
    MascotaDeCita(id: 'm-luna', nombre: 'Luna', especie: 'perro'),
  ],
  veterinarioId: 'vet-1',
);

class _Host extends StatelessWidget {
  const _Host(this.solicitud);

  final SolicitudCita solicitud;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Builder(
      builder: (context) => Column(
        children: [
          TextButton(
            onPressed: () =>
                showAceptarSolicitudSheet(context, solicitud: solicitud),
            child: const Text('abrir aceptar'),
          ),
          TextButton(
            onPressed: () =>
                showRechazarSolicitudSheet(context, solicitud: solicitud),
            child: const Text('abrir rechazar'),
          ),
        ],
      ),
    ),
  );
}

Widget _app(
  FakeCitaRepository repo,
  SolicitudCita solicitud, {
  List<Miembro> equipo = const [],
  FakeLanzadorExterno? lanzador,
  bool oscuro = false,
}) => ProviderScope(
  retry: (retryCount, error) => null,
  overrides: [
    citaRepositoryProvider.overrideWithValue(repo),
    teamRepositoryProvider.overrideWithValue(
      FakeTeamRepository(miembrosFixture: equipo),
    ),
    authProfileProvider.overrideWith(
      () => FakeAuthProfileNotifier(profile: vetProfile),
    ),
    lanzadorExternoProvider.overrideWithValue(
      lanzador ?? FakeLanzadorExterno(),
    ),
    clockProvider.overrideWithValue(() => deBogota(2026, 9, 30, 9, 35)),
    ...planOverrides(),
  ],
  child: MaterialApp(
    theme: oscuro ? AppTheme.dark : AppTheme.light,
    locale: const Locale('es', 'CO'),
    supportedLocales: const [Locale('es', 'CO')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    home: _Host(solicitud),
  ),
);

void _pantallaGrande(WidgetTester tester) {
  tester.view.physicalSize = const Size(800, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Future<void> _abrir(WidgetTester tester, String boton) async {
  await tester.pumpAndSettle();
  await tester.tap(find.text(boton));
  await tester.pumpAndSettle();
}

Finder _boton(String label) => find.widgetWithText(AppButton, label);

/// El ícono y el texto de [ErrorEnLinea] usan textoSecundario del tema
/// (W-06): el rojo queda reservado para AppButton.destructive.
void _errorEnLineaSecundario(WidgetTester tester, String mensaje) {
  final contexto = tester.element(find.byType(ErrorEnLinea));
  final secundario = ColoresTema.textoSecundario(contexto);
  final icono = tester.widget<Icon>(
    find.descendant(
      of: find.byType(ErrorEnLinea),
      matching: find.byIcon(Icons.error_outline),
    ),
  );
  expect(icono.color, secundario);
  expect(tester.widget<Text>(find.text(mensaje)).style?.color, secundario);
  expect(secundario, isNot(Theme.of(contexto).colorScheme.error));
}

void main() {
  group('AceptarSolicitudSheet', () {
    testWidgets('tarde: fecha preferida, 2:00 p. m. y Pendiente', (
      tester,
    ) async {
      _pantallaGrande(tester);
      final repo = FakeCitaRepository(solicitudesData: [_solicitud()]);
      await tester.pumpWidget(_app(repo, _solicitud()));
      await _abrir(tester, 'abrir aceptar');

      expect(find.text('Aceptar solicitud'), findsOneWidget);
      expect(
        find.text(
          'Luna · Rita Gómez · prefiere ${encabezadoDia(_dia, DateTime.utc(2026, 9, 30))} en la tarde',
        ),
        findsOneWidget,
      );
      expect(find.text(fechaLarga(_dia)), findsOneWidget);
      expect(find.text('2:00 p. m.'), findsOneWidget);
      expect(
        find.text('Elige Confirmada si ya hablaste con el dueño.'),
        findsOneWidget,
      );
      expect(find.text('Veterinario'), findsNothing);

      await tester.tap(_boton('Aceptar y agendar'));
      await tester.pumpAndSettle();

      final a = repo.aceptadas.single;
      expect(a.id, 's-1');
      expect(a.fechaHoraUtc, deBogota(2026, 10, 2, 0, 14 * 60));
      expect(a.veterinarioId, 'vet-1');
      expect(a.confirmar, isFalse);
      expect(a.duracionMin, duracionPorDefecto('Vacunación'));
      expect(find.text('Aceptar y agendar'), findsNothing);
      expect(
        find.text('Cita agendada: ${fechaLarga(_dia)}, 2:00 p. m.'),
        findsOneWidget,
      );
      // Sin teléfono no hay acción de WhatsApp.
      expect(find.text('Avisar por WhatsApp'), findsNothing);
    });

    testWidgets('mañana arranca a las 9:00 y Confirmada envía confirmar', (
      tester,
    ) async {
      _pantallaGrande(tester);
      final s = _solicitud(franja: FranjaSolicitud.manana);
      final repo = FakeCitaRepository(solicitudesData: [s]);
      await tester.pumpWidget(_app(repo, s));
      await _abrir(tester, 'abrir aceptar');

      expect(find.text('9:00 a. m.'), findsOneWidget);
      await tester.tap(find.text('Confirmada'));
      await tester.pumpAndSettle();
      await tester.tap(_boton('Aceptar y agendar'));
      await tester.pumpAndSettle();

      final a = repo.aceptadas.single;
      expect(a.confirmar, isTrue);
      expect(a.fechaHoraUtc, deBogota(2026, 10, 2, 9));
    });

    testWidgets('multi-vet: el selector cambia el veterinario enviado', (
      tester,
    ) async {
      _pantallaGrande(tester);
      final repo = FakeCitaRepository(solicitudesData: [_solicitud()]);
      await tester.pumpWidget(
        _app(repo, _solicitud(), equipo: [miembroAna, miembroLuis]),
      );
      await _abrir(tester, 'abrir aceptar');

      expect(find.text('Veterinario'), findsOneWidget);
      await tester.tap(find.text('Dr(a). Ana Ramírez'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Luis Gómez'));
      await tester.pumpAndSettle();
      expect(find.text('Dr(a). Luis Gómez'), findsOneWidget);

      await tester.tap(_boton('Aceptar y agendar'));
      await tester.pumpAndSettle();
      expect(repo.aceptadas.single.veterinarioId, 'vet-2');
    });

    testWidgets('Avisar por WhatsApp abre el mensaje con usted', (
      tester,
    ) async {
      _pantallaGrande(tester);
      final lanzador = FakeLanzadorExterno();
      final s = _solicitud(telefono: clienteRita.telefono);
      final repo = FakeCitaRepository(solicitudesData: [s]);
      await tester.pumpWidget(_app(repo, s, lanzador: lanzador));
      await _abrir(tester, 'abrir aceptar');

      await tester.tap(_boton('Aceptar y agendar'));
      await tester.pumpAndSettle();
      expect(find.text('Avisar por WhatsApp'), findsOneWidget);
      await tester.tap(find.text('Avisar por WhatsApp'));
      await tester.pumpAndSettle();

      final mensaje =
          'Hola, Rita Gómez. Su cita para Luna quedó para el '
          '${fechaLarga(_dia)} a las 2:00 p. m. Clínica Patitas.';
      expect(lanzador.abiertos, [
        uriWhatsApp(numeroWhatsApp(clienteRita.telefono)!, mensaje),
      ]);
    });

    testWidgets('ya atendida: cierra la hoja y avisa', (tester) async {
      _pantallaGrande(tester);
      final repo = FakeCitaRepository(
        solicitudesData: [_solicitud()],
        errorAceptar: const CitaFailure(
          'Esta solicitud ya fue atendida.',
          yaAtendida: true,
        ),
      );
      await tester.pumpWidget(_app(repo, _solicitud()));
      await _abrir(tester, 'abrir aceptar');
      await tester.tap(_boton('Aceptar y agendar'));
      await tester.pumpAndSettle();

      expect(find.text('Aceptar y agendar'), findsNothing);
      expect(find.text('Esta solicitud ya fue atendida.'), findsOneWidget);
    });

    testWidgets('error genérico: queda en línea con error_outline', (
      tester,
    ) async {
      _pantallaGrande(tester);
      final repo = FakeCitaRepository(
        solicitudesData: [_solicitud()],
        errorAceptar: const CitaFailure(
          'No pudimos aceptar la solicitud. Inténtalo de nuevo.',
        ),
      );
      await tester.pumpWidget(_app(repo, _solicitud()));
      await _abrir(tester, 'abrir aceptar');
      await tester.tap(_boton('Aceptar y agendar'));
      await tester.pumpAndSettle();

      expect(find.text('Aceptar y agendar'), findsOneWidget);
      expect(
        find.text('No pudimos aceptar la solicitud. Inténtalo de nuevo.'),
        findsOneWidget,
      );
      expect(find.byIcon(Icons.error_outline), findsOneWidget);
    });

    testWidgets('sin red: muestra el texto de sin conexión (WR-01)', (
      tester,
    ) async {
      _pantallaGrande(tester);
      final repo = FakeCitaRepository(
        solicitudesData: [_solicitud()],
        errorAceptar: const SocketException('sin red'),
      );
      await tester.pumpWidget(_app(repo, _solicitud()));
      await _abrir(tester, 'abrir aceptar');
      await tester.tap(_boton('Aceptar y agendar'));
      await tester.pumpAndSettle();

      expect(find.text(textoSinConexionSolicitud), findsOneWidget);
      expect(
        find.text('No pudimos aceptar la solicitud. Inténtalo de nuevo.'),
        findsNothing,
      );
    });

    for (final oscuro in [false, true]) {
      testWidgets(
        'error en línea con textoSecundario (${oscuro ? 'oscuro' : 'claro'})',
        (tester) async {
          _pantallaGrande(tester);
          const mensaje =
              'No pudimos aceptar la solicitud. Inténtalo de nuevo.';
          final repo = FakeCitaRepository(
            solicitudesData: [_solicitud()],
            errorAceptar: const CitaFailure(mensaje),
          );
          await tester.pumpWidget(_app(repo, _solicitud(), oscuro: oscuro));
          await _abrir(tester, 'abrir aceptar');
          await tester.tap(_boton('Aceptar y agendar'));
          await tester.pumpAndSettle();

          _errorEnLineaSecundario(tester, mensaje);
        },
      );
    }

    testWidgets('el título se anuncia como encabezado (W-07)', (tester) async {
      _pantallaGrande(tester);
      final handle = tester.ensureSemantics();
      final repo = FakeCitaRepository(solicitudesData: [_solicitud()]);
      await tester.pumpWidget(_app(repo, _solicitud()));
      await _abrir(tester, 'abrir aceptar');

      expect(
        tester.getSemantics(find.text('Aceptar solicitud')),
        isSemantics(isHeader: true, label: 'Aceptar solicitud'),
      );
      handle.dispose();
    });

    testWidgets('LP004 abre la hoja del plan', (tester) async {
      _pantallaGrande(tester);
      final repo = FakeCitaRepository(
        solicitudesData: [_solicitud()],
        errorAceptar: const CitaFailure(
          'Solo lectura',
          limite: LimitePlan.soloLectura,
        ),
      );
      await tester.pumpWidget(_app(repo, _solicitud()));
      await _abrir(tester, 'abrir aceptar');
      await tester.tap(_boton('Aceptar y agendar'));
      await tester.pumpAndSettle();

      expect(find.byType(LimitePlanSheet), findsOneWidget);
      expect(find.text('Solo lectura'), findsNothing);
    });

    testWidgets('modo oscuro sin excepciones', (tester) async {
      _pantallaGrande(tester);
      final repo = FakeCitaRepository(solicitudesData: [_solicitud()]);
      await tester.pumpWidget(
        _app(
          repo,
          _solicitud(),
          equipo: [miembroAna, miembroLuis],
          oscuro: true,
        ),
      );
      await _abrir(tester, 'abrir aceptar');
      expect(find.text('Aceptar solicitud'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('RechazarSolicitudSheet', () {
    testWidgets('contador, ayuda y botón destructivo con motivo', (
      tester,
    ) async {
      _pantallaGrande(tester);
      final repo = FakeCitaRepository(solicitudesData: [_solicitud()]);
      await tester.pumpWidget(_app(repo, _solicitud()));
      await _abrir(tester, 'abrir rechazar');

      expect(find.text('Luna · Rita Gómez'), findsOneWidget);
      expect(find.text('Motivo (opcional)'), findsWidgets);
      expect(find.text('0/200'), findsOneWidget);
      expect(find.text('El dueño verá este motivo en su app.'), findsOneWidget);
      final boton = tester.widget<AppButton>(_boton('Rechazar solicitud'));
      expect(boton.variant, AppButtonVariant.destructive);

      await tester.enterText(find.byType(TextField), 'Sin agenda ese día');
      await tester.tap(_boton('Rechazar solicitud'));
      await tester.pumpAndSettle();

      expect(repo.rechazadas, [('s-1', 'Sin agenda ese día')]);
      expect(find.text('Solicitud rechazada'), findsOneWidget);
      expect(find.text('El dueño verá este motivo en su app.'), findsNothing);
    });

    testWidgets('sin motivo envía null', (tester) async {
      _pantallaGrande(tester);
      final repo = FakeCitaRepository(solicitudesData: [_solicitud()]);
      await tester.pumpWidget(_app(repo, _solicitud()));
      await _abrir(tester, 'abrir rechazar');
      await tester.tap(_boton('Rechazar solicitud'));
      await tester.pumpAndSettle();
      expect(repo.rechazadas, [('s-1', null)]);
    });

    testWidgets('Volver cierra sin llamar la acción', (tester) async {
      _pantallaGrande(tester);
      final repo = FakeCitaRepository(solicitudesData: [_solicitud()]);
      await tester.pumpWidget(_app(repo, _solicitud()));
      await _abrir(tester, 'abrir rechazar');
      await tester.tap(_boton('Volver'));
      await tester.pumpAndSettle();
      expect(repo.rechazadas, isEmpty);
      expect(find.text('El dueño verá este motivo en su app.'), findsNothing);
    });

    testWidgets('error genérico queda en línea', (tester) async {
      _pantallaGrande(tester);
      final repo = FakeCitaRepository(
        solicitudesData: [_solicitud()],
        errorRechazar: const CitaFailure(
          'No pudimos rechazar la solicitud. Inténtalo de nuevo.',
        ),
      );
      await tester.pumpWidget(_app(repo, _solicitud()));
      await _abrir(tester, 'abrir rechazar');
      await tester.tap(_boton('Rechazar solicitud'));
      await tester.pumpAndSettle();
      expect(
        find.text('No pudimos rechazar la solicitud. Inténtalo de nuevo.'),
        findsOneWidget,
      );
      expect(find.byIcon(Icons.error_outline), findsOneWidget);
    });

    testWidgets('sin red: muestra el texto de sin conexión (WR-01)', (
      tester,
    ) async {
      _pantallaGrande(tester);
      final repo = FakeCitaRepository(
        solicitudesData: [_solicitud()],
        errorRechazar: const SocketException('sin red'),
      );
      await tester.pumpWidget(_app(repo, _solicitud()));
      await _abrir(tester, 'abrir rechazar');
      await tester.tap(_boton('Rechazar solicitud'));
      await tester.pumpAndSettle();

      expect(find.text(textoSinConexionSolicitud), findsOneWidget);
      expect(
        find.text('No pudimos rechazar la solicitud. Inténtalo de nuevo.'),
        findsNothing,
      );
    });

    testWidgets('error en línea con textoSecundario en oscuro (W-06)', (
      tester,
    ) async {
      _pantallaGrande(tester);
      const mensaje = 'No pudimos rechazar la solicitud. Inténtalo de nuevo.';
      final repo = FakeCitaRepository(
        solicitudesData: [_solicitud()],
        errorRechazar: const CitaFailure(mensaje),
      );
      await tester.pumpWidget(_app(repo, _solicitud(), oscuro: true));
      await _abrir(tester, 'abrir rechazar');
      await tester.tap(_boton('Rechazar solicitud'));
      await tester.pumpAndSettle();

      _errorEnLineaSecundario(tester, mensaje);
    });

    testWidgets('modo oscuro sin excepciones', (tester) async {
      _pantallaGrande(tester);
      final repo = FakeCitaRepository(solicitudesData: [_solicitud()]);
      await tester.pumpWidget(_app(repo, _solicitud(), oscuro: true));
      await _abrir(tester, 'abrir rechazar');
      expect(find.text('El dueño verá este motivo en su app.'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
