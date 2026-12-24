import 'dart:async';
import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'copia_local.dart';
import 'error_de_red.dart';

/// Lo que la app sabe de la señal por el resultado real de sus peticiones, no
/// por si hay wifi: una red sin internet cuenta como sin señal.
@immutable
class EstadoConexion {
  const EstadoConexion({this.sinSenal = false, this.datosDe});

  final bool sinSenal;

  /// Cuándo se guardó la última copia que se mostró sin señal.
  final DateTime? datosDe;

  @override
  bool operator ==(Object other) =>
      other is EstadoConexion &&
      other.sinSenal == sinSenal &&
      other.datosDe == datosDe;

  @override
  int get hashCode => Object.hash(sinSenal, datosDe);
}

/// Tablas y funciones de solo lectura que un veterinario necesita en una
/// visita. Todo lo demás (cobros, inventario, portal del dueño, directorio)
/// sigue fallando sin señal, porque mostrarlo viejo haría daño.
const _tablasConCopia = {
  'perfiles',
  'clinicas',
  'clientes',
  'mascotas',
  'mascota_pesos',
  'consultas',
  'citas',
};
const _funcionesConCopia = {
  'mi_plan',
  'inicio_resumen',
  'protocolos_efectivos',
  'carne_de_mascota',
  'vacunas_pendientes',
  'vacunas_resumen',
  'vacunas_resumen_mascotas',
};

/// Cliente HTTP de los datos: guarda cada lectura que sale bien y, si la
/// siguiente no llega al servidor, responde con la copia. Los repositorios no
/// se enteran, así que toda pantalla de lectura funciona sin señal sin código
/// propio.
///
/// La clave lleva el usuario: una cuenta nunca lee la copia de otra.
class ClienteConCopia extends http.BaseClient {
  ClienteConCopia(
    this._red,
    this._copia, {
    required String? Function() usuarioId,
    DateTime Function() reloj = DateTime.now,
  }) : _usuarioId = usuarioId,
       _reloj = reloj;

  /// Cuánto se espera al servidor habiendo copia; con la señal ya caída, menos.
  static const esperaConCopia = Duration(seconds: 8);
  static const esperaSinSenal = Duration(seconds: 2);

  final http.Client _red;
  final CopiaLocal _copia;
  final String? Function() _usuarioId;
  final DateTime Function() _reloj;

  final estado = ValueNotifier(const EstadoConexion());

  /// Quien perdió el acceso a la clínica sigue con su sesión: mientras esté en
  /// `true` no se guarda nada suyo.
  bool pausada = false;

  /// Lecturas que no quedaron guardadas de nuevo: no se pudo escribir, o se
  /// respondió con la copia. La descarga lo compara para no decir "completa".
  int lecturasSinGuardar = 0;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final usuario = _usuarioId();
    final clave = usuario == null ? null : claveDeCopia(request, usuario);
    if (clave == null) {
      final r = await _enRed(request, () => _red.send(request));
      _anotar(r.statusCode);
      return r;
    }

    final enCurso = _pedir(request, clave, usuario!);
    http.Response respuesta;
    try {
      respuesta = await enCurso.timeout(
        estado.value.sinSenal ? esperaSinSenal : esperaConCopia,
      );
    } catch (e) {
      if (!esErrorDeRed(e)) rethrow;
      final copia = await _leer(clave, request);
      if (copia != null) return copia;
      if (e is! TimeoutException) rethrow;
      respuesta = await enCurso;
    }
    // 401: la sesión venció y no se pudo renovar (tokenDeDatos). 502-504: el
    // servidor no responde aunque haya red.
    if (respuesta.statusCode == 401 || respuesta.statusCode >= 502) {
      final copia = await _leer(clave, request);
      if (copia != null) return copia;
    }
    return _transmitir(respuesta, request);
  }

  Future<http.Response> _pedir(
    http.BaseRequest request,
    String clave,
    String usuario,
  ) async {
    final r = await _enRed(
      request,
      () async => http.Response.fromStream(await _red.send(request)),
    );
    _anotar(r.statusCode);
    // Si la cuenta cambió mientras tanto, no se guarda nada suyo.
    if (r.statusCode == 200 && _usuarioId() == usuario && !pausada) {
      try {
        await _copia.guardar(
          clave,
          jsonEncode({
            'guardado': _reloj().toIso8601String(),
            'tipo': r.headers['content-type'],
            'cuerpo': utf8.decode(r.bodyBytes),
          }),
        );
      } catch (e) {
        // Sin espacio o sin permiso: la lectura con señal sigue sirviendo.
        lecturasSinGuardar++;
        debugPrint('Copia sin conexión: no se pudo guardar ($e)');
      }
    }
    return r;
  }

  Future<http.StreamedResponse?> _leer(
    String clave,
    http.BaseRequest request,
  ) async {
    try {
      final texto = await _copia.leer(clave);
      if (texto == null) return null;
      final j = jsonDecode(texto) as Map<String, dynamic>;
      final guardado = DateTime.parse(j['guardado'] as String);
      final r = http.Response.bytes(
        utf8.encode(j['cuerpo'] as String),
        200,
        headers: {'content-type': j['tipo'] as String? ?? 'application/json'},
      );
      lecturasSinGuardar++;
      // Se anuncia la más vieja de las que hay en pantalla: decir la más nueva
      // haría pasar por fresco un dato de hace semanas.
      final antes = estado.value.datosDe;
      estado.value = EstadoConexion(
        sinSenal: true,
        datosDe: antes != null && antes.isBefore(guardado) ? antes : guardado,
      );
      return _transmitir(r, request);
    } catch (e) {
      debugPrint('Copia sin conexión: no se pudo leer (${e.runtimeType})');
      return null;
    }
  }

  /// Todo lo que lanza el transporte es la red, sea del tipo que sea (un
  /// `HandshakeException` no es `ClientException`): sale siempre como
  /// `ClientException` para que nadie lo confunda con un rechazo.
  Future<T> _enRed<T>(http.BaseRequest r, Future<T> Function() pedir) async {
    try {
      return await pedir();
    } on Exception catch (e, s) {
      _sinServidor();
      if (e is http.ClientException) rethrow;
      Error.throwWithStackTrace(
        http.ClientException('${e.runtimeType}', r.url),
        s,
      );
    }
  }

  /// Un 401 se responde con la copia: decir aquí que hay señal haría que la app
  /// releyera todo, recibiera otro 401 y no parara. Igual con el servidor caído.
  void _anotar(int status) {
    if (status < 502 && status != 401) estado.value = const EstadoConexion();
  }

  void _sinServidor() {
    if (!estado.value.sinSenal) {
      estado.value = const EstadoConexion(sinSenal: true);
    }
  }

  static http.StreamedResponse _transmitir(
    http.Response r,
    http.BaseRequest request,
  ) => http.StreamedResponse(
    Stream.value(r.bodyBytes),
    r.statusCode,
    contentLength: r.bodyBytes.length,
    request: request,
    headers: r.headers,
    reasonPhrase: r.reasonPhrase,
  );

  @override
  void close() => _red.close();
}

/// Clave de la copia de una lectura, o `null` si la petición no se guarda.
@visibleForTesting
String? claveDeCopia(http.BaseRequest request, String usuario) {
  if (request is! http.Request) return null;
  final ruta = request.url.pathSegments;
  final v1 = ruta.indexOf('v1');
  if (v1 < 1 || ruta[v1 - 1] != 'rest' || ruta.length <= v1 + 1) return null;
  final esFuncion = ruta[v1 + 1] == 'rpc';
  final seGuarda = esFuncion
      ? ruta.length > v1 + 2 && _funcionesConCopia.contains(ruta[v1 + 2])
      : request.method == 'GET' && _tablasConCopia.contains(ruta[v1 + 1]);
  if (!seGuarda) return null;
  var consulta = request.url.query;
  // "Próximas citas" pide desde este instante: con él en la clave, la copia
  // no se encontraría nunca. El repositorio descarta las que ya pasaron.
  if (request.url.queryParameters.containsKey('limit')) {
    consulta = consulta.replaceAll(
      RegExp(r'\d{4}-\d\d-\d\dT\d\d(:|%3A)\d\d[^&]*'),
      '',
    );
  }
  final partes = [
    usuario,
    request.method,
    request.url.path,
    consulta,
    request.headers['accept'] ?? request.headers['Accept'] ?? '',
    request.body,
  ];
  return sha256.convert(utf8.encode(partes.join('\n'))).toString();
}
