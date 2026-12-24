import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:vetapp/core/data/clock_provider.dart';
import 'package:vetapp/features/auth/presentation/providers/auth_providers.dart';
import 'package:vetapp/features/clinical_history/domain/consulta_failure.dart';
import 'package:vetapp/features/clinical_history/domain/entities/consulta.dart';
import 'package:vetapp/features/clinical_history/presentation/providers/consultas_providers.dart';
import 'package:vetapp/features/offline/data/envio_pendientes.dart';
import 'package:vetapp/features/offline/domain/descarga.dart';
import 'package:vetapp/features/offline/domain/registro_pendiente.dart';
import 'package:vetapp/features/offline/presentation/providers/offline_providers.dart';

import 'helpers/fake_auth.dart';
import 'helpers/fake_consultas.dart';
import 'helpers/fake_offline.dart';

const _sinRed = ConsultaFailure('Sin conexión.', sinConexion: true);
final _ahora = DateTime.utc(2026, 12, 23, 15, 30);

RegistroPendiente _reg(String id, {int min = 0}) => RegistroPendiente(
  id: id,
  rpc: 'registrar_consulta',
  params: {
    'p_mascota_id': 'm-1',
    'p_diagnostico': 'Otitis',
    'p_tratamiento': 'Gotas',
    'p_id': id,
    'p_fecha': _ahora.toIso8601String(),
  },
  titulo: 'Consulta de Rocky',
  creado: _ahora.add(Duration(minutes: min)),
);

class _RepoColgado extends FakeConsultaRepository {
  @override
  Future<String> registrarConsulta({
    required String mascotaId,
    required String diagnostico,
    required String tratamiento,
    String? anamnesis,
    String? evolucion,
    double? pesoKg,
    double? temperaturaC,
    int? frecuenciaCardiaca,
    int? frecuenciaRespiratoria,
    String? mucosas,
    String? citaId,
    String? id,
  }) => Completer<String>().future;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  ProviderContainer contenedor({
    FakeEnvio? envio,
    FakeConsultaRepository? consultas,
  }) {
    final c = ProviderContainer(
      retry: (_, _) => null,
      overrides: [
        authProfileProvider.overrideWith(
          () => FakeAuthProfileNotifier(profile: vetProfile),
        ),
        clockProvider.overrideWithValue(() => _ahora),
        envioPendientesProvider.overrideWithValue(envio ?? FakeEnvio()),
        consultaRepositoryProvider.overrideWithValue(
          consultas ?? FakeConsultaRepository(),
        ),
      ],
    );
    addTearDown(c.dispose);
    return c;
  }

  Pendientes cola(ProviderContainer c) => c.read(pendientesProvider.notifier);
  Future<List<RegistroPendiente>> lista(ProviderContainer c) =>
      c.read(pendientesProvider.future);

  test('sobrevive a cerrar la app y sube en orden', () async {
    await cola(contenedor()).agregar(_reg('b', min: 1));
    await cola(contenedor()).agregar(_reg('a'));

    final envio = FakeEnvio();
    final c = contenedor(envio: envio);
    expect((await lista(c)).map((r) => r.id), ['a', 'b']);
    expect((await lista(c)).first.params, _reg('a').params);
    expect(await cola(c).subir(), 2);
    expect(envio.enviados.map((r) => r.id), ['a', 'b']);
    expect(await lista(contenedor()), isEmpty);
  });

  test('sin señal no se pierde ni se marca como error', () async {
    final envio = FakeEnvio([const Aplazado()]);
    final c = contenedor(envio: envio);
    await cola(c).agregar(_reg('a'));
    await cola(c).agregar(_reg('b', min: 1));
    expect(await cola(c).subir(), 0);
    expect(envio.enviados, hasLength(1));
    expect((await lista(c)).map((r) => r.rechazado), [false, false]);
  });

  test('uno rechazado queda guardado y no frena a los demás', () async {
    final envio = FakeEnvio([const Rechazado('No se pudo', porFecha: true)]);
    final c = contenedor(envio: envio);
    await cola(c).agregar(_reg('a'));
    await cola(c).agregar(_reg('b', min: 1));
    expect(await cola(c).subir(), 1);
    final r = (await lista(contenedor())).single;
    expect((r.id, r.error), ('a', 'No se pudo'));

    // No se reintenta solo.
    expect(await cola(c).subir(), 0);
    expect(envio.enviados, hasLength(2));

    // Reintentar uno rechazado por fecha lo sube con la de hoy y el mismo id.
    await cola(c).reintentar(r);
    expect(envio.enviados.last.params['p_fecha'], isNull);
    expect(envio.enviados.last.params['p_id'], 'a');
    expect(await lista(c), isEmpty);
  });

  test('uno que el servidor no puede atender no frena a los demás', () async {
    final envio = FakeEnvio([const Aplazado(sinServidor: false)]);
    final c = contenedor(envio: envio);
    await cola(c).agregar(_reg('a'));
    await cola(c).agregar(_reg('b', min: 1));
    expect(await cola(c).subir(), 1);
    expect((await lista(c)).single.id, 'a');
  });

  test('un registro dañado no impide subir los demás', () async {
    SharedPreferences.setMockInitialValues({'por_subir_vet-1_x': '{roto'});
    final c = contenedor();
    await cola(c).agregar(_reg('a'));
    expect(await cola(c).subir(), 1);
  });

  test('si la sesión cambia, el registro espera a su cuenta', () async {
    var usuario = 'vet-1';
    final cliente = SupabaseClient(
      'http://localhost',
      'clave',
      httpClient: MockClient((r) async {
        usuario = 'vet-2';
        return http.Response(
          '{"code":"42501","message":"no"}',
          403,
          request: r,
        );
      }),
      accessToken: () async => 't',
    );
    final envio = EnvioPendientes(cliente, usuarioActual: () => usuario);
    expect(await envio.enviar(_reg('a'), 'vet-1'), isA<Aplazado>());
    expect(await envio.enviar(_reg('a'), 'vet-1'), isA<Aplazado>());
  });

  test('dos subidas a la vez son una sola', () async {
    final paso = Completer<void>();
    final envio = FakeEnvio()..espera = paso.future;
    final c = contenedor(envio: envio);
    await cola(c).agregar(_reg('a'));
    final dos = [cola(c).subir(), cola(c).subir()];
    paso.complete();
    await Future.wait(dos);
    expect(envio.enviados, hasLength(1));
  });

  test('descartado mientras subía no revive como rechazado', () async {
    final paso = Completer<void>();
    final envio = FakeEnvio([const Rechazado('x')])..espera = paso.future;
    final c = contenedor(envio: envio);
    await cola(c).agregar(_reg('a'));
    final subida = cola(c).subir();
    await pumpEventQueue();
    await cola(c).descartar('a');
    paso.complete();
    await subida;
    expect(await lista(c), isEmpty);
  });

  group('registrar consulta', () {
    test('sin señal queda en la cola con el mismo id y la hora real', () async {
      final repo = FakeConsultaRepository(error: _sinRed);
      final c = contenedor(consultas: repo);
      final id = await c.read(registrarConsultaProvider)(
        mascotaId: 'm-1',
        diagnostico: ' Otitis ',
        tratamiento: 'Gotas',
        pesoKg: 12.5,
      );
      final r = (await lista(c)).single;
      expect(repo.ids.single, id);
      expect((r.id, r.params['p_id']), (id, id));
      expect(r.params['p_fecha'], _ahora.toIso8601String());
      expect(r.params['p_diagnostico'], 'Otitis');
      expect(r.params['p_peso_kg'], 12.5);
    });

    test('si la app se cierra a mitad del envío, sube al volver', () async {
      final repo = _RepoColgado();
      final c = contenedor(consultas: repo);
      await lista(c);
      unawaited(
        c.read(registrarConsultaProvider)(
          mascotaId: 'm-1',
          diagnostico: 'Otitis',
          tratamiento: 'Gotas',
        ),
      );
      await pumpEventQueue();
      // Todavía no se anuncia como pendiente.
      expect(await lista(c), isEmpty);
      final envio = FakeEnvio();
      expect(await cola(contenedor(envio: envio)).subir(), 1);
      expect(envio.enviados.single.params['p_diagnostico'], 'Otitis');
    });

    test(
      'recién subida sigue en la historia aunque la copia sea vieja',
      () async {
        final repo = FakeConsultaRepository();
        final c = contenedor(consultas: repo);
        await cola(c).agregar(_reg('a'));
        await cola(c).subir();
        // El fake no la tiene: es lo que respondería la copia anterior.
        final vistas = await c.read(consultasProvider('m-1').future);
        expect(vistas.single.subida, SubidaConsulta.hecha);
        expect(await lista(c), isEmpty);
        // También después de cerrar la app.
        final otra = contenedor(consultas: repo);
        await lista(otra);
        expect(await otra.read(consultasProvider('m-1').future), hasLength(1));
      },
    );

    test('un rechazo del servidor no va a la cola', () async {
      const falla = ConsultaFailure('No tienes permiso.');
      final c = contenedor(consultas: FakeConsultaRepository(error: falla));
      await expectLater(
        c.read(registrarConsultaProvider)(
          mascotaId: 'm-1',
          diagnostico: 'a',
          tratamiento: 'b',
        ),
        throwsA(same(falla)),
      );
      expect(await lista(c), isEmpty);
    });

    test(
      'la historia la muestra una sola vez, antes y después de subir',
      () async {
        final repo = FakeConsultaRepository();
        final c = contenedor(consultas: repo);
        await lista(c);
        final sub = c.listen(consultasProvider('m-1'), (_, _) {});
        addTearDown(sub.close);
        await cola(c).agregar(_reg('a'));
        var vistas = await c.read(consultasProvider('m-1').future);
        expect(vistas.single.subida, SubidaConsulta.pendiente);
        expect(vistas.single.diagnostico, 'Otitis');

        // Llegó al servidor, pero el celular aún no lo sabe.
        repo.consultas.add(
          Consulta(
            id: 'a',
            mascotaId: 'm-1',
            veterinarioId: 'vet-1',
            fecha: _ahora,
            diagnostico: 'Otitis',
            tratamiento: 'Gotas',
          ),
        );
        c.invalidate(consultasProvider('m-1'));
        vistas = await c.read(consultasProvider('m-1').future);
        expect(vistas.single.subida, SubidaConsulta.hecha);

        await cola(c).subir();
        vistas = await c.read(consultasProvider('m-1').future);
        expect(vistas.single.subida, SubidaConsulta.hecha);
      },
    );
  });

  test('qué es rechazo y qué es pasajero', () {
    ResultadoEnvio r(String? code, [String m = 'x']) =>
        resultadoDe(PostgrestException(message: m, code: code));
    for (final c in ['42501', '23503', '23505', '23514', 'LP004', 'P0002']) {
      expect(r(c), isA<Rechazado>(), reason: c);
    }
    for (final c in [null, 'PGRST301', 'PGRST202', '57014', '40001', '503']) {
      expect(r(c), isA<Aplazado>(), reason: '$c');
    }
    expect(
      (r('23514', 'La fecha de la consulta no puede ser futura.') as Rechazado)
          .porFecha,
      isTrue,
    );
    expect((r('23514', 'Esta cita no admite') as Rechazado).porFecha, isFalse);
  });

  test('descarga: sigue si una falla y para al perder la señal', () async {
    var hechos = 0;
    final fallidas = await correrTareas(
      [() async => 1, () async => throw StateError('x'), () async => 1],
      seguir: () => true,
      alTerminarUna: () => hechos++,
    );
    expect((fallidas, hechos), (1, 3));

    hechos = 0;
    await correrTareas(
      List.filled(20, () async => 1),
      seguir: () => hechos < 3,
      alTerminarUna: () => hechos++,
      aLaVez: 1,
    );
    expect(hechos, 3);
  });
}
