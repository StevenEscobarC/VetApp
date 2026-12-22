import 'dart:convert';
import 'dart:io' as io;

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:vetapp/features/client_portal/data/repositories/supabase_portal_cliente_repository.dart';
import 'package:vetapp/features/client_portal/domain/portal_failure.dart';
import 'package:vetapp/features/client_portal/domain/vinculacion_failure.dart';

import 'helpers/fake_portal_cliente.dart';

/// Repositorio sobre un MockClient que responde [cuerpo] con [estado] y
/// guarda cada petición (con su cuerpo) en [peticiones].
SupabasePortalClienteRepository _repo(
  List<({http.BaseRequest req, String body})> peticiones, {
  String cuerpo = '[]',
  int estado = 200,
}) => SupabasePortalClienteRepository(
  SupabaseClient(
    'http://localhost:54321',
    'clave-de-prueba',
    httpClient: MockClient((r) async {
      peticiones.add((req: r, body: r.body));
      return http.Response.bytes(
        utf8.encode(cuerpo),
        estado,
        headers: {'content-type': 'application/json; charset=utf-8'},
        request: r,
      );
    }),
    authOptions: const AuthClientOptions(autoRefreshToken: false),
  ),
);

SupabasePortalClienteRepository _repoQueLanza(Object error) =>
    SupabasePortalClienteRepository(
      SupabaseClient(
        'http://localhost:54321',
        'clave-de-prueba',
        httpClient: MockClient((_) async => throw error),
        authOptions: const AuthClientOptions(autoRefreshToken: false),
      ),
    );

String _errorPg(String code, String message) => jsonEncode({
  'code': code,
  'message': message,
  'details': null,
  'hint': null,
});

Matcher _vinculacion(String mensaje, TipoVinculacion tipo) =>
    isA<VinculacionFailure>()
        .having((f) => f.message, 'message', mensaje)
        .having((f) => f.tipo, 'tipo', tipo);

Matcher _portal(String mensaje, {bool sinConexion = false}) =>
    isA<PortalFailure>()
        .having((f) => f.message, 'message', mensaje)
        .having((f) => f.sinConexion, 'sinConexion', sinConexion);

const _grupoJson = '''
[{"clinica": {"id": "k1", "nombre": "Clínica Sol", "ciudad": "Medellín",
  "telefono": "tel-clinica", "logo_path": null, "en_directorio": true},
  "mascotas": [{"id": "m1", "nombre": "Luna", "especie": "perro",
    "raza": null, "fecha_nacimiento": null}],
  "citas": [{"id": "c1", "fecha_hora": "2026-12-10T14:00:00+00:00",
    "estado": "solicitada", "franja_preferida": "manana", "motivo": "Vacuna",
    "motivo_rechazo": null, "es_solicitud": true, "mascotas": ["Luna"]}]}]
''';

void main() {
  test('constantes con el texto exacto de UI-SPEC', () {
    expect(
      kMensajeSinConexionLectura,
      'Sin conexión. Inténtalo de nuevo cuando tengas señal.',
    );
    expect(kErrorMisMascotas, 'No pudimos cargar tus mascotas.');
    expect(
      kCodigoInvalido,
      'Código no válido o vencido. Pídele a tu veterinario uno nuevo.',
    );
    expect(
      kLimiteIntentos,
      'Superaste el límite de 5 intentos. Inténtalo de nuevo en una hora.',
    );
    expect(
      kVinculacionSaturada,
      'Hay demasiados intentos de vinculación en este momento. Inténtalo de '
      'nuevo en una hora.',
    );
    expect(
      kErrorVincular,
      'No pudimos vincular tu cuenta. Inténtalo de nuevo.',
    );
    expect(
      kMascotaNoVinculada,
      'Esta mascota ya no está vinculada a tu cuenta en esta clínica.',
    );
    expect(
      kTopeSolicitudes,
      'Ya tienes 3 solicitudes pendientes en esta veterinaria. Espera a que te respondan.',
    );
    expect(
      kClinicaSinSolicitudes,
      'Esta veterinaria no está recibiendo solicitudes.',
    );
    expect(
      kErrorSolicitar,
      'No pudimos enviar la solicitud. Inténtalo de nuevo.',
    );
  });

  group('misMascotas', () {
    test('POST rpc/mis_mascotas; [] da lista vacía', () async {
      final p = <({http.BaseRequest req, String body})>[];
      expect(await _repo(p).misMascotas(), isEmpty);
      expect(p.single.req.method, 'POST');
      expect(p.single.req.url.path, '/rest/v1/rpc/mis_mascotas');
    });

    test('un grupo se mapea', () async {
      final p = <({http.BaseRequest req, String body})>[];
      final g = await _repo(p, cuerpo: _grupoJson).misMascotas();
      expect(g, hasLength(1));
      expect(g.single.clinica.nombre, 'Clínica Sol');
      expect(g.single.mascotas.single.nombre, 'Luna');
      expect(g.single.citas.single.franjaPreferida, 'manana');
    });

    test('red -> texto sin conexión con sinConexion', () async {
      await expectLater(
        _repoQueLanza(const io.SocketException('sin red')).misMascotas(),
        throwsA(_portal(kMensajeSinConexionLectura, sinConexion: true)),
      );
    });

    test('400 -> kErrorMisMascotas', () async {
      final p = <({http.BaseRequest req, String body})>[];
      await expectLater(
        _repo(
          p,
          cuerpo: _errorPg('XX000', 'texto crudo'),
          estado: 400,
        ).misMascotas(),
        throwsA(_portal(kErrorMisMascotas)),
      );
    });
  });

  group('vincular', () {
    test('ok:true -> ResultadoVinculacion; manda p_codigo', () async {
      final p = <({http.BaseRequest req, String body})>[];
      final r = await _repo(
        p,
        cuerpo:
            '{"ok": true, "clinica": {"id": "k", "nombre": "Clínica Sol"}, '
            '"mascotas": 2}',
      ).vincular('123456');
      expect(p.single.req.url.path, '/rest/v1/rpc/vincular_cliente');
      expect(jsonDecode(p.single.body), {'p_codigo': '123456'});
      expect(r.clinicaId, 'k');
      expect(r.clinicaNombre, 'Clínica Sol');
      expect(r.mascotas, 2);
    });

    test('invalido -> kCodigoInvalido / invalido', () async {
      final p = <({http.BaseRequest req, String body})>[];
      await expectLater(
        _repo(
          p,
          cuerpo:
              '{"ok": false, "motivo": "invalido", '
              '"intentos_restantes": 3}',
        ).vincular('123456'),
        throwsA(_vinculacion(kCodigoInvalido, TipoVinculacion.invalido)),
      );
      expect(p, hasLength(1), reason: 'sin reintentos (T-09-02)');
    });

    test('bloqueado -> kLimiteIntentos / limite', () async {
      final p = <({http.BaseRequest req, String body})>[];
      await expectLater(
        _repo(
          p,
          cuerpo:
              '{"ok": false, "motivo": "bloqueado", '
              '"intentos_restantes": 0}',
        ).vincular('123456'),
        throwsA(_vinculacion(kLimiteIntentos, TipoVinculacion.limite)),
      );
    });

    test('saturado -> kVinculacionSaturada / limite (WR-05)', () async {
      final p = <({http.BaseRequest req, String body})>[];
      await expectLater(
        _repo(
          p,
          cuerpo:
              '{"ok": false, "motivo": "saturado", '
              '"intentos_restantes": 0}',
        ).vincular('123456'),
        throwsA(_vinculacion(kVinculacionSaturada, TipoVinculacion.limite)),
      );
      expect(p, hasLength(1), reason: 'sin reintentos (T-09-02)');
    });

    // 09-24: un motivo desconocido es un desfase de contrato, nunca "código
    // no válido" (el dueño pediría otro código para nada).
    test('motivo desconocido -> kErrorVincular / otro', () async {
      final p = <({http.BaseRequest req, String body})>[];
      await expectLater(
        _repo(
          p,
          cuerpo: '{"ok": false, "motivo": "algo_nuevo"}',
        ).vincular('123456'),
        throwsA(_vinculacion(kErrorVincular, TipoVinculacion.otro)),
      );
    });

    test('sin motivo -> kErrorVincular / otro', () async {
      final p = <({http.BaseRequest req, String body})>[];
      await expectLater(
        _repo(p, cuerpo: '{"ok": false}').vincular('123456'),
        throwsA(_vinculacion(kErrorVincular, TipoVinculacion.otro)),
      );
    });

    test('red -> sinConexion', () async {
      await expectLater(
        _repoQueLanza(const io.SocketException('sin red')).vincular('123456'),
        throwsA(
          _vinculacion(kMensajeSinConexionLectura, TipoVinculacion.sinConexion),
        ),
      );
    });

    test('400 -> kErrorVincular / otro', () async {
      final p = <({http.BaseRequest req, String body})>[];
      await expectLater(
        _repo(
          p,
          cuerpo: _errorPg('42501', 'texto crudo'),
          estado: 400,
        ).vincular('123456'),
        throwsA(_vinculacion(kErrorVincular, TipoVinculacion.otro)),
      );
    });
  });

  group('solicitarCita', () {
    test('p_fecha es el día de Bogotá; motivo en blanco -> null', () async {
      final p = <({http.BaseRequest req, String body})>[];
      // 02:00 UTC del 11 = 21:00 del 10 en Bogotá.
      final id = await _repo(p, cuerpo: '"uuid-1"').solicitarCita(
        mascotaId: 'm',
        fecha: DateTime.utc(2026, 12, 11, 2),
        franja: 'tarde',
        motivo: '  ',
      );
      expect(id, 'uuid-1');
      expect(p.single.req.url.path, '/rest/v1/rpc/solicitar_cita');
      expect(jsonDecode(p.single.body), {
        'p_mascota_id': 'm',
        'p_fecha': '2026-12-10',
        'p_franja': 'tarde',
        'p_motivo': null,
      });
    });

    test('mes y día con cero a la izquierda; motivo recortado', () async {
      final p = <({http.BaseRequest req, String body})>[];
      await _repo(p, cuerpo: '"uuid-2"').solicitarCita(
        mascotaId: 'm',
        fecha: DateTime.utc(2027, 3, 5, 15),
        franja: 'manana',
        motivo: ' Vacuna ',
      );
      final body = jsonDecode(p.single.body) as Map<String, dynamic>;
      expect(body['p_fecha'], '2027-03-05');
      expect(body['p_franja'], 'manana');
      expect(body['p_motivo'], 'Vacuna');
    });

    Future<void> error(String code, String mensaje, String esperado) async {
      final p = <({http.BaseRequest req, String body})>[];
      await expectLater(
        _repo(p, cuerpo: _errorPg(code, mensaje), estado: 400).solicitarCita(
          mascotaId: 'm',
          fecha: DateTime.utc(2026, 12, 10, 15),
          franja: 'manana',
        ),
        throwsA(_portal(esperado)),
      );
    }

    test(
      '42501 mascota no vinculada',
      () => error(
        '42501',
        'Esa mascota no está vinculada a tu cuenta.',
        kMascotaNoVinculada,
      ),
    );

    test(
      '23514 tope de solicitudes',
      () => error(
        '23514',
        'Ya tienes 3 solicitudes pendientes en esta veterinaria.',
        kTopeSolicitudes,
      ),
    );

    test(
      '23514 clínica sin solicitudes',
      () => error(
        '23514',
        'Esta veterinaria no está recibiendo solicitudes.',
        kClinicaSinSolicitudes,
      ),
    );

    test('cualquier otro -> kErrorSolicitar', () async {
      await error('23514', 'La fecha está fuera de rango.', kErrorSolicitar);
      await error(
        '42501',
        'Solo una cuenta de dueño puede solicitar citas.',
        kErrorSolicitar,
      );
    });

    test('red -> sin conexión', () async {
      await expectLater(
        _repoQueLanza(const io.SocketException('sin red')).solicitarCita(
          mascotaId: 'm',
          fecha: DateTime.utc(2026, 12, 10, 15),
          franja: 'manana',
        ),
        throwsA(_portal(kMensajeSinConexionLectura, sinConexion: true)),
      );
    });
  });

  test(
    'FakePortalClienteRepository registra llamadas, códigos y solicitudes',
    () async {
      final fake = FakePortalClienteRepository();
      await fake.misMascotas();
      await fake.vincular('654321');
      await fake.solicitarCita(
        mascotaId: 'm',
        fecha: DateTime.utc(2026, 12, 10),
        franja: 'tarde',
        motivo: 'Control',
      );
      expect(fake.llamadas, ['misMascotas', 'vincular', 'solicitarCita']);
      expect(fake.codigos, ['654321']);
      expect(fake.solicitudes.single.franja, 'tarde');
      expect(fake.solicitudes.single.motivo, 'Control');
    },
  );
}
