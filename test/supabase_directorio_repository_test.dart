import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:vetapp/features/directory/data/repositories/supabase_directorio_repository.dart';
import 'package:vetapp/features/directory/domain/directorio_failure.dart';
import 'package:vetapp/features/directory/domain/moderacion_resenas.dart';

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

    test('sin los campos nuevos se comporta como antes', () async {
      final repo = _repo(
        [],
        (r) => _json({
          ..._fila('x'),
          'vinculado': true,
          'mi_resena': _resena('m'),
        }, r),
      );
      final d = await repo.detalle('x');
      expect(d!.enDirectorio, isTrue);
      expect(d.puedeResenar, isTrue);
      expect(d.miResena!.oculta, isFalse);
    });

    test('lee en_directorio, puede_resenar y mi_resena.oculta', () async {
      final repo = _repo(
        [],
        (r) => _json({
          ..._fila('x'),
          'vinculado': true,
          'en_directorio': false,
          'puede_resenar': false,
          'mi_resena': {..._resena('m'), 'oculta': true},
        }, r),
      );
      final d = await repo.detalle('x');
      expect(d!.enDirectorio, isFalse);
      expect(d.puedeResenar, isFalse);
      expect(d.miResena!.oculta, isTrue);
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

    test('42501 da kClinicaFueraDelDirectorio', () async {
      final repo = _repo([], (r) => _pgError('42501', r, status: 403));
      await expectLater(
        repo.guardarResena(clinicaId: 'c', estrellas: 4),
        throwsA(_falla(kClinicaFueraDelDirectorio)),
      );
    });

    test('23514 da kErrorGuardarResena', () async {
      final repo = _repo([], (r) => _pgError('23514', r));
      await expectLater(
        repo.guardarResena(clinicaId: 'c', estrellas: 9),
        throwsA(_falla(kErrorGuardarResena)),
      );
    });

    test('RE001 y RE002 dan su mensaje fijo', () async {
      for (final (codigo, mensaje) in [
        ('RE001', kFaltaPrimeraVisita),
        ('RE002', kResenaModerada),
      ]) {
        final repo = _repo([], (r) => _pgError(codigo, r));
        await expectLater(
          repo.guardarResena(clinicaId: 'c', estrellas: 4),
          throwsA(_falla(mensaje)),
          reason: codigo,
        );
      }
    });
  });

  group('reportarResena()', () {
    test('envía reseña, motivo y detalle recortado', () async {
      final p = <http.Request>[];
      final repo = _repo(
        p,
        (r) => _json({'ok': true, 'ya_reportada': false}, r),
      );
      final ya = await repo.reportarResena(
        resenaId: 'r1',
        motivo: MotivoReporte.datosPersonales,
        detalle: '  Sale un teléfono ',
      );
      expect(ya, isFalse);
      expect(p.single.url.path, '/rest/v1/rpc/reportar_resena');
      expect(_cuerpo(p.single), {
        'p_resena': 'r1',
        'p_motivo': 'datos_personales',
        'p_detalle': 'Sale un teléfono',
      });
    });

    test('detalle en blanco va null; ya_reportada llega al llamador', () async {
      final p = <http.Request>[];
      final repo = _repo(
        p,
        (r) => _json({'ok': true, 'ya_reportada': true}, r),
      );
      final ya = await repo.reportarResena(
        resenaId: 'r1',
        motivo: MotivoReporte.spam,
        detalle: '  ',
      );
      expect(ya, isTrue);
      expect(_cuerpo(p.single)['p_detalle'], isNull);
    });

    test('las claves de los motivos son las del servidor', () {
      expect(MotivoReporte.values.map((m) => m.clave), [
        'ofensiva',
        'falsa',
        'spam',
        'datos_personales',
        'otro',
      ]);
    });

    test('cada código da su mensaje fijo, nunca el texto crudo', () async {
      for (final (codigo, mensaje) in [
        ('RE003', kResenaNoDisponible),
        ('RE004', kTopeReportes),
        ('23514', kErrorReporteInvalido),
        ('42501', kSesionRequerida),
        ('P0001', kErrorReportarResena),
      ]) {
        final repo = _repo([], (r) => _pgError(codigo, r));
        await expectLater(
          repo.reportarResena(resenaId: 'r1', motivo: MotivoReporte.otro),
          throwsA(_falla(mensaje)),
          reason: codigo,
        );
      }
    });
  });

  group('autores bloqueados', () {
    test('bloquearAutor envía la reseña', () async {
      final p = <http.Request>[];
      final repo = _repo(
        p,
        (r) => _json({'ok': true, 'ya_bloqueado': true}, r),
      );
      await repo.bloquearAutor('r1');
      expect(p.single.url.path, '/rest/v1/rpc/bloquear_autor_resena');
      expect(_cuerpo(p.single), {'p_resena': 'r1'});
    });

    test('bloquearAutor traduce los códigos', () async {
      for (final (codigo, mensaje) in [
        ('RE003', kResenaNoDisponible),
        ('42501', kSesionRequerida),
        ('P0001', kErrorBloquearAutor),
      ]) {
        final repo = _repo([], (r) => _pgError(codigo, r));
        await expectLater(
          repo.bloquearAutor('r1'),
          throwsA(_falla(mensaje)),
          reason: codigo,
        );
      }
    });

    test('autoresBloqueados lee id del bloqueo, autor y fecha', () async {
      final p = <http.Request>[];
      final repo = _repo(
        p,
        (r) => _json([
          {
            'id': 'b1',
            'autor': 'Ana P.',
            'bloqueado_at': '2026-11-01T10:00:00+00:00',
          },
        ], r),
      );
      final lista = await repo.autoresBloqueados();
      expect(p.single.url.path, '/rest/v1/rpc/autores_bloqueados');
      expect(lista.single.id, 'b1');
      expect(lista.single.autor, 'Ana P.');
      expect(lista.single.bloqueadoEn, DateTime.utc(2026, 11, 1, 10));
    });

    test('desbloquearAutor envía el bloqueo; false no es fallo', () async {
      final p = <http.Request>[];
      final repo = _repo(p, (r) => _json(false, r));
      await repo.desbloquearAutor('b1');
      expect(p.single.url.path, '/rest/v1/rpc/desbloquear_autor');
      expect(_cuerpo(p.single), {'p_bloqueo': 'b1'});
    });

    test('un 400 da el genérico de cada operación', () async {
      final repo = _repo([], (r) => _pgError('P0001', r));
      await expectLater(
        repo.autoresBloqueados(),
        throwsA(_falla(kErrorAutoresBloqueados)),
      );
      await expectLater(
        repo.desbloquearAutor('b1'),
        throwsA(_falla(kErrorDesbloquearAutor)),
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
      kClinicaFueraDelDirectorio,
      'Esta veterinaria ya no está en el directorio.',
    );
  });
}
