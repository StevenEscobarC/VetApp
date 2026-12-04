import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:vetapp/core/data/clock_provider.dart';
import 'package:vetapp/core/theme/app_theme.dart';
import 'package:vetapp/core/utils/zona_bogota.dart';
import 'package:vetapp/core/widgets/buttons/app_button.dart';
import 'package:vetapp/core/widgets/chips/app_filter_chip.dart';
import 'package:vetapp/features/client_portal/data/repositories/supabase_portal_cliente_repository.dart';
import 'package:vetapp/features/client_portal/domain/mis_mascotas.dart';
import 'package:vetapp/features/client_portal/domain/portal_failure.dart';
import 'package:vetapp/features/directory/domain/clinica_directorio.dart';
import 'package:vetapp/features/directory/presentation/screens/solicitud_cita_screen.dart';

import 'helpers/fake_directorio.dart';
import 'helpers/fake_portal_cliente.dart';

/// Miércoles 02/12/2026, 10:00 en Bogotá.
final _ahora = DateTime.utc(2026, 12, 2, 15);

const _clinicaSol = ClinicaDirectorio(
  id: 'c1',
  nombre: 'Clínica Sol',
  ciudad: 'Medellín',
  direccion: 'Calle 1',
  telefono: '',
);

ClinicaVinculada _vinculada(String id, String nombre) => ClinicaVinculada(
  id: id,
  nombre: nombre,
  ciudad: 'Medellín',
  telefono: '',
  enDirectorio: true,
);

MascotaCliente _m(String id, String nombre) =>
    MascotaCliente(id: id, nombre: nombre, especie: 'perro');

GrupoMisMascotas _grupo(ClinicaVinculada c, List<MascotaCliente> m) =>
    GrupoMisMascotas(clinica: c, mascotas: m, citas: const []);

List<GrupoMisMascotas> _dosMascotas() => [
  _grupo(_vinculada('c1', 'Clínica Sol'), [_m('m1', 'Luna'), _m('m2', 'Toby')]),
  _grupo(_vinculada('c2', 'Vet Norte'), [_m('m3', 'Michi')]),
];

FakeDirectorioRepository _directorio({bool existe = true}) =>
    FakeDirectorioRepository(
      detalles: {
        if (existe)
          'c1': const DetalleClinica(clinica: _clinicaSol, vinculado: true),
      },
    );

Widget _app(
  FakePortalClienteRepository repo,
  FakeDirectorioRepository dir, {
  ThemeData? tema,
}) {
  return ProviderScope(
    retry: (retryCount, error) => null,
    overrides: [
      ...portalOverrides(repo: repo),
      ...directorioOverrides(repo: dir),
      clockProvider.overrideWithValue(() => _ahora),
    ],
    child: MaterialApp.router(
      theme: tema ?? AppTheme.light,
      locale: const Locale('es', 'CO'),
      supportedLocales: const [Locale('es', 'CO')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      routerConfig: GoRouter(
        initialLocation: '/cliente/clinica/c1',
        routes: [
          GoRoute(
            path: '/cliente/clinica/:id',
            builder: (context, _) => Scaffold(
              body: Center(
                child: AppButton(
                  label: 'Ir',
                  expand: false,
                  onPressed: () =>
                      context.push('/cliente/clinica/c1/solicitar'),
                ),
              ),
            ),
            routes: [
              GoRoute(
                path: 'solicitar',
                builder: (_, s) =>
                    SolicitudCitaScreen(clinicaId: s.pathParameters['id']!),
              ),
            ],
          ),
          GoRoute(
            path: '/cliente/vincular',
            builder: (_, _) => const Scaffold(body: Text('Pantalla vincular')),
          ),
        ],
      ),
    ),
  );
}

Future<void> _abrir(
  WidgetTester tester,
  FakePortalClienteRepository repo, {
  FakeDirectorioRepository? dir,
  ThemeData? tema,
}) async {
  tester.view.physicalSize = const Size(800, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(_app(repo, dir ?? _directorio(), tema: tema));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Ir'));
  await tester.pumpAndSettle();
}

Finder get _enviar => find.byWidgetPredicate(
  (w) => w is AppButton && w.label == 'Enviar solicitud',
);

/// El campo de fecha (el hint solo no recibe toques).
Finder get _campoFecha => find.ancestor(
  of: find.byIcon(Icons.event_outlined),
  matching: find.byType(TextField),
);

/// Botón de confirmar del calendario en es_CO (el texto varía en mayúsculas).
Finder get _aceptar =>
    find.textContaining(RegExp(r'^aceptar$', caseSensitive: false));

Future<void> _elegirDia(WidgetTester tester, int dia) async {
  await tester.tap(_campoFecha);
  await tester.pumpAndSettle();
  await tester.tap(find.text('$dia'));
  await tester.tap(_aceptar);
  await tester.pumpAndSettle();
}

bool _seleccionado(WidgetTester tester, String label) => tester
    .widget<AppFilterChip>(
      find.byWidgetPredicate((w) => w is AppFilterChip && w.label == label),
    )
    .selected;

void main() {
  testWidgets('solo mis mascotas de esta clínica, ninguna preseleccionada', (
    tester,
  ) async {
    await _abrir(tester, FakePortalClienteRepository(grupos: _dosMascotas()));

    expect(find.text('Solicitar cita'), findsOneWidget);
    expect(find.text('Clínica Sol te confirmará la hora.'), findsOneWidget);
    expect(find.text('Mascota'), findsOneWidget);
    expect(find.text('Luna'), findsOneWidget);
    expect(find.text('Toby'), findsOneWidget);
    expect(find.text('Michi'), findsNothing);
    expect(_seleccionado(tester, 'Luna'), isFalse);
    expect(_seleccionado(tester, 'Toby'), isFalse);
    expect(find.text('Fecha preferida'), findsOneWidget);
    expect(find.text('Elige una fecha'), findsOneWidget);
    expect(find.text('Franja'), findsOneWidget);
    expect(_seleccionado(tester, 'Mañana'), isFalse);
    expect(_seleccionado(tester, 'Tarde'), isFalse);
    expect(find.text('Motivo (opcional)'), findsOneWidget);
    expect(find.text('Ej.: vacunas, control, está decaído'), findsOneWidget);
    expect(find.text('0/200'), findsOneWidget);
  });

  testWidgets('con una sola mascota queda preseleccionada', (tester) async {
    await _abrir(
      tester,
      FakePortalClienteRepository(
        grupos: [
          _grupo(_vinculada('c1', 'Clínica Sol'), [_m('m1', 'Luna')]),
        ],
      ),
    );
    expect(_seleccionado(tester, 'Luna'), isTrue);
  });

  testWidgets('el calendario va de hoy (Bogotá) a hoy + 60 y muestra '
      'fechaLarga', (tester) async {
    await _abrir(tester, FakePortalClienteRepository(grupos: _dosMascotas()));

    await tester.tap(_campoFecha);
    await tester.pumpAndSettle();
    final picker = tester.widget<DatePickerDialog>(
      find.byType(DatePickerDialog),
    );
    expect(DateUtils.dateOnly(picker.firstDate), DateTime(2026, 12, 2));
    expect(DateUtils.dateOnly(picker.lastDate), DateTime(2027, 1, 31));
    await tester.tap(find.text('15'));
    await tester.tap(_aceptar);
    await tester.pumpAndSettle();
    expect(find.text('mar 15/12/2026'), findsOneWidget);
  });

  testWidgets('enviar vacío muestra las tres validaciones y no llama', (
    tester,
  ) async {
    final repo = FakePortalClienteRepository(grupos: _dosMascotas());
    await _abrir(tester, repo);

    await tester.tap(_enviar);
    await tester.pumpAndSettle();

    expect(find.text('Elige la mascota.'), findsOneWidget);
    expect(find.text('Elige una fecha.'), findsOneWidget);
    expect(find.text('Elige mañana o tarde.'), findsOneWidget);
    expect(repo.solicitudes, isEmpty);

    // Elegir corrige cada línea.
    await tester.tap(find.text('Luna'));
    await tester.tap(find.text('Tarde'));
    await tester.pump();
    expect(find.text('Elige la mascota.'), findsNothing);
    expect(find.text('Elige mañana o tarde.'), findsNothing);
  });

  testWidgets('envío completo: registra el día de Bogotá y vuelve con aviso', (
    tester,
  ) async {
    final repo = FakePortalClienteRepository(grupos: _dosMascotas());
    await _abrir(tester, repo);

    await tester.tap(find.text('Toby'));
    await _elegirDia(tester, 15);
    await tester.tap(find.text('Mañana'));
    await tester.enterText(
      find.byWidgetPredicate((w) => w is TextField && w.maxLength == 200),
      '  Vacunas  ',
    );
    await tester.pump();
    await tester.tap(_enviar);
    await tester.pumpAndSettle();

    final s = repo.solicitudes.single;
    expect(s.mascotaId, 'm2');
    expect(s.fecha, deBogota(2026, 12, 15, 12));
    expect(diaBogota(s.fecha), DateTime.utc(2026, 12, 15));
    expect(s.franja, 'manana');
    expect(s.motivo, 'Vacunas');
    expect(find.byType(SolicitudCitaScreen), findsNothing);
    expect(find.text('Ir'), findsOneWidget);
    expect(
      find.text('Solicitud enviada. Clínica Sol te confirmará la hora.'),
      findsOneWidget,
    );
  });

  testWidgets('motivo en blanco viaja como null; tarde -> "tarde"', (
    tester,
  ) async {
    final repo = FakePortalClienteRepository(grupos: _dosMascotas());
    await _abrir(tester, repo);

    await tester.tap(find.text('Luna'));
    await _elegirDia(tester, 3);
    await tester.tap(find.text('Tarde'));
    await tester.tap(_enviar);
    await tester.pumpAndSettle();

    final s = repo.solicitudes.single;
    expect(s.franja, 'tarde');
    expect(s.motivo, isNull);
  });

  for (final (nombre, failure) in [
    ('tope', const PortalFailure(kTopeSolicitudes)),
    (
      'sin conexión',
      const PortalFailure(kMensajeSinConexionLectura, sinConexion: true),
    ),
    ('no vinculada', const PortalFailure(kMascotaNoVinculada)),
  ]) {
    testWidgets('error del servidor ($nombre): en línea sobre el botón, '
        'conserva los datos', (tester) async {
      final repo = FakePortalClienteRepository(
        grupos: _dosMascotas(),
        errorSolicitar: failure,
      );
      await _abrir(tester, repo);

      await tester.tap(find.text('Luna'));
      await _elegirDia(tester, 15);
      await tester.tap(find.text('Mañana'));
      await tester.tap(_enviar);
      await tester.pumpAndSettle();

      expect(find.text(failure.message), findsOneWidget);
      expect(
        tester.getTopLeft(find.text(failure.message)).dy,
        lessThan(tester.getTopLeft(_enviar).dy),
      );
      expect(
        find.ancestor(
          of: find.byIcon(Icons.error_outline),
          matching: find.byType(Row),
        ),
        findsWidgets,
      );
      expect(find.byType(SolicitudCitaScreen), findsOneWidget);
      expect(_seleccionado(tester, 'Luna'), isTrue);
      expect(_seleccionado(tester, 'Mañana'), isTrue);
      expect(find.text('mar 15/12/2026'), findsOneWidget);
    });
  }

  testWidgets('mientras envía: carga y un segundo toque no llama', (
    tester,
  ) async {
    final bloqueo = Completer<void>();
    final repo = FakePortalClienteRepository(grupos: _dosMascotas());
    await _abrir(tester, repo);

    await tester.tap(find.text('Luna'));
    await _elegirDia(tester, 15);
    await tester.tap(find.text('Mañana'));
    repo.bloqueo = bloqueo;
    await tester.tap(_enviar);
    await tester.pump();
    expect(tester.widget<AppButton>(_enviar).isLoading, isTrue);
    await tester.tap(_enviar, warnIfMissed: false);
    await tester.pump();
    expect(repo.solicitudes, hasLength(1));
    bloqueo.complete();
    await tester.pumpAndSettle();
  });

  testWidgets('sin mascotas en esta clínica: copia y contacto', (tester) async {
    await _abrir(
      tester,
      FakePortalClienteRepository(
        grupos: [
          _grupo(_vinculada('c2', 'Vet Norte'), [_m('m3', 'Michi')]),
        ],
      ),
    );

    expect(
      find.text(
        'Tu veterinario aún no tiene mascotas registradas a tu nombre en '
        'esta clínica.',
      ),
      findsOneWidget,
    );
    expect(_enviar, findsNothing);
    await tester.tap(find.text('Contactar a la veterinaria'));
    await tester.pumpAndSettle();
    expect(find.text('Agendar cita en Clínica Sol'), findsOneWidget);
  });

  testWidgets('clínica fuera del directorio', (tester) async {
    await _abrir(
      tester,
      FakePortalClienteRepository(grupos: _dosMascotas()),
      dir: _directorio(existe: false),
    );
    expect(
      find.text('Esta veterinaria ya no está en el directorio.'),
      findsOneWidget,
    );
    expect(_enviar, findsNothing);
  });

  testWidgets('el motivo se corta en 200', (tester) async {
    await _abrir(tester, FakePortalClienteRepository(grupos: _dosMascotas()));
    final campo = find.byWidgetPredicate(
      (w) => w is TextField && w.maxLength == 200,
    );
    await tester.enterText(campo, 'a' * 250);
    await tester.pump();
    expect(tester.widget<TextField>(campo).controller!.text, hasLength(200));
    expect(find.text('200/200'), findsOneWidget);
  });

  testWidgets('tema oscuro sin excepciones', (tester) async {
    await _abrir(
      tester,
      FakePortalClienteRepository(grupos: _dosMascotas()),
      tema: AppTheme.dark,
    );
    await tester.tap(_enviar);
    await tester.pumpAndSettle();
    expect(find.text('Elige la mascota.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
