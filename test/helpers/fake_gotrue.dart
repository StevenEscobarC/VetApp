import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Servidor de Supabase Auth en memoria para el SDK real: el cliente gotrue
/// procesa respuestas, sesión y eventos como en producción, sin red. Reproduce
/// lo que importa de la recuperación de contraseña: el código sirve una sola
/// vez, la sesión que abre lleva `amr: otp` y la de contraseña `amr: password`.
class FakeGotrue {
  FakeGotrue({this.rol = 'VETERINARIO', this.clave = 'vieja-clave'});

  final String rol;
  String clave;
  String codigo = '123456';
  bool _codigoConsumido = false;

  /// `MÉTODO /ruta` de cada petición, en orden.
  final peticiones = <String>[];

  /// Respuesta forzada (una sola vez cada una) por ruta, antes de la normal.
  final forzadas = <String, List<Object>>{};

  /// Se espera antes de responder a la ruta dada.
  final esperas = <String, Future<void>>{};

  /// Cuerpo JSON de la última petición a cada ruta.
  final cuerpos = <String, Map<String, dynamic>>{};

  /// Rutas cuyo efecto se aplica pero cuya respuesta se pierde (una vez).
  final respuestasPerdidas = <String>{};

  // Eliminar la cuenta (`eliminar_mi_cuenta`, `borrar-acceso`).
  String caso = 'colega';

  /// Es autora de registros: el perfil se conserva cerrado (`pendiente`).
  bool conRegistros = true;
  bool activo = true;
  String? cerradaAt;
  bool existe = true;

  int veces(String peticion) => peticiones.where((p) => p == peticion).length;

  void fallar(String ruta, Object respuesta) =>
      (forzadas[ruta] ??= []).add(respuesta);

  static http.Response error(int status, String code, String msg) =>
      _json({'code': status, 'error_code': code, 'msg': msg}, status);

  late final SupabaseClient cliente = SupabaseClient(
    'http://localhost',
    'clave-publica-falsa',
    httpClient: MockClient(_responder),
    authOptions: const AuthClientOptions(
      autoRefreshToken: false,
      authFlowType: AuthFlowType.implicit,
    ),
  );

  Future<http.Response> _responder(http.Request request) async {
    final ruta = request.url.path.replaceFirst(RegExp(r'^/(auth|rest)/v1'), '');
    final respuesta = await _procesar(request);
    if (respuestasPerdidas.remove(ruta)) {
      throw http.ClientException('conexión perdida');
    }
    return respuesta;
  }

  Future<http.Response> _procesar(http.Request request) async {
    final ruta = request.url.path.replaceFirst(RegExp(r'^/(auth|rest)/v1'), '');
    peticiones.add('${request.method} $ruta');
    await esperas[ruta];
    final cola = forzadas[ruta];
    if (cola != null && cola.isNotEmpty) {
      final forzada = cola.removeAt(0);
      if (forzada is http.Response) {
        // postgrest lee `response.request`, que un MockClient no pone.
        return http.Response.bytes(
          forzada.bodyBytes,
          forzada.statusCode,
          headers: forzada.headers,
          request: request,
        );
      }
      throw forzada;
    }
    final cuerpo = request.method == 'GET' || request.body.isEmpty
        ? const <String, dynamic>{}
        : jsonDecode(request.body) as Map<String, dynamic>? ?? const {};
    cuerpos[ruta] = cuerpo;
    switch (ruta) {
      case '/rpc/mi_cuenta_resumen':
        if (!existe) return errorSql('42501', request);
        return _json(
          {
            'caso': cerradaAt != null ? 'cerrada' : caso,
            'dias_conservacion': 30,
            'clinica': 'Clínica Patitas',
            'pacientes': 12,
            'colegas': 1,
            'mis_citas_futuras': 0,
            'resenas': 0,
            'veterinarias_vinculadas': 0,
          },
          200,
          request,
        );
      case '/rpc/eliminar_mi_cuenta':
        if (!existe) return errorSql('42501', request);
        if (conRegistros) {
          cerradaAt = '2026-12-22T15:00:00Z';
          activo = false;
        } else {
          existe = false;
        }
        return _json(
          {
            'resultado': conRegistros ? 'pendiente' : 'eliminada',
            'clinica_cerrada': caso == 'cierra_clinica',
          },
          200,
          request,
        );
      case '/functions/v1/borrar-acceso':
        // Texto y no JSON: functions_client decodifica el JSON en un isolate,
        // que nunca responde bajo el reloj falso de los widget tests.
        return http.Response('ok', 200, request: request);
      case '/recover':
        return _json({});
      case '/verify':
        if (cuerpo['type'] != 'recovery' ||
            cuerpo['token'] != codigo ||
            _codigoConsumido) {
          return error(403, 'otp_expired', 'Token has expired or is invalid');
        }
        _codigoConsumido = true;
        return _json(sesionJson('otp'));
      case '/user':
        clave = cuerpo['password'] as String;
        return _json(_usuario);
      case '/token':
        return cuerpo['password'] == clave
            ? _json(sesionJson('password'))
            : error(400, 'invalid_credentials', 'Invalid login credentials');
      case '/logout':
        return http.Response('', 204);
      case '/perfiles':
        if (!existe) {
          return _json(
            {'code': 'PGRST116', 'message': 'no rows', 'details': null},
            406,
            request,
          );
        }
        return _json(
          {
            'id': _usuario['id'],
            'nombre': 'Ana Ramírez',
            'rol': rol,
            'telefono': '',
            'clinica_id': rol == 'VETERINARIO' ? 'cli-1' : null,
            'rol_clinica': rol == 'VETERINARIO' ? 'admin' : null,
            'activo': activo,
            'cerrada_at': ?cerradaAt,
            'matricula': null,
            'clinicas': null,
          },
          200,
          request,
        );
    }
    return http.Response('ruta inesperada', 404);
  }

  /// Error de una función SQL tal como lo entrega PostgREST.
  static http.Response errorSql(String codigo, [http.Request? request]) =>
      _json(
        {'code': codigo, 'message': 'x', 'details': null, 'hint': null},
        codigo == '42501' ? 403 : 400,
        request,
      );

  static http.Response _json(
    Object cuerpo, [
    int status = 200,
    http.Request? request,
  ]) => http.Response(
    jsonEncode(cuerpo),
    status,
    headers: {'content-type': 'application/json; charset=utf-8'},
    request: request,
  );

  static const _usuario = {
    'id': 'user-1',
    'aud': 'authenticated',
    'email': 'ana@vetapp.co',
    'app_metadata': <String, dynamic>{},
    'user_metadata': <String, dynamic>{},
    'created_at': '2026-01-01T00:00:00Z',
  };

  /// Sesión con un JWT falso cuyo `amr` declara el método de acceso.
  static Map<String, dynamic> sesionJson(String metodo) {
    final ahora = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    String parte(Object o) =>
        base64Url.encode(utf8.encode(jsonEncode(o))).replaceAll('=', '');
    final jwt = [
      parte({'alg': 'HS256', 'typ': 'JWT'}),
      parte({
        'sub': 'user-1',
        'exp': ahora + 3600,
        'aal': 'aal1',
        'amr': [
          {'method': metodo, 'timestamp': ahora},
        ],
      }),
      'firma',
    ].join('.');
    return {
      'access_token': jwt,
      'token_type': 'bearer',
      'expires_in': 3600,
      'expires_at': ahora + 3600,
      'refresh_token': 'refresco-$metodo',
      'user': _usuario,
    };
  }
}
