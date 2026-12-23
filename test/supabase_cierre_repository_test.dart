import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:vetapp/features/auth/data/repositories/supabase_auth_repository.dart';
import 'package:vetapp/features/auth/data/repositories/supabase_cierre_repository.dart';
import 'package:vetapp/features/auth/domain/auth_failure.dart';
import 'package:vetapp/features/auth/domain/cierre_cuenta.dart';

import 'helpers/fake_gotrue.dart';

const _resumen = '/rpc/mi_cuenta_resumen';
const _eliminar = '/rpc/eliminar_mi_cuenta';
const _funcion = '/functions/v1/borrar-acceso';
final _sinRed = http.ClientException('sin red');

Future<SupabaseCierreRepository> _repo(FakeGotrue s) async {
  await s.cliente.auth.signInWithPassword(
    email: 'ana@vetapp.co',
    password: s.clave,
  );
  s.peticiones.clear();
  return SupabaseCierreRepository(s.cliente);
}

Matcher _falla(MotivoCierre motivo, [Object? mensaje]) => throwsA(
  isA<CierreFailure>()
      .having((e) => e.motivo, 'motivo', motivo)
      .having((e) => e.message, 'mensaje', mensaje ?? isNotEmpty),
);

void main() {
  Future<ResultadoCierre> borrar(
    SupabaseCierreRepository r, {
    String clave = 'vieja-clave',
    bool cerrarClinica = false,
  }) => r.eliminar(password: clave, cerrarClinica: cerrarClinica);

  test('lee cada caso del resumen y rechaza uno desconocido', () {
    ResumenCuenta leer(String caso) =>
        resumenDesdeJson({'caso': caso, 'clinica': null, 'pacientes': 3});
    expect([
      for (final c in [
        'dueno',
        'colega',
        'retirado',
        'cierra_clinica',
        'admin_unico',
        'cerrada',
      ])
        leer(c).caso,
    ], CasoCierre.values);
    expect(leer('dueno').pacientes, 3);
    expect(leer('dueno').diasConservacion, 30);
    expect(() => leer('otro'), throwsFormatException);
  });

  test('resumen: sin red, sin cuenta y error del servidor', () async {
    final s = FakeGotrue();
    final r = await _repo(s);
    s.fallar(_resumen, _sinRed);
    await expectLater(r.resumen(), _falla(MotivoCierre.sinConexion));
    s.fallar(_resumen, http.Response('caído', 500));
    await expectLater(r.resumen(), _falla(MotivoCierre.otro));
    s.existe = false;
    await expectLater(
      r.resumen(),
      _falla(MotivoCierre.otro, contains('No encontramos tu cuenta')),
    );
  });

  test(
    'vuelve a ingresar con el correo de la sesión y luego elimina',
    () async {
      final s = FakeGotrue()..caso = 'cierra_clinica';
      final r = await _repo(s);
      final res = await borrar(r, cerrarClinica: true);
      expect(s.peticiones, ['POST /token', 'POST $_eliminar']);
      expect(s.cuerpos['/token']!['email'], 'ana@vetapp.co');
      expect(s.cuerpos[_eliminar], {'p_cerrar_clinica': true});
      expect(res.accesoPendiente, isTrue);
      expect(res.clinicaCerrada, isTrue);
    },
  );

  test(
    'contraseña mala, sin red o límite de intentos: nunca elimina',
    () async {
      final s = FakeGotrue();
      final r = await _repo(s);
      await expectLater(
        borrar(r, clave: 'mala'),
        _falla(MotivoCierre.contrasena, 'La contraseña no es correcta.'),
      );
      s.fallar('/token', _sinRed);
      await expectLater(borrar(r), _falla(MotivoCierre.sinConexion));
      s.fallar(
        '/token',
        FakeGotrue.error(429, 'over_request_rate_limit', 'Request rate limit'),
      );
      await expectLater(
        borrar(r),
        _falla(MotivoCierre.otro, contains('Demasiados intentos')),
      );
      expect(s.veces('POST $_eliminar'), 0);
    },
  );

  for (final (codigo, motivo) in [
    ('CU001', MotivoCierre.contrasenaReciente),
    ('CU002', MotivoCierre.adminUnico),
    ('CU003', MotivoCierre.cierraClinica),
    ('23503', MotivoCierre.otro),
    ('PGRST202', MotivoCierre.otro),
  ]) {
    test('$codigo se traduce sin releer', () async {
      final s = FakeGotrue();
      final r = await _repo(s);
      s.fallar(_eliminar, FakeGotrue.errorSql(codigo));
      await expectLater(borrar(r), _falla(motivo));
      expect(s.veces('POST $_resumen'), 0);
    });
  }

  test('CU004: la cuenta ya estaba cerrada', () async {
    final s = FakeGotrue()..cerradaAt = '2026-12-22T15:00:00Z';
    final r = await _repo(s);
    s.fallar(_eliminar, FakeGotrue.errorSql('CU004'));
    expect((await borrar(r)).accesoPendiente, isTrue);
  });

  group('respuesta perdida después de eliminar', () {
    for (final conRegistros in [true, false]) {
      test('con registros $conRegistros: relee y da por eliminada', () async {
        final s = FakeGotrue()
          ..conRegistros = conRegistros
          ..respuestasPerdidas.add(_eliminar);
        final r = await _repo(s);
        final res = await borrar(r);
        expect(res.accesoPendiente, conRegistros);
        expect(res.clinicaCerrada, isFalse);
        expect(s.veces('POST $_eliminar'), 1);
      });
    }

    test('sin poder releer: incierto, nunca "falló"', () async {
      final s = FakeGotrue()..respuestasPerdidas.add(_eliminar);
      final r = await _repo(s);
      s.fallar(_resumen, _sinRed);
      await expectLater(
        borrar(r),
        _falla(MotivoCierre.incierto, contains('no sabemos')),
      );
      expect((await r.comprobar()).accesoPendiente, isTrue);
    });

    test('un 504 de la pasarela también se relee', () async {
      final s = FakeGotrue();
      final r = await _repo(s);
      s.fallar(_eliminar, http.Response('gateway', 504));
      await expectLater(borrar(r), _falla(MotivoCierre.sigueActiva));
      expect(s.veces('POST $_resumen'), 1);
    });
  });

  test('borrar-acceso: 200, 502, 500 y sin red', () async {
    final s = FakeGotrue();
    final r = await _repo(s);
    s.fallar(
      _funcion,
      http.Response(
        '{"ok":true}',
        200,
        headers: {'content-type': 'application/json'},
      ),
    );
    expect(await r.quitarAcceso(), isTrue);
    for (final fallo in [
      http.Response('{"error":"incompleto"}', 502),
      http.Response('{"error":"interno"}', 500),
      _sinRed,
    ]) {
      s.fallar(_funcion, fallo);
      expect(await r.quitarAcceso(), isFalse);
    }
  });

  test('cerrar sesión borra la local aunque el servidor falle', () async {
    for (final fallo in [
      FakeGotrue.error(403, 'user_not_found', 'x'),
      http.Response('caído', 500),
      _sinRed,
    ]) {
      final s = FakeGotrue();
      final r = await _repo(s);
      s.fallar('/logout', fallo);
      await r.cerrarSesionLocal();
      expect(s.cliente.auth.currentSession, isNull);
    }
  });

  group('perfil', () {
    test('sin la columna cerrada_at la cuenta está abierta', () async {
      final s = FakeGotrue();
      await _repo(s);
      final auth = SupabaseAuthRepository(s.cliente);
      expect((await auth.profileForCurrentUser()).cerrada, isFalse);
      s.cerradaAt = '2026-12-22T15:00:00Z';
      expect((await auth.profileForCurrentUser()).cerrada, isTrue);
    });

    test('solo un perfil inexistente cuenta como sin perfil', () async {
      final s = FakeGotrue();
      await _repo(s);
      final auth = SupabaseAuthRepository(s.cliente);
      Matcher sinPerfil(bool v) => throwsA(
        isA<AuthFailure>().having((e) => e.sinPerfil, 'sinPerfil', v),
      );
      s.fallar('/perfiles', FakeGotrue.errorSql('42703'));
      await expectLater(auth.profileForCurrentUser(), sinPerfil(false));
      s.existe = false;
      await expectLater(auth.profileForCurrentUser(), sinPerfil(true));
    });
  });
}
