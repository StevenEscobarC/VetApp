import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:vetapp/core/theme/app_theme.dart';
import 'package:vetapp/core/widgets/chips/app_filter_chip.dart';
import 'package:vetapp/core/widgets/status/app_bloque_error.dart';
import 'package:vetapp/features/directory/domain/clinica_directorio.dart';
import 'package:vetapp/features/directory/domain/directorio_failure.dart';
import 'package:vetapp/features/directory/presentation/screens/directorio_screen.dart';
import 'package:vetapp/features/directory/presentation/widgets/clinica_directorio_card.dart';

import 'helpers/fake_directorio.dart';
import 'helpers/router_harness.dart';

const _sol = ClinicaDirectorio(
  id: 'c1',
  nombre: 'Clínica El Sol',
  ciudad: 'Bogotá',
  direccion: 'Calle 1',
  telefono: '',
  calificacion: 4.8,
  numResenas: 10,
);
const _andes = ClinicaDirectorio(
  id: 'c2',
  nombre: 'Vet Andes',
  ciudad: 'Medellín',
  direccion: 'Calle 2',
  telefono: '',
  calificacion: 4.1,
  numResenas: 3,
);
const _norte = ClinicaDirectorio(
  id: 'c3',
  nombre: 'Clinica Norte',
  ciudad: 'Medellín',
  direccion: 'Calle 3',
  telefono: '',
);

const _sinResultados = 'No encontramos veterinarias con ese nombre o ciudad.';
const _vacio = 'Aún no hay veterinarias en el directorio.';
const _offline = 'Sin conexión. Inténtalo de nuevo cuando tengas señal.';
const _errorCopia = 'No pudimos cargar las veterinarias.';

List<RouteBase> get _rutas => [
  GoRoute(
    path: '/cliente',
    builder: (_, _) => const DirectorioScreen(),
    routes: [
      GoRoute(
        path: 'clinica/:id',
        builder: (_, state) => Text('detalle ${state.pathParameters['id']}'),
      ),
    ],
  ),
];

Future<void> _montar(
  WidgetTester tester,
  FakeDirectorioRepository repo, {
  bool asentar = true,
}) async {
  await tester.pumpWidget(
    routerHarness(
      initialLocation: '/cliente',
      routes: _rutas,
      overrides: directorioOverrides(repo: repo),
    ),
  );
  if (asentar) await tester.pumpAndSettle();
}

Finder _chip(String etiqueta) => find.widgetWithText(AppFilterChip, etiqueta);

bool _seleccionado(WidgetTester tester, String etiqueta) =>
    tester.widget<AppFilterChip>(_chip(etiqueta)).selected;

Finder get _tarjetas => find.byType(ClinicaDirectorioCard);

/// Línea de conteo ("1 veterinaria" / "{n} veterinarias").
Finder get _conteo => find.textContaining(RegExp(r'^[0-9.]+ veterinarias?$'));

void main() {
  testWidgets('lista en el orden del servidor con el conteo', (tester) async {
    await _montar(
      tester,
      FakeDirectorioRepository(clinicas: [_sol, _andes, _norte]),
    );
    expect(find.text('Veterinarias'), findsOneWidget);
    expect(_tarjetas, findsNWidgets(3));
    final y1 = tester.getTopLeft(find.text('Clínica El Sol')).dy;
    final y2 = tester.getTopLeft(find.text('Vet Andes')).dy;
    final y3 = tester.getTopLeft(find.text('Clinica Norte')).dy;
    expect(y1, lessThan(y2));
    expect(y2, lessThan(y3));
    expect(find.text('3 veterinarias'), findsOneWidget);
    expect(find.text('4,8'), findsOneWidget);
    expect(find.text('Sin reseñas'), findsOneWidget);
  });

  testWidgets('una sola clínica: "1 veterinaria"', (tester) async {
    await _montar(tester, FakeDirectorioRepository(clinicas: [_sol]));
    expect(find.text('1 veterinaria'), findsOneWidget);
  });

  testWidgets('búsqueda sin tildes ni mayúsculas por nombre o ciudad', (
    tester,
  ) async {
    await _montar(
      tester,
      FakeDirectorioRepository(clinicas: [_sol, _andes, _norte]),
    );
    await tester.enterText(find.byType(TextField), 'bogota');
    await tester.pump();
    expect(_tarjetas, findsOneWidget);
    expect(find.text('Clínica El Sol'), findsOneWidget);
    expect(find.text('1 veterinaria'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'SOL');
    await tester.pump();
    expect(_tarjetas, findsOneWidget);
    expect(find.text('Clínica El Sol'), findsOneWidget);
  });

  testWidgets('chips de ciudad combinados con la búsqueda (AND)', (
    tester,
  ) async {
    await _montar(
      tester,
      FakeDirectorioRepository(clinicas: [_sol, _andes, _norte]),
    );
    expect(find.byType(AppFilterChip), findsNWidgets(3));
    final xTodas = tester.getTopLeft(_chip('Todas')).dx;
    final xBog = tester.getTopLeft(_chip('Bogotá')).dx;
    final xMed = tester.getTopLeft(_chip('Medellín')).dx;
    expect(xTodas, lessThan(xBog));
    expect(xBog, lessThan(xMed));
    expect(_seleccionado(tester, 'Todas'), isTrue);

    await tester.enterText(find.byType(TextField), 'clinica');
    await tester.pump();
    expect(_tarjetas, findsNWidgets(2));

    await tester.tap(_chip('Medellín'));
    await tester.pump();
    expect(_seleccionado(tester, 'Medellín'), isTrue);
    expect(_seleccionado(tester, 'Todas'), isFalse);
    expect(_tarjetas, findsOneWidget);
    expect(find.text('Clinica Norte'), findsOneWidget);

    await tester.tap(_chip('Medellín'));
    await tester.pump();
    expect(_seleccionado(tester, 'Todas'), isTrue);
    expect(_tarjetas, findsNWidgets(2));
  });

  testWidgets('con una sola ciudad no hay fila de chips', (tester) async {
    await _montar(tester, FakeDirectorioRepository(clinicas: [_andes, _norte]));
    expect(find.byType(AppFilterChip), findsNothing);
    expect(_tarjetas, findsNWidgets(2));
  });

  testWidgets('sin resultados: copia, Limpiar búsqueda y chips visibles', (
    tester,
  ) async {
    await _montar(
      tester,
      FakeDirectorioRepository(clinicas: [_sol, _andes, _norte]),
    );
    await tester.tap(_chip('Bogotá'));
    await tester.pump();
    await tester.enterText(find.byType(TextField), 'zzz');
    await tester.pump();
    expect(_tarjetas, findsNothing);
    expect(find.text(_sinResultados), findsOneWidget);
    expect(find.byIcon(Icons.search_off), findsOneWidget);
    expect(find.byType(AppFilterChip), findsNWidgets(3));
    expect(_conteo, findsNothing);

    await tester.tap(find.text('Limpiar búsqueda'));
    await tester.pump();
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller?.text,
      isEmpty,
    );
    expect(_seleccionado(tester, 'Todas'), isTrue);
    expect(_tarjetas, findsNWidgets(3));
    expect(find.text(_sinResultados), findsNothing);
  });

  testWidgets('directorio vacío: copia y sin botón', (tester) async {
    await _montar(tester, FakeDirectorioRepository());
    expect(find.text(_vacio), findsOneWidget);
    expect(find.byIcon(Icons.storefront_outlined), findsOneWidget);
    expect(find.text('Limpiar búsqueda'), findsNothing);
    expect(find.byType(AppFilterChip), findsNothing);
    expect(_conteo, findsNothing);
  });

  testWidgets('cargando: búsqueda deshabilitada y 5 esqueletos', (
    tester,
  ) async {
    final bloqueo = Completer<void>();
    final repo = FakeDirectorioRepository(
      clinicas: [_sol, _andes],
      bloqueo: bloqueo,
    );
    await _montar(tester, repo, asentar: false);
    await tester.pump();
    expect(tester.widget<TextField>(find.byType(TextField)).enabled, isFalse);
    expect(
      find.byKey(const ValueKey('directorio-esqueleto')),
      findsNWidgets(5),
    );
    expect(find.byType(AppFilterChip), findsNothing);
    expect(_conteo, findsNothing);
    expect(_tarjetas, findsNothing);

    bloqueo.complete();
    await tester.pumpAndSettle();
    expect(_tarjetas, findsNWidgets(2));
    expect(tester.widget<TextField>(find.byType(TextField)).enabled, isTrue);
  });

  testWidgets('error: bloque con error_outline y Reintentar relee', (
    tester,
  ) async {
    final repo = FakeDirectorioRepository(
      clinicas: [_sol],
      error: const DirectorioFailure(_errorCopia),
    );
    await _montar(tester, repo);
    expect(find.byType(AppBloqueError), findsOneWidget);
    expect(find.text(_errorCopia), findsOneWidget);
    expect(find.byIcon(Icons.error_outline), findsOneWidget);
    expect(repo.llamadas, ['directorio']);

    repo.error = null;
    await tester.tap(find.text('Reintentar'));
    await tester.pumpAndSettle();
    expect(repo.llamadas, ['directorio', 'directorio']);
    expect(find.byType(AppBloqueError), findsNothing);
    expect(_tarjetas, findsOneWidget);
  });

  testWidgets('sin conexión: wifi_off y la copia exacta', (tester) async {
    await _montar(
      tester,
      FakeDirectorioRepository(
        error: const DirectorioFailure(_offline, sinConexion: true),
      ),
    );
    expect(find.byIcon(Icons.wifi_off), findsOneWidget);
    expect(find.text(_offline), findsOneWidget);
  });

  testWidgets('deslizar para refrescar relee y conserva la lista', (
    tester,
  ) async {
    final repo = FakeDirectorioRepository(clinicas: [_sol, _andes, _norte]);
    await _montar(tester, repo);
    final bloqueo = Completer<void>();
    repo.bloqueo = bloqueo;

    await tester.fling(
      find.byType(CustomScrollView),
      const Offset(0, 400),
      1000,
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(repo.llamadas, ['directorio', 'directorio']);
    expect(_tarjetas, findsNWidgets(3));
    expect(find.byKey(const ValueKey('directorio-esqueleto')), findsNothing);

    bloqueo.complete();
    await tester.pumpAndSettle();
    expect(_tarjetas, findsNWidgets(3));
  });

  testWidgets('tocar una tarjeta abre /cliente/clinica/<id>', (tester) async {
    await _montar(tester, FakeDirectorioRepository(clinicas: [_sol, _andes]));
    await tester.tap(find.text('Vet Andes'));
    await tester.pumpAndSettle();
    expect(find.text('detalle c2'), findsOneWidget);
  });

  testWidgets('modo oscuro sin excepción y sin "factur" en la UI', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        retry: (retryCount, error) => null,
        overrides: directorioOverrides(
          repo: FakeDirectorioRepository(clinicas: [_sol, _andes, _norte]),
        ),
        child: MaterialApp.router(
          theme: AppTheme.dark,
          routerConfig: GoRouter(initialLocation: '/cliente', routes: _rutas),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(_tarjetas, findsNWidgets(3));
    for (final texto in tester.widgetList<Text>(find.byType(Text))) {
      expect(
        (texto.data ?? '').toLowerCase().contains('factur'),
        isFalse,
        reason: texto.data,
      );
    }
  });
}
