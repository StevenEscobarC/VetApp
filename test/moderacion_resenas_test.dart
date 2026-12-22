import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:vetapp/core/theme/app_theme.dart';
import 'package:vetapp/core/widgets/buttons/app_button.dart';
import 'package:vetapp/features/auth/data/repositories/supabase_auth_repository.dart';
import 'package:vetapp/features/auth/presentation/providers/auth_providers.dart';
import 'package:vetapp/features/directory/data/repositories/supabase_directorio_repository.dart';
import 'package:vetapp/features/directory/domain/clinica_directorio.dart';
import 'package:vetapp/features/directory/domain/directorio_failure.dart';
import 'package:vetapp/features/directory/domain/moderacion_resenas.dart';
import 'package:vetapp/features/directory/domain/resena.dart';
import 'package:vetapp/features/directory/presentation/screens/autores_bloqueados_screen.dart';
import 'package:vetapp/features/directory/presentation/screens/clinica_detalle_screen.dart';
import 'package:vetapp/features/directory/presentation/screens/resenas_screen.dart';
import 'package:vetapp/features/directory/presentation/widgets/reportar_resena_sheet.dart';

import 'helpers/fake_auth.dart';
import 'helpers/fake_directorio.dart';

final _t0 = DateTime.utc(2026, 11, 1, 15);

Resena _resena(
  String id,
  String autor, {
  bool mia = false,
  bool oculta = false,
}) => Resena(
  id: id,
  autor: autor,
  estrellas: 2,
  comentario: 'Comentario de $autor',
  creadaEn: _t0,
  actualizadaEn: _t0,
  esMia: mia,
  oculta: oculta,
);

const _clinica = ClinicaDirectorio(
  id: 'cli-1',
  nombre: 'Clínica Patitas',
  ciudad: 'Bogotá',
  direccion: 'Calle 1 # 2-3',
  telefono: '300 123 4567',
  calificacion: 4.6,
  numResenas: 2,
);

/// Clínica `cli-1` con 2 reseñas ajenas; [visible] false deja `detalle` en
/// `null`, como responde el servidor al veterinario de una clínica oculta.
FakeDirectorioRepository _repo({
  bool visible = true,
  List<Resena>? resenas,
  Resena? mia,
  List<AutorBloqueado>? bloqueados,
}) => FakeDirectorioRepository(
  detalles: {
    if (visible)
      'cli-1': DetalleClinica(
        clinica: _clinica,
        vinculado: true,
        miResena: mia,
        totalResenas: 2,
        puedeResenar: false,
      ),
  },
  resenasPorClinica: {
    'cli-1': resenas ?? [_resena('r1', 'Ana P.'), _resena('r2', 'Luis M.')],
  },
  bloqueados: bloqueados,
);

Future<void> _pump(
  WidgetTester tester,
  Widget pantalla,
  FakeDirectorioRepository repo, {
  AuthProfile perfil = clienteProfile,
  Size tamano = const Size(800, 2400),
  double escala = 1,
  ThemeData? tema,
  bool asentar = true,
}) async {
  tester.view.physicalSize = tamano;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      retry: (retryCount, error) => null,
      overrides: [
        ...directorioOverrides(repo: repo),
        authProfileProvider.overrideWith(
          () => FakeAuthProfileNotifier(profile: perfil),
        ),
      ],
      child: MaterialApp.router(
        theme: tema ?? AppTheme.light,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(escala)),
          child: child!,
        ),
        routerConfig: GoRouter(
          routes: [GoRoute(path: '/', builder: (_, _) => pantalla)],
        ),
      ),
    ),
  );
  if (asentar) await tester.pumpAndSettle();
}

Widget _host(void Function(BuildContext) abrir) => Scaffold(
  body: Builder(
    builder: (context) => Center(
      child: AppButton(
        label: 'Abrir',
        expand: false,
        onPressed: () => abrir(context),
      ),
    ),
  ),
);

Future<void> _tocar(WidgetTester tester, String texto) async {
  await tester.ensureVisible(find.text(texto));
  await tester.pumpAndSettle();
  await tester.tap(find.text(texto));
  await tester.pumpAndSettle();
}

AppButton _enviar(WidgetTester tester) => tester.widget<AppButton>(
  find.byWidgetPredicate((w) => w is AppButton && w.label == 'Enviar reporte'),
);

final _bloqueado = AutorBloqueado(
  id: 'b1',
  autor: 'Ana P.',
  // 02:00 UTC del 16 es todavía el 15 en Bogotá.
  bloqueadoEn: DateTime.utc(2026, 11, 16, 2),
);

void main() {
  group('hoja Reportar reseña', () {
    Future<void> abrir(
      WidgetTester tester,
      FakeDirectorioRepository repo,
    ) async {
      await _pump(
        tester,
        _host((c) => showReportarResenaSheet(c, _resena('r1', 'Ana P.'))),
        repo,
      );
      await _tocar(tester, 'Abrir');
    }

    testWidgets('motivos en español; Enviar espera un motivo', (tester) async {
      await abrir(tester, _repo());
      expect(find.text('Reportar reseña'), findsOneWidget);
      expect(find.text('¿Qué pasa con la reseña de Ana P.?'), findsOneWidget);
      for (final motivo in [
        'Es ofensiva o irrespetuosa',
        'Es falsa o engañosa',
        'Es publicidad o spam',
        'Muestra datos personales',
        'Otro motivo',
      ]) {
        expect(find.text(motivo), findsOneWidget);
      }
      expect(find.text('0/300'), findsOneWidget);
      expect(_enviar(tester).onPressed, isNull);
    });

    testWidgets('envía, cierra y dice quién revisa y quién no se entera', (
      tester,
    ) async {
      final repo = _repo();
      await abrir(tester, repo);
      await _tocar(tester, 'Muestra datos personales');
      await tester.enterText(find.byType(TextFormField), ' Sale un teléfono ');
      await _tocar(tester, 'Enviar reporte');
      expect(repo.reportadas.single.motivo, MotivoReporte.datosPersonales);
      expect(repo.reportadas.single.detalle, 'Sale un teléfono');
      expect(find.text('Reportar reseña'), findsNothing);
      expect(
        find.text(
          'Gracias por avisarnos. Nuestro equipo revisará la reseña. No le '
          'diremos a la clínica que la reportaste.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('ya reportada: lo dice sin tratarlo como error', (
      tester,
    ) async {
      await abrir(tester, _repo()..yaReportada = true);
      await _tocar(tester, 'Otro motivo');
      await _tocar(tester, 'Enviar reporte');
      expect(
        find.text(
          'Ya habías reportado esta reseña. No hace falta enviarla otra vez.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('mientras envía: botón cargando y no se cierra', (
      tester,
    ) async {
      final repo = _repo()..bloqueoModeracion = Completer<void>();
      await abrir(tester, repo);
      await _tocar(tester, 'Es publicidad o spam');
      await tester.tap(find.text('Enviar reporte'));
      await tester.pump();
      expect(_enviar(tester).isLoading, isTrue);
      await tester.binding.handlePopRoute();
      await tester.pump();
      expect(find.text('Reportar reseña'), findsOneWidget);
      repo.bloqueoModeracion!.complete();
      await tester.pumpAndSettle();
      expect(repo.reportadas, hasLength(1));
    });

    testWidgets('un fallo se muestra en la hoja y se puede reintentar', (
      tester,
    ) async {
      final repo = _repo()
        ..errorEscritura = const DirectorioFailure(kTopeReportes);
      await abrir(tester, repo);
      await _tocar(tester, 'Es falsa o engañosa');
      await _tocar(tester, 'Enviar reporte');
      expect(find.text(kTopeReportes), findsOneWidget);
      expect(_enviar(tester).onPressed, isNotNull);
      repo.errorEscritura = null;
      await _tocar(tester, 'Enviar reporte');
      expect(repo.reportadas, hasLength(1));
    });

    testWidgets('un detalle largo en code points no viaja', (tester) async {
      final repo = _repo();
      await abrir(tester, repo);
      await _tocar(tester, 'Otro motivo');
      // 100 grafemas de 7 code points: pasan el contador, no el servidor.
      await tester.enterText(find.byType(TextFormField), '👨‍👩‍👧‍👦' * 100);
      await _tocar(tester, 'Enviar reporte');
      expect(
        find.text('Tu detalle es muy largo. Acórtalo un poco.'),
        findsOneWidget,
      );
      expect(repo.reportadas, isEmpty);
    });
  });

  group('Autores bloqueados', () {
    testWidgets('lista con fecha de Bogotá y desbloquear', (tester) async {
      final handle = tester.ensureSemantics();
      final repo = _repo(bloqueados: [_bloqueado]);
      await _pump(tester, const AutoresBloqueadosScreen(), repo);
      expect(find.text('Autores bloqueados'), findsOneWidget);
      expect(find.text('Ana P.'), findsOneWidget);
      expect(find.text('Bloqueado el 15/11/2026'), findsOneWidget);
      expect(find.bySemanticsLabel('Desbloquear a Ana P.'), findsOneWidget);
      await _tocar(tester, 'Desbloquear');
      expect(repo.llamadas, contains('desbloquear:b1'));
      expect(find.text('Ana P.'), findsNothing);
      expect(find.text('No has bloqueado a nadie.'), findsOneWidget);
      expect(
        find.text('Autor desbloqueado. Volverás a ver sus reseñas.'),
        findsOneWidget,
      );
      handle.dispose();
    });

    testWidgets('si desbloquear falla, avisa y la fila sigue', (tester) async {
      final repo = _repo(bloqueados: [_bloqueado])
        ..errorEscritura = const DirectorioFailure(kErrorDesbloquearAutor);
      await _pump(tester, const AutoresBloqueadosScreen(), repo);
      await _tocar(tester, 'Desbloquear');
      expect(find.text(kErrorDesbloquearAutor), findsOneWidget);
      expect(find.text('Ana P.'), findsOneWidget);
      expect(find.text('Desbloquear'), findsOneWidget);
    });

    testWidgets('vacío: dice cómo bloquear', (tester) async {
      await _pump(tester, const AutoresBloqueadosScreen(), _repo());
      expect(find.text('No has bloqueado a nadie.'), findsOneWidget);
      expect(
        find.text(
          'Para dejar de ver las reseñas de una persona, abre el menú de una '
          'de ellas y toca "Bloquear autor".',
        ),
        findsOneWidget,
      );
    });

    testWidgets('carga y error con Reintentar', (tester) async {
      final repo = _repo(bloqueados: [_bloqueado])..bloqueo = Completer<void>();
      await _pump(
        tester,
        const AutoresBloqueadosScreen(),
        repo,
        asentar: false,
      );
      await tester.pump();
      expect(
        find.byKey(const ValueKey('bloqueados-esqueleto')),
        findsOneWidget,
      );
      repo.error = const DirectorioFailure(kErrorAutoresBloqueados);
      repo.bloqueo!.complete();
      await tester.pumpAndSettle();
      expect(find.text(kErrorAutoresBloqueados), findsOneWidget);
      repo.error = null;
      await _tocar(tester, 'Reintentar');
      expect(find.text('Ana P.'), findsOneWidget);
    });
  });

  group('Reseñas de tu clínica (veterinario)', () {
    const pantalla = ResenasScreen(clinicaId: 'cli-1', propia: true);
    const ayuda =
        'Si una reseña es ofensiva, falsa o muestra datos personales, abre su '
        'menú y toca "Reportar reseña". Nuestro equipo la revisará.';
    const oculta =
        'Tu clínica no aparece en el directorio. Por ahora los dueños no '
        'pueden ver las reseñas de tu clínica.';

    testWidgets('resumen, cómo reportar y menú; nada de editar', (
      tester,
    ) async {
      await _pump(tester, pantalla, _repo(), perfil: vetColegaProfile);
      expect(find.text('Reseñas de tu clínica'), findsOneWidget);
      expect(find.text('4,6'), findsOneWidget);
      expect(find.text(ayuda), findsOneWidget);
      expect(find.text(oculta), findsNothing);
      expect(find.byIcon(Icons.more_vert), findsNWidgets(2));
      for (final accion in ['Editar', 'Eliminar', 'Calificar', 'Responder']) {
        expect(find.text(accion), findsNothing, reason: accion);
      }
      await tester.tap(find.byIcon(Icons.more_vert).first);
      await tester.pumpAndSettle();
      await _tocar(tester, 'Bloquear autor');
      expect(
        find.textContaining('en Más > Mi perfil > Autores bloqueados.'),
        findsOneWidget,
      );
      await _tocar(tester, 'Bloquear');
      expect(find.text('Ana P.'), findsNothing);
    });

    testWidgets('reportar desde el menú abre la hoja', (tester) async {
      final repo = _repo();
      await _pump(tester, pantalla, repo, perfil: vetProfile);
      await tester.tap(find.byIcon(Icons.more_vert).last);
      await tester.pumpAndSettle();
      await _tocar(tester, 'Reportar reseña');
      await _tocar(tester, 'Es falsa o engañosa');
      await _tocar(tester, 'Enviar reporte');
      expect(repo.reportadas.single.resenaId, 'r2');
    });

    testWidgets('clínica oculta: avisa y lista igual', (tester) async {
      await _pump(tester, pantalla, _repo(visible: false), perfil: vetProfile);
      expect(find.text(oculta), findsOneWidget);
      expect(find.text('Ana P.'), findsOneWidget);
    });

    testWidgets('sin reseñas para mostrar: no afirma que no existan', (
      tester,
    ) async {
      await _pump(
        tester,
        pantalla,
        _repo(resenas: const []),
        perfil: vetProfile,
      );
      expect(
        find.text(
          'No hay reseñas para mostrar. Aquí verás las de los dueños que '
          'atiendes, menos las de autores que bloqueaste.',
        ),
        findsOneWidget,
      );
    });
  });

  group('texto a 2.0 en 320 px sin desbordes', () {
    const angosta = Size(320, 4000);
    final casos = <String, (Widget, FakeDirectorioRepository Function())>{
      'detalle con mi reseña oculta': (
        const ClinicaDetalleScreen(clinicaId: 'cli-1'),
        () => _repo(mia: _resena('m', 'María G.', mia: true, oculta: true)),
      ),
      'detalle sin poder calificar': (
        const ClinicaDetalleScreen(clinicaId: 'cli-1'),
        _repo,
      ),
      'reseñas de tu clínica': (
        const ResenasScreen(clinicaId: 'cli-1', propia: true),
        () => _repo(visible: false),
      ),
      'autores bloqueados': (
        const AutoresBloqueadosScreen(),
        () => _repo(bloqueados: [_bloqueado]),
      ),
      'autores bloqueados vacío': (const AutoresBloqueadosScreen(), _repo),
      'hoja de reporte': (
        _host((c) => showReportarResenaSheet(c, _resena('r1', 'Ana P.'))),
        _repo,
      ),
    };
    for (final caso in casos.entries) {
      testWidgets(caso.key, (tester) async {
        final (pantalla, repo) = caso.value;
        await _pump(tester, pantalla, repo(), tamano: angosta, escala: 2);
        if (caso.key.startsWith('hoja')) await _tocar(tester, 'Abrir');
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('menú y diálogo de bloqueo', (tester) async {
      await _pump(
        tester,
        const ResenasScreen(clinicaId: 'cli-1', propia: true),
        _repo(visible: false, resenas: [_resena('r1', 'Ana P.')]),
        tamano: const Size(320, 640),
        escala: 2,
      );
      final menu = find.byIcon(Icons.more_vert);
      await tester.scrollUntilVisible(
        menu,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(menu);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('Bloquear autor'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });
}
