import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:vetapp/core/theme/app_theme.dart';
import 'package:vetapp/core/theme/colores_tema.dart';
import 'package:vetapp/core/widgets/status/app_inicial.dart';
import 'package:vetapp/features/auth/presentation/providers/auth_providers.dart';
import 'package:vetapp/features/client_portal/domain/mis_mascotas.dart';
import 'package:vetapp/features/client_portal/presentation/cliente_shell.dart';
import 'package:vetapp/features/client_portal/presentation/screens/cuenta_screen.dart';

import 'helpers/fake_auth.dart';
import 'helpers/fake_portal_cliente.dart';
import 'helpers/router_harness.dart';

/// Espía del notifier de sesión: cuenta las llamadas a `signOut`.
class _AuthEspia extends FakeAuthProfileNotifier {
  _AuthEspia() : super(profile: clienteProfile);

  int cierres = 0;

  @override
  Future<void> signOut() async {
    cierres++;
  }
}

GrupoMisMascotas _grupo(
  String id,
  String nombre, {
  bool enDirectorio = true,
  bool? aceptaSolicitudes,
}) => GrupoMisMascotas(
  clinica: ClinicaVinculada(
    id: id,
    nombre: nombre,
    ciudad: 'Bogotá',
    telefono: '',
    enDirectorio: enDirectorio,
    aceptaSolicitudes: aceptaSolicitudes,
  ),
  mascotas: const [],
  citas: const [],
);

Widget _destino(String texto) => Scaffold(body: Center(child: Text(texto)));

List<RouteBase> _rutas() => [
  GoRoute(path: '/cliente/cuenta', builder: (_, _) => const CuentaScreen()),
  GoRoute(
    path: '/cliente/clinica/:id',
    builder: (_, state) => _destino('detalle ${state.pathParameters['id']}'),
  ),
  GoRoute(path: '/cliente/vincular', builder: (_, _) => _destino('vincular')),
  GoRoute(
    path: '/cliente/bloqueados',
    builder: (_, _) => _destino('bloqueados'),
  ),
];

List<Override> _overrides(_AuthEspia espia, FakePortalClienteRepository repo) =>
    [
      authProfileProvider.overrideWith(() => espia),
      ...portalOverrides(repo: repo),
    ];

Future<_AuthEspia> _pump(
  WidgetTester tester, {
  List<GrupoMisMascotas> grupos = const [],
}) async {
  final espia = _AuthEspia();
  await tester.pumpWidget(
    routerHarness(
      initialLocation: '/cliente/cuenta',
      routes: _rutas(),
      overrides: _overrides(
        espia,
        FakePortalClienteRepository(grupos: [...grupos]),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return espia;
}

void main() {
  group('CuentaScreen', () {
    testWidgets('muestra la tarjeta de perfil con inicial, nombre y correo', (
      tester,
    ) async {
      await _pump(tester);

      expect(find.text('Cuenta'), findsOneWidget);
      final inicial = tester.widget<AppInicial>(find.byType(AppInicial));
      expect(inicial.size, 56);
      expect(inicial.texto, 'Carlos Pérez');
      expect(find.text('Carlos Pérez'), findsOneWidget);
      expect(find.text('carlos@vetapp.co'), findsOneWidget);
    });

    testWidgets('lista las vinculadas A-Z y solo la visible navega', (
      tester,
    ) async {
      await _pump(
        tester,
        grupos: [
          _grupo('z1', 'Veterinaria Zeta', enDirectorio: false),
          _grupo('a1', 'Clínica Árbol'),
        ],
      );

      expect(find.text('Veterinarias vinculadas'), findsOneWidget);
      final arbol = tester.getTopLeft(find.text('Clínica Árbol'));
      final zeta = tester.getTopLeft(find.text('Veterinaria Zeta'));
      expect(arbol.dy, lessThan(zeta.dy));
      expect(find.byIcon(Icons.chevron_right), findsOneWidget);

      await tester.tap(find.text('Veterinaria Zeta'));
      await tester.pumpAndSettle();
      expect(find.byType(CuentaScreen), findsOneWidget);
      expect(find.text('detalle z1'), findsNothing);

      await tester.tap(find.text('Clínica Árbol'));
      await tester.pumpAndSettle();
      expect(find.text('detalle a1'), findsOneWidget);
    });

    testWidgets('una vinculada oculta que recibe solicitudes abre su detalle', (
      tester,
    ) async {
      await _pump(
        tester,
        grupos: [
          _grupo(
            'z1',
            'Veterinaria Zeta',
            enDirectorio: false,
            aceptaSolicitudes: true,
          ),
        ],
      );
      await tester.tap(find.text('Veterinaria Zeta'));
      await tester.pumpAndSettle();
      expect(find.text('detalle z1'), findsOneWidget);
    });

    testWidgets('"Autores bloqueados" abre su pantalla', (tester) async {
      await _pump(tester);
      await tester.ensureVisible(find.text('Autores bloqueados'));
      await tester.tap(find.text('Autores bloqueados'));
      await tester.pumpAndSettle();
      expect(find.text('bloqueados'), findsOneWidget);
    });

    // W-05: la fila es un solo botón y el chevron es decorativo.
    testWidgets('la fila visible en el directorio se anuncia como un botón', (
      tester,
    ) async {
      final manejador = tester.ensureSemantics();
      await _pump(tester, grupos: [_grupo('a1', 'Clínica Árbol')]);

      expect(
        tester.getSemantics(find.text('Clínica Árbol')),
        isSemantics(label: 'Clínica Árbol', isButton: true, hasTapAction: true),
      );
      manejador.dispose();
    });

    for (final oscuro in [false, true]) {
      testWidgets('el chevron es tenue y decorativo (oscuro: $oscuro)', (
        tester,
      ) async {
        await tester.pumpWidget(
          ProviderScope(
            retry: (retryCount, error) => null,
            overrides: _overrides(
              _AuthEspia(),
              FakePortalClienteRepository(
                grupos: [_grupo('a1', 'Clínica Árbol')],
              ),
            ),
            child: MaterialApp.router(
              theme: oscuro ? AppTheme.dark : AppTheme.light,
              routerConfig: GoRouter(
                initialLocation: '/cliente/cuenta',
                routes: _rutas(),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final chevron = find.byIcon(Icons.chevron_right);
        final icono = tester.widget<Icon>(chevron);
        expect(icono.color, ColoresTema.textoTenue(tester.element(chevron)));
        expect(
          find.ancestor(of: chevron, matching: find.byType(ExcludeSemantics)),
          findsWidgets,
        );
      });
    }

    testWidgets('la fila fuera del directorio no es botón ni tiene chevron', (
      tester,
    ) async {
      final manejador = tester.ensureSemantics();
      await _pump(
        tester,
        grupos: [_grupo('z1', 'Veterinaria Zeta', enDirectorio: false)],
      );

      final nodo = tester.getSemantics(find.text('Veterinaria Zeta'));
      expect(nodo, isNot(isSemantics(isButton: true)));
      expect(nodo, isNot(isSemantics(hasTapAction: true)));
      expect(find.byIcon(Icons.chevron_right), findsNothing);
      manejador.dispose();
    });

    testWidgets('sin vinculadas muestra el texto vacío en la tarjeta', (
      tester,
    ) async {
      await _pump(tester);

      expect(
        find.text('Aún no tienes veterinarias vinculadas.'),
        findsOneWidget,
      );
      expect(find.byIcon(Icons.chevron_right), findsNothing);
    });

    testWidgets('"Vincular con mi veterinario" abre /cliente/vincular', (
      tester,
    ) async {
      await _pump(tester);

      await tester.tap(find.text('Vincular con mi veterinario'));
      await tester.pumpAndSettle();
      expect(find.text('vincular'), findsOneWidget);
    });

    testWidgets('"Cerrar sesión" llama a signOut sin diálogo', (tester) async {
      final espia = await _pump(tester);

      expect(find.byIcon(Icons.logout), findsOneWidget);
      await tester.ensureVisible(find.text('Cerrar sesión'));
      await tester.tap(find.text('Cerrar sesión'));
      await tester.pumpAndSettle();
      expect(espia.cierres, 1);
      expect(find.byType(AlertDialog), findsNothing);
    });

    testWidgets('se pinta en modo oscuro sin excepciones', (tester) async {
      final espia = _AuthEspia();
      await tester.pumpWidget(
        ProviderScope(
          retry: (retryCount, error) => null,
          overrides: _overrides(
            espia,
            FakePortalClienteRepository(
              grupos: [_grupo('a1', 'Clínica Árbol')],
            ),
          ),
          child: MaterialApp.router(
            theme: AppTheme.dark,
            routerConfig: GoRouter(
              initialLocation: '/cliente/cuenta',
              routes: _rutas(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Clínica Árbol'), findsOneWidget);
    });
  });

  group('ClienteShell', () {
    Widget shell() => routerHarness(
      initialLocation: '/a',
      routes: [
        StatefulShellRoute.indexedStack(
          builder: (_, _, navigationShell) =>
              ClienteShell(navigationShell: navigationShell),
          branches: [
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: '/a',
                  builder: (_, _) => _destino('rama A'),
                  routes: [
                    GoRoute(
                      path: 'hija',
                      builder: (_, _) => _destino('hija A'),
                    ),
                  ],
                ),
              ],
            ),
            StatefulShellBranch(
              routes: [
                GoRoute(path: '/b', builder: (_, _) => _destino('rama B')),
              ],
            ),
            StatefulShellBranch(
              routes: [
                GoRoute(path: '/c', builder: (_, _) => _destino('rama C')),
              ],
            ),
          ],
        ),
      ],
    );

    testWidgets('tiene 3 destinos con sus etiquetas e íconos', (tester) async {
      await tester.pumpWidget(shell());
      await tester.pumpAndSettle();

      final barra = tester.widget<NavigationBar>(find.byType(NavigationBar));
      final destinos = barra.destinations.cast<NavigationDestination>();
      expect(destinos.map((d) => d.label).toList(), [
        'Veterinarias',
        'Mis mascotas',
        'Cuenta',
      ]);
      IconData icono(Widget w) => (w as Icon).icon!;
      expect(destinos.map((d) => icono(d.icon)).toList(), [
        Icons.storefront_outlined,
        Icons.pets_outlined,
        Icons.person_outline,
      ]);
      expect(destinos.map((d) => icono(d.selectedIcon!)).toList(), [
        Icons.storefront,
        Icons.pets,
        Icons.person,
      ]);
      expect(
        find.textContaining(RegExp('factur', caseSensitive: false)),
        findsNothing,
      );
    });

    testWidgets('cambia de rama y re-tocar la activa vuelve a su raíz', (
      tester,
    ) async {
      await tester.pumpWidget(shell());
      await tester.pumpAndSettle();

      await tester.tap(find.text('Mis mascotas'));
      await tester.pumpAndSettle();
      expect(find.text('rama B'), findsOneWidget);

      await tester.tap(find.text('Veterinarias'));
      await tester.pumpAndSettle();
      expect(find.text('rama A'), findsOneWidget);

      GoRouter.of(tester.element(find.text('rama A'))).go('/a/hija');
      await tester.pumpAndSettle();
      expect(find.text('hija A'), findsOneWidget);

      await tester.tap(find.text('Veterinarias'));
      await tester.pumpAndSettle();
      expect(find.text('rama A'), findsOneWidget);
      expect(find.text('hija A'), findsNothing);
    });
  });
}
