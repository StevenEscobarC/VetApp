import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:vetapp/features/auth/presentation/providers/auth_providers.dart';
import 'package:vetapp/features/billing/presentation/widgets/elegir_cliente_sheet.dart';
import 'package:vetapp/features/clients/domain/cliente_failure.dart';
import 'package:vetapp/features/clients/domain/entities/cliente.dart';
import 'package:vetapp/features/clients/presentation/providers/clientes_providers.dart';

import 'helpers/fake_auth.dart';
import 'helpers/fake_clientes.dart';

/// Repositorio cuya búsqueda no responde hasta completar [bloqueo].
class _RepoLento extends FakeClienteRepository {
  _RepoLento() : super(clientes: [clienteRita]);

  final bloqueo = Completer<void>();

  @override
  Future<List<Cliente>> buscar(
    String query, {
    required String clinicaId,
  }) async {
    await bloqueo.future;
    return super.buscar(query, clinicaId: clinicaId);
  }
}

Widget _app(FakeClienteRepository repo) => ProviderScope(
  retry: (_, _) => null,
  overrides: [
    authProfileProvider.overrideWith(
      () => FakeAuthProfileNotifier(profile: vetProfile),
    ),
    clienteRepositoryProvider.overrideWithValue(repo),
  ],
  child: const MaterialApp(home: Scaffold(body: ElegirClienteSheet())),
);

ProviderContainer _contenedor(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(ElegirClienteSheet)));

void main() {
  testWidgets('una búsqueda en la pestaña Clientes no filtra la hoja, y la '
      'hoja no cambia esa búsqueda (I-6)', (tester) async {
    final repo = FakeClienteRepository(clientes: [clienteRita, clientePedro]);
    await tester.pumpWidget(_app(repo));
    await tester.pumpAndSettle();

    // La pestaña Clientes sigue montada con su búsqueda.
    final c = _contenedor(tester);
    c.listen(clientesProvider, (_, _) {});
    await c.read(clientesProvider.future);
    c.read(clientesProvider.notifier).search('rita');
    await tester.pump(ClientesNotifier.debounce);
    await tester.pumpAndSettle();
    expect(c.read(clientesProvider).value, [clienteRita]);

    expect(find.text('Rita Gómez'), findsOneWidget);
    expect(find.text('Pedro Ruiz'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'ruiz');
    await tester.pumpAndSettle();
    expect(find.text('Pedro Ruiz'), findsOneWidget);
    expect(find.text('Rita Gómez'), findsNothing);
    expect(c.read(clientesProvider).value, [clienteRita]);
    expect(c.read(clientesProvider.notifier).query, 'rita');
  });

  testWidgets('busca sin tildes ni mayúsculas y por teléfono', (tester) async {
    await tester.pumpWidget(
      _app(FakeClienteRepository(clientes: [clienteRita, clientePedro])),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'GOMEZ');
    await tester.pumpAndSettle();
    expect(find.text('Rita Gómez'), findsOneWidget);
    expect(find.text('Pedro Ruiz'), findsNothing);

    await tester.enterText(find.byType(TextField), '310');
    await tester.pumpAndSettle();
    expect(find.text('Pedro Ruiz'), findsOneWidget);
    expect(find.text('Rita Gómez'), findsNothing);
  });

  testWidgets('conserva carga, vacío y error', (tester) async {
    final lento = _RepoLento();
    await tester.pumpWidget(_app(lento));
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    lento.bloqueo.complete();
    await tester.pumpAndSettle();
    expect(find.text('Rita Gómez'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(_app(FakeClienteRepository()));
    await tester.pumpAndSettle();
    expect(find.text('Aún no tienes clientes.'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(
      _app(FakeClienteRepository(error: const ClienteFailure('x'))),
    );
    await tester.pumpAndSettle();
    expect(
      find.text('No pudimos cargar los clientes. Intenta de nuevo.'),
      findsOneWidget,
    );
  });
}
