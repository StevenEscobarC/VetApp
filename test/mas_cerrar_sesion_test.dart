import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vetapp/core/data/cliente_con_copia.dart';
import 'package:vetapp/core/data/supabase_client_provider.dart';
import 'package:vetapp/features/auth/presentation/providers/auth_providers.dart';
import 'package:vetapp/features/home/presentation/screens/mas_screen.dart';
import 'package:vetapp/features/offline/data/cola_local.dart';
import 'package:vetapp/features/offline/domain/registro_pendiente.dart';
import 'package:vetapp/features/offline/presentation/providers/offline_providers.dart';

import 'helpers/fake_auth.dart';
import 'helpers/fake_inicio.dart';
import 'helpers/fake_offline.dart';
import 'helpers/fake_plan.dart';
import 'helpers/router_harness.dart';

void main() {
  late ClienteConCopia cliente;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    cliente = ClienteConCopia(
      MockClient((_) async => http.Response('[]', 200)),
      FakeCopiaLocal(),
      usuarioId: () => 'vet-1',
    );
  });

  Future<ProviderContainer> salir(WidgetTester tester) async {
    tester.view.physicalSize = const Size(400, 2600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      routerHarness(
        initialLocation: '/',
        routes: [GoRoute(path: '/', builder: (_, _) => const MasScreen())],
        overrides: [
          ...inicioShellOverrides(),
          ...planOverrides(),
          clienteConCopiaProvider.overrideWithValue(cliente),
          authProfileProvider.overrideWith(
            () => FakeAuthProfileNotifier(profile: vetProfile),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();
    final c = ProviderScope.containerOf(tester.element(find.byType(MasScreen)));
    await c.read(pendientesProvider.future);
    await tester.tap(find.text('Cerrar sesión'));
    await tester.pumpAndSettle();
    return c;
  }

  testWidgets('sin nada pendiente cierra de una vez', (tester) async {
    final c = await salir(tester);
    expect(find.byType(AlertDialog), findsNothing);
    expect(c.read(authProfileProvider).value, isNull);
  });

  testWidgets('con registros por subir pregunta y se puede quedar', (
    tester,
  ) async {
    await ColaLocal(await SharedPreferences.getInstance(), 'vet-1').guardar(
      RegistroPendiente(
        id: 'a',
        rpc: 'registrar_consulta',
        params: const {'p_mascota_id': 'm-1'},
        titulo: 'Consulta de Rocky',
        creado: DateTime(2026, 12, 23),
      ),
    );
    final c = await salir(tester);
    expect(find.textContaining('1 registro por subir'), findsOneWidget);
    await tester.tap(find.text('Seguir aquí'));
    await tester.pumpAndSettle();
    expect(c.read(authProfileProvider).value, vetProfile);
  });

  testWidgets('sin señal avisa que no podrá volver a entrar', (tester) async {
    cliente.estado.value = const EstadoConexion(sinSenal: true);
    final c = await salir(tester);
    expect(find.textContaining('No tienes señal'), findsOneWidget);
    await tester.tap(find.text('Cerrar sesión').last);
    await tester.pumpAndSettle();
    expect(c.read(authProfileProvider).value, isNull);
  });
}
