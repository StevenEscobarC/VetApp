import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:vetapp/core/data/clock_provider.dart';
import 'package:vetapp/core/utils/zona_bogota.dart';
import 'package:vetapp/core/widgets/buttons/app_button.dart';
import 'package:vetapp/features/appointments/presentation/providers/citas_providers.dart';
import 'package:vetapp/features/auth/presentation/providers/auth_providers.dart';
import 'package:vetapp/features/clients/domain/cliente_failure.dart';
import 'package:vetapp/features/clients/domain/entities/cliente.dart';
import 'package:vetapp/features/clients/presentation/clientes_routes.dart';
import 'package:vetapp/features/clients/presentation/providers/clientes_providers.dart';
import 'package:vetapp/features/clinical_history/presentation/providers/consultas_providers.dart';
import 'package:vetapp/features/home/presentation/providers/inicio_providers.dart';
import 'package:vetapp/features/patients/presentation/pacientes_routes.dart';
import 'package:vetapp/features/patients/presentation/providers/mascota_foto_providers.dart';
import 'package:vetapp/features/patients/presentation/providers/mascotas_providers.dart';
import 'package:vetapp/features/vaccination/domain/entities/carne.dart';
import 'package:vetapp/features/vaccination/presentation/providers/alertas_providers.dart';
import 'package:vetapp/features/vaccination/presentation/providers/vacuna_providers.dart';

import 'helpers/fake_auth.dart';
import 'helpers/fake_citas.dart';
import 'helpers/fake_clientes.dart';
import 'helpers/fake_consultas.dart';
import 'helpers/fake_fotos.dart';
import 'helpers/fake_mascotas.dart';
import 'helpers/fake_plan.dart';
import 'helpers/fake_vacunas.dart';
import 'helpers/router_harness.dart';

/// Lecturas que traen dentro el nombre o el teléfono del dueño (o los datos de
/// la mascota). Las ramas del shell y las pantallas de debajo las mantienen
/// vivas, así que sin invalidarlas muestran el dato viejo: un recordatorio de
/// WhatsApp puede salir al teléfono anterior.
final _lunes = DateTime.utc(2026, 9, 28);

final _deCitas = <String, ProviderListenable<AsyncValue<Object?>>>{
  'agenda': agendaSemanaProvider(_lunes),
  'detalle de cita': citaProvider('cita-1'),
  'solicitudes': solicitudesProvider,
  'próximas citas': proximasCitasProvider,
};

final _trasCliente = <String, ProviderListenable<AsyncValue<Object?>>>{
  ..._deCitas,
  'ficha del cliente': clienteProvider('c-1'),
  'lista de clientes': clientesProvider,
  'buscador de la cita': busquedaClientesCitaProvider('r'),
  'alertas de vacunas': vacunasPendientesProvider,
  'carné': carneProvider('m-1'),
  'ficha de la mascota': mascotaProvider('m-1'),
  'lista de pacientes': mascotasProvider,
};

final _trasMascota = <String, ProviderListenable<AsyncValue<Object?>>>{
  ..._deCitas,
  'alertas de vacunas': vacunasPendientesProvider,
  'insignias de pacientes': resumenVacunasMascotasProvider,
  'carné': carneProvider('m-1'),
  'ficha de la mascota': mascotaProvider('m-1'),
  'mascotas del cliente': mascotasDeClienteProvider('c-1'),
  'lista de pacientes': mascotasProvider,
};

final _carne = Carne(
  hoy: DateTime.utc(2026, 10, 2),
  mascotaId: 'm-1',
  mascotaNombre: 'Rocky',
  especie: 'perro',
  raza: 'Labrador',
  duenoNombre: 'Rita Gómez',
  duenoTelefono: '3001112222',
  clinicaNombre: 'Clínica Patitas',
  clinicaCiudad: 'Bogotá',
  biologicos: const [],
  dosis: const [],
);

/// Guarda solo cuando se completa [bloqueo].
class _RepoLento extends FakeClienteRepository {
  _RepoLento() : super(clientes: [clienteRita]);

  final bloqueo = Completer<void>();

  @override
  Future<Cliente> actualizar(Cliente cliente) async {
    await bloqueo.future;
    return super.actualizar(cliente);
  }
}

/// La subida de la foto no termina hasta completar [bloqueo].
class _FotosLentas extends FakeMascotaFotoDatasource {
  final bloqueo = Completer<void>();

  @override
  Future<String> upload({
    required String clinicaId,
    required String mascotaId,
    required Uint8List bytes,
  }) async {
    await bloqueo.future;
    return super.upload(
      clinicaId: clinicaId,
      mascotaId: mascotaId,
      bytes: bytes,
    );
  }
}

Widget _app(
  String inicio, {
  FakeMascotaFotoDatasource? fotos,
  FakeClienteRepository? clientes,
  Uint8List? foto,
}) => routerHarness(
  initialLocation: inicio,
  routes: [
    GoRoute(path: '/fuera', builder: (_, _) => const Text('FUERA')),
    clientesRoute,
    pacientesRoute,
  ],
  overrides: [
    ...planOverrides(),
    authProfileProvider.overrideWith(
      () => FakeAuthProfileNotifier(profile: vetProfile),
    ),
    clockProvider.overrideWithValue(() => deBogota(2026, 9, 30, 9)),
    citaRepositoryProvider.overrideWithValue(
      FakeCitaRepository(citas: citasSemanaFixture),
    ),
    clienteRepositoryProvider.overrideWithValue(
      clientes ?? FakeClienteRepository(clientes: [clienteRita]),
    ),
    mascotaRepositoryProvider.overrideWithValue(
      FakeMascotaRepository(mascotas: [mascotaRocky]),
    ),
    mascotaFotoDatasourceProvider.overrideWithValue(
      fotos ?? FakeMascotaFotoDatasource(),
    ),
    capturadorFotoProvider.overrideWithValue(capturadorFalso(foto)),
    consultaRepositoryProvider.overrideWithValue(FakeConsultaRepository()),
    vacunaRepositoryProvider.overrideWithValue(
      FakeVacunaRepository(carnes: {'m-1': _carne}),
    ),
  ],
);

/// Mantiene vivas las [lecturas] como lo haría el shell y devuelve el conjunto
/// de las que terminaron de recargarse desde entonces.
Future<Set<String>> _observar(
  WidgetTester tester,
  Map<String, ProviderListenable<AsyncValue<Object?>>> lecturas,
) async {
  final c = ProviderScope.containerOf(tester.element(find.byType(MaterialApp)));
  final recargadas = <String>{};
  for (final MapEntry(key: nombre, value: provider) in lecturas.entries) {
    c.listen(provider, (_, n) {
      if (!n.isLoading) recargadas.add(nombre);
    });
  }
  await tester.pumpAndSettle();
  recargadas.clear();
  return recargadas;
}

void _pantallaAlta(WidgetTester tester) {
  tester.view.physicalSize = const Size(800, 3000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Future<void> _guardar(WidgetTester tester) async {
  await tester.pump();
  await tester.tap(find.widgetWithText(AppButton, 'Guardar cambios'));
}

void main() {
  testWidgets('editar el teléfono de un cliente recarga todo lo que lo '
      'muestra (I-7)', (tester) async {
    _pantallaAlta(tester);
    await tester.pumpWidget(_app('/clientes/c-1'));
    await tester.pumpAndSettle();
    final recargadas = await _observar(tester, _trasCliente);

    await tester.enterText(find.byType(TextFormField).at(1), '3015556677');
    await _guardar(tester);
    await tester.pumpAndSettle();

    expect(find.text('Cambios guardados'), findsOneWidget);
    expect(_trasCliente.keys.toSet().difference(recargadas), isEmpty);
  });

  testWidgets('salir de la ficha mientras guarda no deja datos viejos (I-7)', (
    tester,
  ) async {
    _pantallaAlta(tester);
    final repo = _RepoLento();
    await tester.pumpWidget(_app('/clientes/c-1', clientes: repo));
    await tester.pumpAndSettle();
    final recargadas = await _observar(tester, _trasCliente);

    await tester.enterText(find.byType(TextFormField).at(1), '3015556677');
    await _guardar(tester);
    await tester.pump();
    GoRouter.of(tester.element(find.byType(AppButton).first)).go('/fuera');
    await tester.pumpAndSettle();
    expect(find.text('FUERA'), findsOneWidget);
    repo.bloqueo.complete();
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(_trasCliente.keys.toSet().difference(recargadas), isEmpty);
  });

  testWidgets('si guardar el cliente falla no se recarga nada', (tester) async {
    _pantallaAlta(tester);
    await tester.pumpWidget(
      _app(
        '/clientes/c-1',
        clientes: FakeClienteRepository(
          clientes: [clienteRita],
          errorActualizar: const ClienteFailure('No se pudo.'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final recargadas = await _observar(tester, _trasCliente);

    await tester.enterText(find.byType(TextFormField).at(1), '3015556677');
    await _guardar(tester);
    await tester.pumpAndSettle();

    expect(find.text('No se pudo.'), findsOneWidget);
    expect(recargadas, isEmpty);
  });

  testWidgets('editar una mascota recarga todo lo que la muestra (M-2)', (
    tester,
  ) async {
    _pantallaAlta(tester);
    await tester.pumpWidget(_app('/pacientes/m-1'));
    await tester.pumpAndSettle();
    final recargadas = await _observar(tester, _trasMascota);

    await tester.tap(find.widgetWithText(AppButton, 'Editar'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, 'Rocko');
    await _guardar(tester);
    await tester.pumpAndSettle();

    expect(find.text('Cambios guardados'), findsOneWidget);
    expect(_trasMascota.keys.toSet().difference(recargadas), isEmpty);
  });

  testWidgets('cambiar la foto desde la ficha recarga las citas, que la '
      'traen dentro (M-2)', (tester) async {
    _pantallaAlta(tester);
    await tester.pumpWidget(_app('/pacientes/m-1', foto: kFotoPrueba));
    await tester.pumpAndSettle();
    final recargadas = await _observar(tester, _trasMascota);

    await tester.tap(find.byIcon(Icons.camera_alt_outlined));
    await tester.pumpAndSettle();

    expect(recargadas, containsAll(['agenda', 'detalle de cita']));
  });

  testWidgets('salir del formulario mientras sube la foto no deja datos '
      'viejos (M-2)', (tester) async {
    _pantallaAlta(tester);
    final fotos = _FotosLentas();
    await tester.pumpWidget(
      _app('/pacientes/m-1/editar', foto: kFotoPrueba, fotos: fotos),
    );
    await tester.pumpAndSettle();
    final recargadas = await _observar(tester, _trasMascota);

    await tester.enterText(find.byType(TextFormField).first, 'Rocko');
    await tester.tap(find.byIcon(Icons.camera_alt_outlined).last);
    await tester.pumpAndSettle();
    await _guardar(tester);
    await tester.pump();
    GoRouter.of(tester.element(find.byType(AppButton).first)).go('/fuera');
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    fotos.bloqueo.complete();
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(fotos.uploads, hasLength(1));
    expect(_trasMascota.keys.toSet().difference(recargadas), isEmpty);
  });
}
