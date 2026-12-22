import 'dart:convert';
import 'dart:io' as io;

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:vetapp/core/data/limite_plan_postgrest.dart';
import 'package:vetapp/core/errors/limite_plan.dart';
import 'package:vetapp/features/appointments/data/repositories/supabase_cita_repository.dart';
import 'package:vetapp/features/appointments/domain/cita_failure.dart';
import 'package:vetapp/features/appointments/domain/entities/solicitud_cita.dart';
import 'package:vetapp/features/inventory/data/repositories/supabase_inventario_repository.dart'
    show esErrorDeRed;

PostgrestException _check(String mensaje) =>
    PostgrestException(message: mensaje, code: '23514');

SupabaseCitaRepository _repoHttp(
  MockClient httpClient, {
  DateTime Function()? reloj,
}) => SupabaseCitaRepository(
  SupabaseClient(
    'http://localhost:54321',
    'clave-de-prueba',
    httpClient: httpClient,
    authOptions: const AuthClientOptions(autoRefreshToken: false),
  ),
  reloj: reloj,
);

/// Repositorio que responde [body]/[status] y guarda cada petición.
SupabaseCitaRepository _repoQueGuarda(
  List<http.BaseRequest> peticiones, {
  String body = '[]',
  int status = 200,
  DateTime Function()? reloj,
}) => _repoHttp(
  MockClient((r) async {
    peticiones.add(r);
    return http.Response(
      body,
      status,
      headers: {'content-type': 'application/json'},
      request: r,
    );
  }),
  reloj: reloj,
);

/// Repositorio cuyo cliente HTTP falla como si no hubiera red.
SupabaseCitaRepository _repoSinRed() => _repoHttp(
  MockClient((_) async => throw const io.SocketException('sin red')),
);

/// Cuerpo JSON de una petición PATCH/POST guardada.
Map<String, dynamic> _cuerpo(http.BaseRequest r) =>
    jsonDecode((r as http.Request).body) as Map<String, dynamic>;

const _filasSolicitudes =
    '[{"id":"s1","fecha_hora":"2026-12-10T14:00:00+00:00",'
    '"franja_preferida":"manana","motivo":"Control","created_at":'
    '"2026-12-01T15:00:00+00:00","veterinario_id":"vet-1",'
    '"clientes":{"nombre":"María Pérez","telefono":"3000000"},'
    '"cita_mascotas":[{"mascotas":{"id":"m1","nombre":"Luna","especie":"perro"}}]},'
    '{"id":"s2","fecha_hora":"2026-12-11T19:00:00+00:00",'
    '"franja_preferida":"tarde","motivo":"Vacuna","created_at":'
    '"2026-12-01T16:00:00+00:00","veterinario_id":"vet-1",'
    '"clientes":{"nombre":"Ana Gómez","telefono":"3000001"},'
    '"cita_mascotas":[]}]';

Future<void> _aceptar(
  SupabaseCitaRepository repo, {
  bool confirmar = false,
  int duracionMin = 30,
}) => repo.aceptarSolicitud(
  id: 'c1',
  fechaHoraUtc: DateTime.utc(2026, 12, 10, 15),
  veterinarioId: 'v',
  confirmar: confirmar,
  duracionMin: duracionMin,
);

Matcher _yaAtendida() => throwsA(
  isA<CitaFailure>()
      .having((f) => f.message, 'message', 'Esta solicitud ya fue atendida.')
      .having((f) => f.yaAtendida, 'yaAtendida', isTrue),
);

void main() {
  group('entre', () {
    test('excluye solicitudes en SQL y manda ambos límites de fecha', () async {
      final peticiones = <http.BaseRequest>[];
      final r = await _repoQueGuarda(
        peticiones,
      ).entre(DateTime.utc(2026, 11, 16, 5), DateTime.utc(2026, 11, 23, 5));
      expect(r, isEmpty);
      final req = peticiones.single;
      expect(req.method, 'GET');
      expect(req.url.path, endsWith('/rest/v1/citas'));
      expect(req.url.queryParameters['estado'], 'neq.solicitada');
      expect(
        req.url.queryParametersAll['fecha_hora'],
        containsAll([
          'gte.2026-11-16T05:00:00.000Z',
          'lt.2026-11-23T05:00:00.000Z',
        ]),
      );
    });
  });

  group('proximas (pin)', () {
    test('las solicitudes nunca cuentan como próximas', () async {
      final peticiones = <http.BaseRequest>[];
      await _repoQueGuarda(
        peticiones,
      ).proximas(desdeUtc: DateTime.utc(2026, 11, 16));
      expect(
        peticiones.single.url.queryParameters['estado'],
        anyOf('in.(pendiente,confirmada)', 'in.("pendiente","confirmada")'),
      );
    });
  });

  group('solicitudes', () {
    test('lee eq.solicitada por created_at ascendente y mapea', () async {
      final peticiones = <http.BaseRequest>[];
      final r = await _repoQueGuarda(
        peticiones,
        body: _filasSolicitudes,
      ).solicitudes();
      final req = peticiones.single;
      expect(req.method, 'GET');
      expect(req.url.path, endsWith('/rest/v1/citas'));
      final q = req.url.queryParameters;
      expect(q['estado'], 'eq.solicitada');
      expect(q['order'], anyOf('created_at.asc', 'created_at.asc.nullslast'));
      expect(r, hasLength(2));
      expect(r.first, isA<SolicitudCita>());
      expect(r.first.clienteNombre, 'María Pérez');
      expect(r.first.nombresMascotas, 'Luna');
      expect(r.last.franja, FranjaSolicitud.tarde);
    });

    test('un SocketException se relanza tal cual', () async {
      final repo = _repoHttp(
        MockClient((_) async => throw const io.SocketException('sin red')),
      );
      await expectLater(repo.solicitudes(), throwsA(isA<io.SocketException>()));
    });

    test(
      'solo pide las de hoy en adelante (inicio del día en Bogotá)',
      () async {
        final peticiones = <http.BaseRequest>[];
        // 03:00 UTC del 3 de diciembre: en Bogotá todavía es el 2.
        await _repoQueGuarda(
          peticiones,
          reloj: () => DateTime.utc(2026, 12, 3, 3, 0),
        ).solicitudes();
        final q = peticiones.single.url.queryParameters;
        expect(q['estado'], 'eq.solicitada');
        expect(q['fecha_hora'], 'gte.2026-12-02T05:00:00.000Z');
      },
    );

    test('un error inesperado se vuelve CitaFailure genérico', () async {
      final repo = _repoQueGuarda([], body: '{"no":"es lista"}');
      await expectLater(
        repo.solicitudes(),
        throwsA(
          isA<CitaFailure>().having(
            (f) => f.message,
            'message',
            'No pudimos cargar las solicitudes.',
          ),
        ),
      );
    });
  });

  group('aceptarSolicitud', () {
    test('PATCH guardado con estado, fecha, veterinario y duración', () async {
      final peticiones = <http.BaseRequest>[];
      await _aceptar(_repoQueGuarda(peticiones, body: '[{"id":"c1"}]'));
      final req = peticiones.single;
      expect(req.method, 'PATCH');
      expect(req.url.path, endsWith('/rest/v1/citas'));
      final q = req.url.queryParameters;
      expect(q['id'], 'eq.c1');
      expect(q['estado'], 'eq.solicitada');
      expect(q['select'], 'id');
      expect(_cuerpo(req), {
        'estado': 'pendiente',
        'fecha_hora': '2026-12-10T15:00:00.000Z',
        'veterinario_id': 'v',
        'duracion_min': 30,
      });
    });

    test('confirmar manda confirmada', () async {
      final peticiones = <http.BaseRequest>[];
      await _aceptar(
        _repoQueGuarda(peticiones, body: '[{"id":"c1"}]'),
        confirmar: true,
        duracionMin: 45,
      );
      expect(_cuerpo(peticiones.single)['estado'], 'confirmada');
      expect(_cuerpo(peticiones.single)['duracion_min'], 45);
    });

    test('0 filas: ya fue atendida', () async {
      await expectLater(_aceptar(_repoQueGuarda([])), _yaAtendida());
    });

    test('sin red: el error se relanza tal cual (no CitaFailure)', () async {
      await expectLater(
        _aceptar(_repoSinRed()),
        throwsA(
          isA<io.SocketException>().having(esErrorDeRed, 'esErrorDeRed', true),
        ),
      );
    });

    test('un error inesperado sin red sigue siendo el genérico', () async {
      await expectLater(
        _aceptar(_repoQueGuarda([], body: '{"no":"es lista"}')),
        throwsA(
          isA<CitaFailure>().having(
            (f) => f.message,
            'message',
            'No pudimos aceptar la solicitud. Inténtalo de nuevo.',
          ),
        ),
      );
    });

    test('LP004 conserva el límite del plan', () async {
      await expectLater(
        _aceptar(
          _repoQueGuarda(
            [],
            body: '{"code":"LP004","message":"x"}',
            status: 400,
          ),
        ),
        throwsA(
          isA<CitaFailure>()
              .having((f) => f.limite, 'limite', LimitePlan.soloLectura)
              .having((f) => f.yaAtendida, 'yaAtendida', isFalse),
        ),
      );
    });

    test('la solicitud original no se puede modificar (23514)', () async {
      await expectLater(
        _aceptar(
          _repoQueGuarda(
            [],
            body:
                '{"code":"23514","message":'
                '"La solicitud original no se puede modificar."}',
            status: 400,
          ),
        ),
        throwsA(
          isA<CitaFailure>().having(
            (f) => f.message,
            'message',
            'Esta solicitud no se puede modificar.',
          ),
        ),
      );
    });
  });

  group('rechazarSolicitud', () {
    test('motivo en blanco se manda como null, con el mismo guard', () async {
      final peticiones = <http.BaseRequest>[];
      await _repoQueGuarda(
        peticiones,
        body: '[{"id":"c1"}]',
      ).rechazarSolicitud('c1', motivo: '  ');
      final req = peticiones.single;
      expect(req.method, 'PATCH');
      final q = req.url.queryParameters;
      expect(q['id'], 'eq.c1');
      expect(q['estado'], 'eq.solicitada');
      expect(q['select'], 'id');
      expect(_cuerpo(req), {'estado': 'cancelada', 'motivo_rechazo': null});
    });

    test('un motivo con texto se recorta', () async {
      final peticiones = <http.BaseRequest>[];
      await _repoQueGuarda(
        peticiones,
        body: '[{"id":"c1"}]',
      ).rechazarSolicitud('c1', motivo: '  Sin agenda  ');
      expect(_cuerpo(peticiones.single)['motivo_rechazo'], 'Sin agenda');
    });

    test('0 filas: ya fue atendida', () async {
      await expectLater(
        _repoQueGuarda([]).rechazarSolicitud('c1'),
        _yaAtendida(),
      );
    });

    test('sin red: el error se relanza tal cual (no CitaFailure)', () async {
      await expectLater(
        _repoSinRed().rechazarSolicitud('c1'),
        throwsA(
          isA<io.SocketException>().having(esErrorDeRed, 'esErrorDeRed', true),
        ),
      );
    });

    test('un 400 JSON sigue siendo CitaFailure', () async {
      await expectLater(
        _repoQueGuarda(
          [],
          body: '{"code":"42501","message":"texto crudo"}',
          status: 400,
        ).rechazarSolicitud('c1'),
        throwsA(isA<CitaFailure>()),
      );
    });

    test('un error inesperado sin red sigue siendo el genérico', () async {
      await expectLater(
        _repoQueGuarda([], body: '{"no":"es lista"}').rechazarSolicitud('c1'),
        throwsA(
          isA<CitaFailure>().having(
            (f) => f.message,
            'message',
            'No pudimos rechazar la solicitud. Inténtalo de nuevo.',
          ),
        ),
      );
    });
  });

  group('mensajeErrorCita - solicitudes', () {
    test('solicitud original inmutable', () {
      expect(
        mensajeErrorCita(
          _check('La solicitud original no se puede modificar.'),
          estado: true,
        ),
        'Esta solicitud no se puede modificar.',
      );
    });

    test('motivo de rechazo fuera de un rechazo', () {
      expect(
        mensajeErrorCita(
          _check(
            'El motivo de rechazo solo se registra al rechazar una solicitud.',
          ),
          estado: true,
        ),
        'El motivo solo se registra al rechazar una solicitud.',
      );
    });
  });

  group('proximas', () {
    test('filtra estado en SQL, desde, orden y límite', () async {
      final peticiones = <http.BaseRequest>[];
      final r = await _repoQueGuarda(
        peticiones,
      ).proximas(desdeUtc: DateTime.utc(2026, 11, 16, 14), limite: 5);
      expect(r, isEmpty);
      expect(peticiones, hasLength(1));
      final req = peticiones.single;
      expect(req.method, 'GET');
      expect(req.url.path, endsWith('/rest/v1/citas'));
      final q = req.url.queryParameters;
      // postgrest-dart cita cada valor; PostgREST lo lee igual que sin comillas.
      expect(
        q['estado'],
        anyOf('in.(pendiente,confirmada)', 'in.("pendiente","confirmada")'),
      );
      expect(q['fecha_hora'], 'gte.2026-11-16T14:00:00.000Z');
      expect(q['order'], anyOf('fecha_hora.asc', 'fecha_hora.asc.nullslast'));
      expect(q['limit'], '5');
    });

    test('un SocketException se relanza tal cual (no CitaFailure)', () async {
      final repo = _repoHttp(
        MockClient((_) async => throw const io.SocketException('sin red')),
      );
      await expectLater(
        repo.proximas(desdeUtc: DateTime.utc(2026, 11, 16)),
        throwsA(isA<io.SocketException>()),
      );
    });

    test('un 400 JSON se vuelve CitaFailure', () async {
      final repo = _repoQueGuarda(
        [],
        body: '{"code":"42501","message":"texto crudo"}',
        status: 400,
      );
      await expectLater(
        repo.proximas(desdeUtc: DateTime.utc(2026, 11, 16)),
        throwsA(isA<CitaFailure>()),
      );
    });
  });

  group('mensajeErrorCita - límites del plan', () {
    const soloLectura =
        'Tu cuenta está en solo lectura. Pide al administrador que active el '
        'plan.';
    test('LP004 por code', () {
      expect(
        mensajeErrorCita(PostgrestException(message: 'x', code: 'LP004')),
        soloLectura,
      );
    });
    test('LP004 solo en hint', () {
      expect(
        mensajeErrorCita(
          PostgrestException(message: 'x', code: 'P0001', hint: 'LP004'),
          estado: true,
        ),
        soloLectura,
      );
    });
    test('limitePlanDe detecta soloLectura', () {
      expect(
        limitePlanDe(PostgrestException(message: 'x', code: 'LP004')),
        LimitePlan.soloLectura,
      );
    });
    test('otros códigos conservan su mensaje', () {
      expect(
        mensajeErrorCita(PostgrestException(message: 'x', code: 'PGRST116')),
        'Esta cita ya no existe.',
      );
    });
  });

  group('mensajeErrorCita - reasignación', () {
    test('veterinario fuera de la clínica (23503)', () {
      expect(
        mensajeErrorCita(
          PostgrestException(
            message: 'Ese veterinario ya no está en tu clínica.',
            code: '23503',
          ),
        ),
        'Ese veterinario ya no está en tu clínica.',
      );
    });

    test('reasignar una cita cerrada (23514)', () {
      expect(
        mensajeErrorCita(
          _check('Solo se pueden reasignar citas pendientes o confirmadas.'),
        ),
        'Solo se pueden reasignar citas pendientes o confirmadas.',
      );
    });
  });

  group('mensajeErrorCita - check_violation (23514)', () {
    test('quitar una mascota con consulta no se confunde con "elige una"', () {
      expect(
        mensajeErrorCita(
          _check(
            'No puedes quitar una mascota que ya tiene consulta registrada '
            'en esta cita.',
          ),
        ),
        'No puedes quitar una mascota que ya tiene consulta registrada en '
        'esta cita.',
      );
    });

    test('sin mascotas pide elegir al menos una', () {
      expect(
        mensajeErrorCita(_check('Elige al menos una mascota.')),
        'Elige al menos una mascota.',
      );
    });

    test('domicilio sin dirección', () {
      expect(
        mensajeErrorCita(_check('citas_domicilio_direccion')),
        'Escribe la dirección para la visita a domicilio.',
      );
    });

    test('cita terminal no editable', () {
      expect(
        mensajeErrorCita(
          _check('Solo se pueden editar citas pendientes o confirmadas.'),
        ),
        'Solo se pueden editar citas pendientes o confirmadas.',
      );
    });

    test('transición de estado rechazada por el trigger', () {
      expect(
        mensajeErrorCita(
          _check('Cambio de estado no permitido: cancelada -> completada.'),
          estado: true,
        ),
        'Esta cita ya no puede cambiar a ese estado.',
      );
    });

    test('columnas fijas de la cita', () {
      expect(
        mensajeErrorCita(
          _check(
            'No se puede cambiar el cliente, la clínica ni el veterinario '
            'de una cita.',
          ),
        ),
        'No se puede cambiar el cliente de una cita.',
      );
    });

    test('mensaje desconocido cae en el genérico', () {
      expect(
        mensajeErrorCita(_check('otra cosa')),
        'Revisa los datos de la cita.',
      );
    });
  });

  group('citaDesdeFila', () {
    Map<String, dynamic> fila() => {
      'id': 'c1',
      'clinica_id': 'cli-1',
      'cliente_id': 'c-1',
      'veterinario_id': 'vet-2',
      'fecha_hora': '2026-09-30T15:30:00Z',
      'duracion_min': 30,
      'modalidad': 'consultorio',
      'motivo': 'Control',
      'estado': 'pendiente',
    };

    test('lee el nombre del embed veterinario', () {
      final c = citaDesdeFila({
        ...fila(),
        'veterinario': {'nombre': 'Luis Torres'},
      });
      expect(c.veterinarioNombre, 'Luis Torres');
    });

    test('sin embed el nombre es null', () {
      expect(citaDesdeFila(fila()).veterinarioNombre, isNull);
    });
  });
}
