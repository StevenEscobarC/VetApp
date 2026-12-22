import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:vetapp/core/theme/app_theme.dart';
import 'package:vetapp/core/widgets/status/app_bloque_error.dart';
import 'package:vetapp/features/auth/data/repositories/supabase_auth_repository.dart';
import 'package:vetapp/features/auth/presentation/providers/auth_providers.dart';
import 'package:vetapp/features/directory/data/repositories/supabase_directorio_repository.dart';
import 'package:vetapp/features/directory/domain/clinica_directorio.dart';
import 'package:vetapp/features/directory/domain/directorio_failure.dart';
import 'package:vetapp/features/directory/domain/resena.dart';
import 'package:vetapp/features/directory/presentation/screens/resenas_screen.dart';
import 'package:vetapp/features/directory/presentation/widgets/resena_fila.dart';

import 'helpers/fake_auth.dart';
import 'helpers/fake_directorio.dart';
import 'helpers/router_harness.dart';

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

Resena _resena(String id, String autor, {bool mia = false}) => Resena(
  id: id,
  autor: autor,
  estrellas: 4,
  comentario: 'Comentario de $autor',
  creadaEn: _t0,
  actualizadaEn: _t0,
  esMia: mia,
);

final _mia = _resena('m1', 'María G.', mia: true);

List<Resena> _otras(int n) => [
  for (var i = 0; i < n; i++) _resena('r$i', 'Autor $i'),
];

DetalleClinica _detalle({Resena? mia, int total = 25}) => DetalleClinica(
  clinica: ClinicaDirectorio(
    id: 'c1',
    nombre: 'Clínica Sol',
    ciudad: 'Bogotá',
    direccion: '',
    telefono: '',
    calificacion: 4.6,
    numResenas: total,
  ),
  vinculado: false,
  miResena: mia,
  totalResenas: total,
);

FakeDirectorioRepository _repo({List<Resena>? resenas, Resena? mia}) =>
    FakeDirectorioRepository(
      detalles: {'c1': _detalle(mia: mia)},
      resenasPorClinica: {'c1': resenas ?? _otras(25)},
    );

List<RouteBase> get _rutas => [
  GoRoute(
    path: '/cliente/clinica/:id/resenas',
    builder: (_, state) =>
        ResenasScreen(clinicaId: state.pathParameters['id']!),
  ),
];

List<Override> _overrides(FakeDirectorioRepository repo) => [
  ...directorioOverrides(repo: repo),
  authProfileProvider.overrideWith(
    () => FakeAuthProfileNotifier(profile: _cliente),
  ),
];

Future<void> _pump(
  WidgetTester tester,
  FakeDirectorioRepository repo, {
  bool asentar = true,
}) async {
  await tester.pumpWidget(
    routerHarness(
      initialLocation: '/cliente/clinica/c1/resenas',
      routes: _rutas,
      overrides: _overrides(repo),
    ),
  );
  if (asentar) await tester.pumpAndSettle();
}

Future<void> _alFinal(WidgetTester tester) async {
  await tester.drag(find.byType(ListView), const Offset(0, -6000));
  await tester.pump();
}

void main() {
  testWidgets('título, resumen y primera página de 20', (tester) async {
    final repo = _repo();
    await _pump(tester, repo);
    expect(find.text('Reseñas'), findsOneWidget);
    expect(find.text('4,6'), findsOneWidget);
    expect(find.text('25 reseñas'), findsOneWidget);
    expect(find.text('Autor 0'), findsOneWidget);
    expect(repo.paginas, hasLength(1));
    expect(repo.paginas.single.limite, 20);
  });

  testWidgets('cerca del final carga la página siguiente', (tester) async {
    final repo = _repo();
    await _pump(tester, repo);
    await tester.scrollUntilVisible(
      find.text('Autor 24'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(repo.paginas, hasLength(2));
    expect(repo.paginas.last.antesId, 'r19');
    expect(find.text('Autor 24'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  testWidgets('spinner en el pie mientras carga más', (tester) async {
    final repo = _repo();
    await _pump(tester, repo);
    final bloqueo = Completer<void>();
    repo.bloqueo = bloqueo;
    await _alFinal(tester);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    bloqueo.complete();
    await tester.pumpAndSettle();
    expect(find.byType(CircularProgressIndicator), findsNothing);
    await _alFinal(tester);
    await tester.pumpAndSettle();
    expect(find.text('Autor 24'), findsOneWidget);
  });

  testWidgets('falla una página: aviso en línea, conserva y reintenta', (
    tester,
  ) async {
    final repo = _repo();
    await _pump(tester, repo);
    repo.error = const DirectorioFailure(kErrorMasResenas);
    await _alFinal(tester);
    await tester.pumpAndSettle();
    expect(find.text('No pudimos cargar más reseñas.'), findsOneWidget);
    expect(find.text('Reintentar'), findsOneWidget);
    expect(find.text('Autor 19'), findsOneWidget);
    expect(find.byType(AppBloqueError), findsNothing);
    final pedidas = repo.paginas.length;

    repo.error = null;
    await tester.tap(find.text('Reintentar'));
    await tester.pumpAndSettle();
    expect(repo.paginas.length, pedidas + 1);
    expect(find.text('No pudimos cargar más reseñas.'), findsNothing);
    await _alFinal(tester);
    await tester.pumpAndSettle();
    expect(find.text('Autor 24'), findsOneWidget);
  });

  testWidgets('primera carga: 2 tarjetas esqueleto', (tester) async {
    final repo = _repo()..bloqueo = Completer<void>();
    await _pump(tester, repo, asentar: false);
    await tester.pump();
    expect(find.byKey(const ValueKey('resena-esqueleto')), findsNWidgets(2));
    repo.bloqueo!.complete();
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('resena-esqueleto')), findsNothing);
  });

  testWidgets('error de la primera página: bloque de error', (tester) async {
    final repo = _repo()..error = const DirectorioFailure(kErrorResenas);
    await _pump(tester, repo);
    expect(find.byType(AppBloqueError), findsOneWidget);
    expect(find.text('No pudimos cargar las reseñas.'), findsOneWidget);
  });

  testWidgets('mi reseña primero y nunca dos veces', (tester) async {
    final repo = _repo(
      mia: _mia,
      resenas: [_mia, _resena('a', 'Ana P.'), _resena('l', 'Luis M.')],
    );
    await _pump(tester, repo);
    expect(find.text('Tu reseña'), findsOneWidget);
    expect(find.text('María G.'), findsOneWidget);
    expect(find.text('Editar'), findsOneWidget);
    expect(find.text('Eliminar'), findsOneWidget);
    expect(find.text('Ana P.'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('María G.')).dy,
      lessThan(tester.getTopLeft(find.text('Ana P.')).dy),
    );
  });

  testWidgets('las ajenas tienen menú y bloquear quita al autor', (
    tester,
  ) async {
    final repo = _repo(
      mia: _mia,
      resenas: [_mia, _resena('a', 'Ana P.'), _resena('l', 'Luis M.')],
    );
    await _pump(tester, repo);
    expect(find.byIcon(Icons.more_vert), findsNWidgets(2));
    await tester.tap(find.byIcon(Icons.more_vert).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bloquear autor'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bloquear'));
    await tester.pumpAndSettle();
    expect(find.text('Ana P.'), findsNothing);
    expect(find.text('Luis M.'), findsOneWidget);
    expect(find.text('Tu reseña'), findsOneWidget);
  });

  testWidgets('comentarios completos en la lista', (tester) async {
    await _pump(tester, _repo(resenas: _otras(3)));
    final filas = tester.widgetList<ResenaFila>(find.byType(ResenaFila));
    expect(filas, isNotEmpty);
    expect(filas.every((f) => f.completa), isTrue);
  });

  testWidgets('oscuro: se pinta sin excepciones', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        retry: (retryCount, error) => null,
        overrides: _overrides(_repo(mia: _mia)),
        child: MaterialApp.router(
          theme: AppTheme.dark,
          routerConfig: GoRouter(
            initialLocation: '/cliente/clinica/c1/resenas',
            routes: _rutas,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Tu reseña'), findsOneWidget);
  });
}
