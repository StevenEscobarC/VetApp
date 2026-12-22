import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:vetapp/core/theme/app_theme.dart';
import 'package:vetapp/core/utils/lanzador_externo.dart';
import 'package:vetapp/core/widgets/buttons/app_button.dart';
import 'package:vetapp/core/widgets/status/app_bloque_error.dart';
import 'package:vetapp/core/widgets/status/app_inicial.dart';
import 'package:vetapp/features/auth/data/repositories/supabase_auth_repository.dart';
import 'package:vetapp/features/auth/presentation/providers/auth_providers.dart';
import 'package:vetapp/features/directory/data/repositories/supabase_directorio_repository.dart';
import 'package:vetapp/features/directory/domain/clinica_directorio.dart';
import 'package:vetapp/features/directory/domain/directorio_failure.dart';
import 'package:vetapp/features/directory/domain/resena.dart';
import 'package:vetapp/features/directory/presentation/screens/clinica_detalle_screen.dart';
import 'package:vetapp/features/directory/presentation/widgets/resena_fila.dart';

import 'helpers/fake_auth.dart';
import 'helpers/fake_directorio.dart';
import 'helpers/fake_url_launcher.dart';
import 'helpers/router_harness.dart';

// Fixtures de test/telefono_co_test.dart (números ficticios).
const _celular = '300 123 4567';
const _fijo = '6012345678';

const _mensaje =
    'Hola, Clínica Sol. Quisiera agendar una cita para mi mascota. '
    'Encontré su veterinaria en VetApp.';

const _cliente = AuthProfile(
  id: 'cli-user-2',
  nombre: 'María Gómez',
  email: 'maria@vetapp.co',
  rol: 'CLIENTE',
  telefono: '',
  clinicaId: null,
  clinicaNombre: null,
);

final _t0 = DateTime.utc(2026, 11, 1, 15);

Resena _resena(
  String id,
  String autor, {
  int estrellas = 4,
  bool mia = false,
  bool oculta = false,
}) => Resena(
  id: id,
  autor: autor,
  estrellas: estrellas,
  comentario: 'Comentario de $autor',
  creadaEn: _t0,
  actualizadaEn: _t0,
  esMia: mia,
  oculta: oculta,
);

ClinicaDirectorio _clinica({
  String telefono = _celular,
  String direccion = 'Calle 1 # 2-3',
  String? horario,
  double? calificacion = 4.6,
  int numResenas = 12,
}) => ClinicaDirectorio(
  id: 'c1',
  nombre: 'Clínica Sol',
  ciudad: 'Bogotá',
  direccion: direccion,
  telefono: telefono,
  horario: horario,
  calificacion: calificacion,
  numResenas: numResenas,
);

DetalleClinica _detalle({
  ClinicaDirectorio? clinica,
  bool vinculado = false,
  Resena? miResena,
  List<Resena>? recientes,
  int? total,
  bool enDirectorio = true,
  bool puedeResenar = true,
}) {
  final r =
      recientes ??
      [
        _resena('r1', 'Ana P.'),
        _resena('r2', 'Luis M.'),
        _resena('r3', 'Eva R.'),
      ];
  return DetalleClinica(
    clinica: clinica ?? _clinica(),
    vinculado: vinculado,
    miResena: miResena,
    recientes: r,
    totalResenas: total ?? 12,
    enDirectorio: enDirectorio,
    puedeResenar: puedeResenar,
  );
}

List<RouteBase> get _rutas => [
  GoRoute(
    path: '/cliente',
    builder: (_, _) => const Scaffold(body: Text('Pantalla directorio')),
    routes: [
      GoRoute(
        path: 'clinica/:id',
        builder: (_, state) =>
            ClinicaDetalleScreen(clinicaId: state.pathParameters['id']!),
        routes: [
          GoRoute(
            path: 'resenas',
            builder: (_, state) => Scaffold(
              body: Text('Pantalla reseñas ${state.pathParameters['id']}'),
            ),
          ),
          GoRoute(
            path: 'solicitar',
            builder: (_, state) => Scaffold(
              body: Text('Pantalla solicitar ${state.pathParameters['id']}'),
            ),
          ),
        ],
      ),
      GoRoute(
        path: 'vincular',
        builder: (_, _) => const Scaffold(body: Text('Pantalla vincular')),
      ),
    ],
  ),
];

Future<FakeLanzadorExterno> _pump(
  WidgetTester tester,
  FakeDirectorioRepository repo, {
  bool asentar = true,
}) async {
  await tester.binding.setSurfaceSize(const Size(800, 2400));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  final lanzador = FakeLanzadorExterno();
  await tester.pumpWidget(
    routerHarness(
      initialLocation: '/cliente/clinica/c1',
      routes: _rutas,
      overrides: [
        ...directorioOverrides(repo: repo),
        lanzadorExternoProvider.overrideWithValue(lanzador),
        authProfileProvider.overrideWith(
          () => FakeAuthProfileNotifier(profile: _cliente),
        ),
      ],
    ),
  );
  if (asentar) await tester.pumpAndSettle();
  return lanzador;
}

/// Las reseñas recientes salen de `resenas_clinica` (como en el servidor,
/// la mía también llega y el detalle la filtra).
FakeDirectorioRepository _repo(DetalleClinica? d) => FakeDirectorioRepository(
  detalles: {'c1': ?d},
  resenasPorClinica: {
    if (d != null) 'c1': [?d.miResena, ...d.recientes],
  },
);

Finder get _verMas =>
    find.byWidgetPredicate((w) => w is AppButton && w.label == 'Ver más');

void main() {
  group('encabezado y resumen', () {
    testWidgets('nombre como encabezado, ciudad, inicial 64 y resumen', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await _pump(tester, _repo(_detalle()));
      expect(find.text('Veterinaria'), findsOneWidget);
      expect(find.text('Clínica Sol'), findsOneWidget);
      expect(
        tester.getSemantics(find.text('Clínica Sol')),
        isSemantics(isHeader: true, label: 'Clínica Sol'),
      );
      expect(find.text('Bogotá'), findsOneWidget);
      expect(
        find.byWidgetPredicate((w) => w is AppInicial && w.size == 64),
        findsOneWidget,
      );
      expect(find.text('4,6'), findsOneWidget);
      expect(find.text('12 reseñas'), findsOneWidget);
      handle.dispose();
    });
  });

  group('contacto', () {
    testWidgets('celular: Llamar y WhatsApp abren sus enlaces', (tester) async {
      final lanzador = await _pump(tester, _repo(_detalle()));
      expect(find.text('Contacto'), findsOneWidget);
      expect(find.text(_celular), findsOneWidget);
      expect(find.text('Llamar'), findsOneWidget);
      await tester.tap(find.text('Llamar'));
      await tester.pumpAndSettle();
      expect(lanzador.abiertos.single.toString(), 'tel:+573001234567');

      await tester.tap(find.text('Escribir por WhatsApp'));
      await tester.pumpAndSettle();
      final wa = lanzador.abiertos.last;
      expect(wa.host, 'wa.me');
      expect(wa.path, '/573001234567');
      expect(wa.queryParameters['text'], _mensaje);
    });

    testWidgets('fijo: sin fila de WhatsApp', (tester) async {
      await _pump(tester, _repo(_detalle(clinica: _clinica(telefono: _fijo))));
      expect(find.text('Llamar'), findsOneWidget);
      expect(find.text('Escribir por WhatsApp'), findsNothing);
    });

    testWidgets('horario: oculto si está vacío, visible con saltos', (
      tester,
    ) async {
      await _pump(tester, _repo(_detalle()));
      expect(find.byIcon(Icons.schedule_outlined), findsNothing);
      expect(find.text('Calle 1 # 2-3'), findsOneWidget);
    });

    testWidgets('horario con saltos de línea', (tester) async {
      const horario = 'Lun a vie 8:00 a. m. - 6:00 p. m.\nSáb 9:00 a. m.';
      await _pump(tester, _repo(_detalle(clinica: _clinica(horario: horario))));
      expect(find.byIcon(Icons.schedule_outlined), findsOneWidget);
      expect(find.text(horario), findsOneWidget);
    });

    testWidgets('sin datos: aviso de contacto vacío', (tester) async {
      await _pump(
        tester,
        _repo(
          _detalle(
            clinica: _clinica(telefono: '', direccion: ''),
          ),
        ),
      );
      expect(
        find.text('Esta veterinaria no ha publicado datos de contacto.'),
        findsOneWidget,
      );
      expect(find.text('Llamar'), findsNothing);
    });

    testWidgets('si el lanzador falla, avisa', (tester) async {
      final lanzador = await _pump(tester, _repo(_detalle()));
      lanzador.resultado = false;
      await tester.tap(find.text('Escribir por WhatsApp'));
      await tester.pumpAndSettle();
      expect(
        find.text('No pudimos abrir WhatsApp. Inténtalo de nuevo.'),
        findsOneWidget,
      );
      await tester.tap(find.text('Llamar'));
      await tester.pumpAndSettle();
      expect(
        find.text('No pudimos abrir el teléfono. Inténtalo de nuevo.'),
        findsOneWidget,
      );
    });
  });

  group('reseñas', () {
    testWidgets('con mi reseña: Tu reseña primero, Editar y Eliminar', (
      tester,
    ) async {
      await _pump(
        tester,
        _repo(_detalle(miResena: _resena('m1', 'María G.', mia: true))),
      );
      expect(find.text('Tu reseña'), findsOneWidget);
      expect(find.text('Editar'), findsOneWidget);
      expect(find.text('Eliminar'), findsOneWidget);
      expect(find.text('Calificar'), findsNothing);
      final yTu = tester.getTopLeft(find.text('María G.')).dy;
      final yAna = tester.getTopLeft(find.text('Ana P.')).dy;
      expect(yTu, lessThan(yAna));

      await tester.tap(find.text('Editar'));
      await tester.pumpAndSettle();
      expect(find.text('Editar tu reseña'), findsOneWidget);
    });

    testWidgets('Eliminar abre el diálogo de confirmación', (tester) async {
      await _pump(
        tester,
        _repo(_detalle(miResena: _resena('m1', 'María G.', mia: true))),
      );
      await tester.tap(find.text('Eliminar'));
      await tester.pumpAndSettle();
      expect(find.text('¿Eliminar tu reseña?'), findsOneWidget);
    });

    testWidgets('sin mi reseña: Calificar abre la hoja en modo crear', (
      tester,
    ) async {
      await _pump(tester, _repo(_detalle()));
      expect(find.text('Tu reseña'), findsNothing);
      expect(find.byType(ResenaFila), findsNWidgets(3));
      await tester.tap(find.text('Calificar'));
      await tester.pumpAndSettle();
      expect(find.text('Calificar Clínica Sol'), findsOneWidget);
    });

    testWidgets('Ver más con más de 3 y lleva a la lista', (tester) async {
      await _pump(tester, _repo(_detalle()));
      await tester.tap(find.text('Ver más'));
      await tester.pumpAndSettle();
      expect(find.text('Pantalla reseñas c1'), findsOneWidget);
    });

    testWidgets('Ver más: texto y luego chevron de 20 fuera de la semántica '
        '(W-04)', (tester) async {
      await _pump(tester, _repo(_detalle()));
      final texto = find.descendant(
        of: _verMas,
        matching: find.text('Ver más'),
      );
      final chevron = find.descendant(
        of: _verMas,
        matching: find.byIcon(Icons.chevron_right),
      );
      expect(texto, findsOneWidget);
      expect(chevron, findsOneWidget);
      expect(
        tester.getTopLeft(texto).dx,
        lessThan(tester.getTopLeft(chevron).dx),
      );
      expect(tester.widget<Icon>(chevron).size, 20);
      expect(
        find.ancestor(
          of: chevron,
          matching: find.byWidgetPredicate(
            (w) => w is ExcludeSemantics && w.excluding,
          ),
        ),
        findsWidgets,
      );
      await tester.tap(texto);
      await tester.pumpAndSettle();
      expect(find.text('Pantalla reseñas c1'), findsOneWidget);
    });

    testWidgets('si fallan las reseñas, solo su bloque muestra el error '
        '(W-03)', (tester) async {
      final repo = _repo(_detalle())
        ..errorResenas = const DirectorioFailure(kErrorResenas);
      await _pump(tester, repo);
      expect(find.text('No pudimos cargar las reseñas.'), findsOneWidget);
      expect(find.text('Reintentar'), findsOneWidget);
      expect(find.byType(AppBloqueError), findsOneWidget);
      expect(find.text('Reseñas'), findsOneWidget);
      expect(find.text('Contacto'), findsOneWidget);
      expect(find.text('4,6'), findsOneWidget);
      expect(find.text('12 reseñas'), findsOneWidget);
      expect(find.text('Calificar'), findsOneWidget);
      expect(find.text('Agendar cita'), findsOneWidget);
      expect(find.text('No pudimos cargar esta veterinaria.'), findsNothing);
      expect(find.byType(ResenaFila), findsNothing);
      final yEncabezado = tester.getTopLeft(find.text('Reseñas')).dy;
      final yError = tester
          .getTopLeft(find.text('No pudimos cargar las reseñas.'))
          .dy;
      expect(yEncabezado, lessThan(yError));
    });

    testWidgets('sin señal: el bloque de reseñas muestra el texto offline', (
      tester,
    ) async {
      final repo = _repo(_detalle())
        ..errorResenas = const DirectorioFailure(
          kMensajeSinConexionLectura,
          sinConexion: true,
        );
      await _pump(tester, repo);
      expect(find.text(kMensajeSinConexionLectura), findsOneWidget);
      expect(find.byIcon(Icons.wifi_off), findsOneWidget);
      expect(find.text('Clínica Sol'), findsOneWidget);
      expect(find.text('Contacto'), findsOneWidget);
      expect(find.text('Agendar cita'), findsOneWidget);
    });

    testWidgets('Reintentar relee las reseñas y la mía no se repite', (
      tester,
    ) async {
      final repo = _repo(
        _detalle(miResena: _resena('m1', 'María G.', mia: true)),
      )..errorResenas = const DirectorioFailure(kErrorResenas);
      await _pump(tester, repo);
      expect(find.text('No pudimos cargar las reseñas.'), findsOneWidget);
      final antes = repo.llamadas.where((l) => l == 'resenas:c1').length;

      repo.errorResenas = null;
      await tester.tap(find.text('Reintentar'));
      await tester.pumpAndSettle();
      final despues = repo.llamadas.where((l) => l == 'resenas:c1').length;
      expect(despues, greaterThan(antes));
      expect(find.text('No pudimos cargar las reseñas.'), findsNothing);
      expect(find.text('Tu reseña'), findsOneWidget);
      // La mía solo en "Tu reseña"; las 3 ajenas debajo.
      expect(find.text('María G.'), findsOneWidget);
      expect(find.byType(ResenaFila), findsNWidgets(4));
      expect(find.text('Ana P.'), findsOneWidget);
      expect(find.text('Luis M.'), findsOneWidget);
      expect(find.text('Eva R.'), findsOneWidget);
    });

    testWidgets('sin Ver más con 3 o menos', (tester) async {
      await _pump(tester, _repo(_detalle(total: 3)));
      expect(find.text('Ver más'), findsNothing);
    });

    testWidgets('sin reseñas: resumen vacío y solo Calificar', (tester) async {
      await _pump(
        tester,
        _repo(
          _detalle(
            clinica: _clinica(calificacion: null, numResenas: 0),
            recientes: const [],
            total: 0,
          ),
        ),
      );
      expect(find.text('Sin reseñas todavía'), findsOneWidget);
      expect(find.text('Calificar'), findsOneWidget);
      expect(find.byType(ResenaFila), findsNothing);
      expect(find.text('Ver más'), findsNothing);
    });
  });

  group('quién puede calificar', () {
    testWidgets('sin visita: una línea en vez de Calificar', (tester) async {
      await _pump(
        tester,
        _repo(
          _detalle(
            clinica: _clinica(calificacion: null, numResenas: 0),
            recientes: const [],
            total: 0,
            puedeResenar: false,
          ),
        ),
      );
      expect(
        find.text(
          'Podrás calificar esta veterinaria después de tu primera visita.',
        ),
        findsOneWidget,
      );
      expect(find.text('Calificar'), findsNothing);
      expect(find.text('Sin reseñas todavía'), findsOneWidget);
      expect(
        find.text('Sé el primero en calificar esta veterinaria.'),
        findsNothing,
      );
    });

    testWidgets('mi reseña oculta: se ve con su nota, sin acciones', (
      tester,
    ) async {
      await _pump(
        tester,
        _repo(
          _detalle(
            miResena: _resena('m1', 'María G.', mia: true, oculta: true),
            puedeResenar: false,
          ),
        ),
      );
      expect(find.text('Comentario de María G.'), findsOneWidget);
      expect(
        find.text(
          'Solo tú ves esta reseña. La ocultamos porque incumple las normas o '
          'porque la escribiste antes de tu primera visita.',
        ),
        findsOneWidget,
      );
      for (final accion in ['Editar', 'Eliminar', 'Calificar']) {
        expect(find.text(accion), findsNothing, reason: accion);
      }
    });

    testWidgets('oculta por ser previa a la visita: se puede escribir otra', (
      tester,
    ) async {
      await _pump(
        tester,
        _repo(
          _detalle(
            miResena: _resena('m1', 'María G.', mia: true, oculta: true),
          ),
        ),
      );
      expect(
        find.text(
          'Ocultamos esta reseña porque la escribiste antes de tu primera '
          'visita. Ya puedes escribir una nueva para reemplazarla.',
        ),
        findsOneWidget,
      );
      expect(find.text('Editar'), findsNothing);
      await tester.tap(find.text('Calificar'));
      await tester.pumpAndSettle();
      expect(find.text('Calificar Clínica Sol'), findsOneWidget);
      expect(find.text('Publicar reseña'), findsOneWidget);
    });
  });

  group('clínica fuera del directorio', () {
    testWidgets('el dueño vinculado ve contacto y agenda, sin reseñas', (
      tester,
    ) async {
      final repo = _repo(
        _detalle(
          clinica: _clinica(calificacion: null, numResenas: 0),
          vinculado: true,
          recientes: const [],
          total: 0,
          enDirectorio: false,
          puedeResenar: false,
        ),
      );
      await _pump(tester, repo);
      expect(find.text('Clínica Sol'), findsOneWidget);
      expect(find.text('Contacto'), findsOneWidget);
      for (final texto in ['Reseñas', 'Sin reseñas todavía', 'Calificar']) {
        expect(find.text(texto), findsNothing, reason: texto);
      }
      expect(find.textContaining('Podrás calificar'), findsNothing);
      expect(repo.llamadas, isNot(contains('resenas:c1')));

      await tester.tap(find.text('Agendar cita'));
      await tester.pumpAndSettle();
      expect(find.text('Pantalla solicitar c1'), findsOneWidget);
    });
  });

  group('menú de una reseña ajena', () {
    testWidgets('cada ajena tiene menú de 48 con etiqueta; la mía, no', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await _pump(
        tester,
        _repo(_detalle(miResena: _resena('m1', 'María G.', mia: true))),
      );
      expect(find.byIcon(Icons.more_vert), findsNWidgets(3));
      final menu = find.bySemanticsLabel('Opciones de la reseña de Ana P.');
      expect(menu, findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('reseña de María G.')), findsNothing);
      final boton = tester.getSize(
        find.ancestor(
          of: find.byIcon(Icons.more_vert).first,
          matching: find.byType(IconButton),
        ),
      );
      expect(boton.width, greaterThanOrEqualTo(48));
      expect(boton.height, greaterThanOrEqualTo(48));
      handle.dispose();
    });

    testWidgets('bloquear: explica, confirma y las reseñas desaparecen', (
      tester,
    ) async {
      final repo = _repo(_detalle());
      await _pump(tester, repo);
      await tester.tap(find.byIcon(Icons.more_vert).first);
      await tester.pumpAndSettle();
      expect(find.text('Reportar reseña'), findsOneWidget);
      await tester.tap(find.text('Bloquear autor'));
      await tester.pumpAndSettle();
      expect(find.text('¿Bloquear a Ana P.?'), findsOneWidget);
      expect(
        find.text(
          'Dejarás de ver sus reseñas en todas las veterinarias. No le '
          'avisaremos y la calificación no cambia. Puedes desbloquear a esta '
          'persona en Cuenta > Autores bloqueados.',
        ),
        findsOneWidget,
      );
      await tester.tap(find.text('Cancelar'));
      await tester.pumpAndSettle();
      expect(repo.llamadas, isNot(contains('bloquear:r1')));

      await tester.tap(find.byIcon(Icons.more_vert).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Bloquear autor'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Bloquear'));
      await tester.pumpAndSettle();
      expect(repo.llamadas, contains('bloquear:r1'));
      expect(find.text('Ana P.'), findsNothing);
      expect(find.text('Luis M.'), findsOneWidget);
      expect(
        find.text('Autor bloqueado. Ya no verás sus reseñas.'),
        findsOneWidget,
      );
    });

    testWidgets('si bloquear falla, avisa y no quita nada', (tester) async {
      final repo = _repo(_detalle())
        ..errorEscritura = const DirectorioFailure(kErrorBloquearAutor);
      await _pump(tester, repo);
      await tester.tap(find.byIcon(Icons.more_vert).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Bloquear autor'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Bloquear'));
      await tester.pumpAndSettle();
      expect(find.text(kErrorBloquearAutor), findsOneWidget);
      expect(find.text('Ana P.'), findsOneWidget);
    });
  });

  group('Agendar cita', () {
    testWidgets('vinculado: va a solicitar', (tester) async {
      await _pump(tester, _repo(_detalle(vinculado: true)));
      await tester.tap(find.text('Agendar cita'));
      await tester.pumpAndSettle();
      expect(find.text('Pantalla solicitar c1'), findsOneWidget);
    });

    testWidgets('no vinculado: abre la hoja de contacto', (tester) async {
      await _pump(tester, _repo(_detalle()));
      await tester.tap(find.text('Agendar cita'));
      await tester.pumpAndSettle();
      expect(find.text('Agendar cita en Clínica Sol'), findsOneWidget);
    });
  });

  group('estados', () {
    testWidgets('cargando: esqueletos y sin CTA', (tester) async {
      final repo = _repo(_detalle())..bloqueo = Completer<void>();
      await _pump(tester, repo, asentar: false);
      await tester.pump();
      expect(find.byKey(const ValueKey('detalle-esqueleto')), findsOneWidget);
      expect(find.text('Agendar cita'), findsNothing);
      repo.bloqueo!.complete();
      await tester.pumpAndSettle();
      expect(find.text('Agendar cita'), findsOneWidget);
    });

    testWidgets('error: bloque con Reintentar y sin CTA', (tester) async {
      final repo = _repo(_detalle())
        ..error = const DirectorioFailure(kErrorDetalle);
      await _pump(tester, repo);
      expect(find.byType(AppBloqueError), findsOneWidget);
      expect(find.text('No pudimos cargar esta veterinaria.'), findsOneWidget);
      expect(find.byIcon(Icons.error_outline), findsOneWidget);
      expect(find.text('Agendar cita'), findsNothing);

      repo.error = null;
      await tester.tap(find.text('Reintentar'));
      await tester.pumpAndSettle();
      expect(find.text('Clínica Sol'), findsOneWidget);
      expect(find.text('Agendar cita'), findsOneWidget);
    });

    testWidgets('sin conexión: texto offline y wifi_off', (tester) async {
      final repo = _repo(_detalle())
        ..error = const DirectorioFailure(
          kMensajeSinConexionLectura,
          sinConexion: true,
        );
      await _pump(tester, repo);
      expect(find.text(kMensajeSinConexionLectura), findsOneWidget);
      expect(find.byIcon(Icons.wifi_off), findsOneWidget);
      expect(find.text('Agendar cita'), findsNothing);
    });

    testWidgets('no encontrada: aviso y Volver al directorio', (tester) async {
      await _pump(tester, _repo(null));
      expect(
        find.text('Esta veterinaria ya no está en el directorio.'),
        findsOneWidget,
      );
      expect(find.text('Agendar cita'), findsNothing);
      await tester.tap(find.text('Volver al directorio'));
      await tester.pumpAndSettle();
      expect(find.text('Pantalla directorio'), findsOneWidget);
    });

    testWidgets('deslizar para refrescar relee el detalle', (tester) async {
      final repo = _repo(_detalle());
      await _pump(tester, repo);
      final antes = repo.llamadas.where((l) => l == 'detalle:c1').length;
      // La superficie mide 2400: el indicador se arma con más de un 25 %.
      await tester.fling(find.byType(ListView), const Offset(0, 1000), 1000);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      final despues = repo.llamadas.where((l) => l == 'detalle:c1').length;
      expect(despues, greaterThan(antes));
      expect(find.text('Clínica Sol'), findsOneWidget);
    });

    testWidgets('oscuro: se pinta sin excepciones', (tester) async {
      await tester.binding.setSurfaceSize(const Size(800, 2400));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        ProviderScope(
          retry: (retryCount, error) => null,
          overrides: [
            ...directorioOverrides(
              repo: _repo(
                _detalle(miResena: _resena('m1', 'María G.', mia: true)),
              ),
            ),
            authProfileProvider.overrideWith(
              () => FakeAuthProfileNotifier(profile: _cliente),
            ),
          ],
          child: MaterialApp.router(
            theme: AppTheme.dark,
            routerConfig: GoRouter(
              initialLocation: '/cliente/clinica/c1',
              routes: _rutas,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Clínica Sol'), findsOneWidget);
      expect(
        Theme.of(tester.element(find.text('Clínica Sol'))).brightness,
        Brightness.dark,
      );
    });
  });
}
