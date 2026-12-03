import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:vetapp/features/directory/data/repositories/supabase_directorio_repository.dart';
import 'package:vetapp/features/directory/domain/directorio_failure.dart';

/// Repositorio sobre un cliente HTTP que responde con [responder] y guarda
/// cada petición en [peticiones] (sin red real).
SupabaseDirectorioRepository _repo(
  List<http.Request> peticiones,
  http.Response Function(http.Request r) responder,
) => SupabaseDirectorioRepository(
  SupabaseClient(
    'http://localhost:54321',
    'clave-de-prueba',
    httpClient: MockClient((r) async {
      peticiones.add(r);
      return responder(r);
    }),
    authOptions: const AuthClientOptions(autoRefreshToken: false),
  ),
);

/// Repositorio cuyo cliente HTTP siempre lanza [error].
SupabaseDirectorioRepository _repoQueLanza(Object error) =>
    SupabaseDirectorioRepository(
      SupabaseClient(
        'http://localhost:54321',
        'clave-de-prueba',
        httpClient: MockClient((_) async => throw error),
        authOptions: const AuthClientOptions(autoRefreshToken: false),
      ),
    );

http.Response _json(Object? cuerpo, http.Request r, {int status = 200}) =>
    http.Response.bytes(
      utf8.encode(jsonEncode(cuerpo)),
      status,
      headers: {'content-type': 'application/json; charset=utf-8'},
      request: r,
    );

http.Response _pgError(String code, http.Request r, {int status = 400}) =>
    _json(
      {
        'code': code,
        'message': 'texto crudo del servidor',
        'details': null,
        'hint': null,
      },
      r,
      status: status,
    );

Map<String, dynamic> _fila(String id, {num? calificacion, int? num}) => {
  'id': id,
  'nombre': 'Clínica $id',
  'ciudad': 'Bogotá',
  'direccion': 'Calle 1',
  'telefono': '',
  'horario': null,
  'logo_path': null,
  'calificacion': calificacion,
  'num_resenas': num,
};

Map<String, dynamic> _resena(String id) => {
  'id': id,
  'autor': 'Ana P.',
  'estrellas': 5,
  'comentario': null,
  'created_at': '2026-11-01T10:00:00Z',
  'updated_at': '2026-11-01T10:00:00Z',
  'es_mia': false,
};

Map<String, dynamic> _cuerpo(http.Request r) =>
    jsonDecode(r.body) as Map<String, dynamic>;

Matcher _falla(String mensaje, {bool sinConexion = false}) =>
    isA<DirectorioFailure>()
        .having((f) => f.message, 'message', mensaje)
        .having((f) => f.sinConexion, 'sinConexion', sinConexion);

void main() {
  group('directorio()', () {
    test('llama rpc directorio_clinicas y conserva el orden', () async {
      final p = <http.Request>[];
      final repo = _repo(
        p,
        (r) => _json([_fila('b', calificacion: 4.6, num: 12), _fila('a')], r),
      );
      final lista = await repo.directorio();
      expect(p.single.method, 'POST');
      expect(p.single.url.path, '/rest/v1/rpc/directorio_clinicas');
      expect(lista.map((c) => c.id), ['b', 'a']);
      expect(lista.first.calificacion, 4.6);
      expect(lista.first.numResenas, 12);
      expect(lista.last.calificacion, isNull);
      expect(lista.last.numResenas, 0);
    });

    test('un 400 da kErrorDirectorio', () async {
      final repo = _repo([], (r) => _pgError('P0001', r));
      await expectLater(repo.directorio(), throwsA(_falla(kErrorDirectorio)));
    });
  });

  group('detalle()', () {
    test('envía p_id; null del servidor da null', () async {
      final p = <http.Request>[];
      final repo = _repo(p, (r) => _json(null, r));
      expect(await repo.detalle('x'), isNull);
      expect(p.single.url.path, '/rest/v1/rpc/directorio_clinica');
      expect(_cuerpo(p.single), {'p_id': 'x'});
    });

    test('un objeto da DetalleClinica', () async {
      final repo = _repo(
        [],
        (r) => _json({
          ..._fila('x', calificacion: 4.5, num: 3),
          'vinculado': true,
          'total_resenas': 3,
          'mi_resena': null,
          'resenas_recientes': [_resena('r1')],
        }, r),
      );
      final d = await repo.detalle('x');
      expect(d!.clinica.id, 'x');
      expect(d.vinculado, isTrue);
      expect(d.totalResenas, 3);
      expect(d.recientes.single.id, 'r1');
    });

    test('un 400 da kErrorDetalle', () async {
      final repo = _repo([], (r) => _pgError('P0001', r));
      await expectLater(repo.detalle('x'), throwsA(_falla(kErrorDetalle)));
    });
  });

  group('resenas()', () {
    test('envía cursor en UTC y límite', () async {
      final p = <http.Request>[];
      final repo = _repo(p, (r) => _json([_resena('r1'), _resena('r2')], r));
      final antes = DateTime.utc(2026, 11, 1, 10);
      final lista = await repo.resenas(
        'c',
        antes: antes.toLocal(),
        antesId: 'r',
        limite: 20,
      );
      expect(p.single.url.path, '/rest/v1/rpc/resenas_clinica');
      final b = _cuerpo(p.single);
      expect(b['p_clinica'], 'c');
      expect(DateTime.parse(b['p_antes'] as String), antes);
      expect((b['p_antes'] as String).endsWith('Z'), isTrue);
      expect(b['p_antes_id'], 'r');
      expect(b['p_limite'], 20);
      expect(lista.map((r) => r.id), ['r1', 'r2']);
    });

    test('sin cursor ambas claves van en null', () async {
      final p = <http.Request>[];
      final repo = _repo(p, (r) => _json([], r));
      await repo.resenas('c');
      final b = _cuerpo(p.single);
      expect(b.containsKey('p_antes'), isTrue);
      expect(b['p_antes'], isNull);
      expect(b['p_antes_id'], isNull);
      expect(b['p_limite'], 20);
    });

    test('un 400 da kErrorResenas', () async {
      final repo = _repo([], (r) => _pgError('P0001', r));
      await expectLater(repo.resenas('c'), throwsA(_falla(kErrorResenas)));
    });
  });

  group('guardarResena()', () {
    test('comentario en blanco va como null', () async {
      final p = <http.Request>[];
      final repo = _repo(p, (r) => _json('uuid-1', r));
      await repo.guardarResena(clinicaId: 'c', estrellas: 4, comentario: '   ');
      expect(p.single.url.path, '/rest/v1/rpc/guardar_resena');
      expect(_cuerpo(p.single), {
        'p_clinica_id': 'c',
        'p_estrellas': 4,
        'p_comentario': null,
      });
    });

    test('comentario se recorta', () async {
      final p = <http.Request>[];
      final repo = _repo(p, (r) => _json('uuid-1', r));
      await repo.guardarResena(
        clinicaId: 'c',
        estrellas: 5,
        comentario: '  Excelente ',
      );
      expect(_cuerpo(p.single)['p_comentario'], 'Excelente');
    });

    test('42501 da kSoloDuenosResenan', () async {
      final repo = _repo([], (r) => _pgError('42501', r, status: 403));
      await expectLater(
        repo.guardarResena(clinicaId: 'c', estrellas: 4),
        throwsA(_falla(kSoloDuenosResenan)),
      );
    });

    test('23514 da kErrorGuardarResena', () async {
      final repo = _repo([], (r) => _pgError('23514', r));
      await expectLater(
        repo.guardarResena(clinicaId: 'c', estrellas: 9),
        throwsA(_falla(kErrorGuardarResena)),
      );
    });
  });

  group('borrarResena()', () {
    test('DELETE por clinica_id con select=id; una fila completa', () async {
      final p = <http.Request>[];
      final repo = _repo(
        p,
        (r) => _json([
          {'id': 'r1'},
        ], r),
      );
      await repo.borrarResena('c');
      final r = p.single;
      expect(r.method, 'DELETE');
      expect(r.url.path, '/rest/v1/resenas');
      expect(r.url.queryParameters['clinica_id'], 'eq.c');
      expect(r.url.queryParameters['select'], 'id');
    });

    test('lista vacía es fallo, nunca éxito silencioso', () async {
      final repo = _repo([], (r) => _json([], r));
      await expectLater(
        repo.borrarResena('c'),
        throwsA(_falla(kErrorBorrarResena)),
      );
    });

    test('un 400 da kErrorBorrarResena', () async {
      final repo = _repo([], (r) => _pgError('P0001', r));
      await expectLater(
        repo.borrarResena('c'),
        throwsA(_falla(kErrorBorrarResena)),
      );
    });
  });

  group('sin conexión', () {
    final errores = <String, Object>{
      'SocketException': const SocketException('sin red'),
      'ClientException': http.ClientException('sin red'),
      'TimeoutException': TimeoutException('lento'),
    };
    for (final e in errores.entries) {
      test('${e.key} en las lecturas da el texto sin conexión', () async {
        final repo = _repoQueLanza(e.value);
        final offline = _falla(kMensajeSinConexionLectura, sinConexion: true);
        await expectLater(repo.directorio(), throwsA(offline));
        await expectLater(repo.detalle('x'), throwsA(offline));
        await expectLater(repo.resenas('c'), throwsA(offline));
      });
    }

    test('error desconocido da el genérico', () async {
      final repo = _repoQueLanza(StateError('raro'));
      await expectLater(repo.directorio(), throwsA(_falla(kErrorDirectorio)));
    });
  });

  test('textos fijos en español', () {
    expect(
      kMensajeSinConexionLectura,
      'Sin conexión. Inténtalo de nuevo cuando tengas señal.',
    );
    expect(
      kSoloDuenosResenan,
      'Solo los dueños de mascotas pueden dejar reseñas.',
    );
  });
}
