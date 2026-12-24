import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import 'copia_local.dart';

/// Un archivo por lectura en la carpeta privada de la app.
class CopiaLocalPlataforma implements CopiaLocal {
  CopiaLocalPlataforma({@visibleForTesting Directory? carpeta})
    : _raiz = carpeta;

  static const _vigencia = Duration(days: 30);

  final Directory? _raiz;
  Future<Directory>? _abierta;
  final _enCurso = <Future<void>>{};
  int _escrituras = 0;

  /// Sube con cada [borrarTodo]: lo que se estaba guardando de antes no se
  /// escribe.
  int _generacion = 0;

  Future<Directory> _carpeta() => _abierta ??= _recordar(_abrir());

  /// Si no se pudo abrir, el siguiente uso lo intenta de nuevo.
  Future<Directory> _recordar(Future<Directory> apertura) {
    late final Future<Directory> f;
    f = apertura.onError((e, s) {
      if (identical(_abierta, f)) _abierta = null;
      Error.throwWithStackTrace(e!, s);
    });
    return f;
  }

  /// Quita lo que nadie ha vuelto a leer con señal en 30 días.
  Future<Directory> _abrir() async {
    final raiz = _raiz ?? await getApplicationSupportDirectory();
    final dir = Directory('${raiz.path}/copia');
    await dir.create(recursive: true);
    final limite = DateTime.now().subtract(_vigencia);
    await for (final e in dir.list()) {
      try {
        if ((await e.stat()).modified.isBefore(limite)) await e.delete();
      } on FileSystemException {
        // Otro intento lo quitará; no impide trabajar.
      }
    }
    return dir;
  }

  @override
  Future<String?> leer(String clave) async {
    final f = File('${(await _carpeta()).path}/$clave');
    try {
      return await f.readAsString();
    } on FileSystemException {
      return null;
    }
  }

  @override
  Future<void> guardar(String clave, String valor) {
    final f = _guardar(clave, valor, _generacion);
    _enCurso.add(f);
    return f.whenComplete(() => _enCurso.remove(f));
  }

  /// Escribe aparte y renombra: un corte a medias nunca deja una copia rota.
  Future<void> _guardar(String clave, String valor, int generacion) async {
    final ruta = '${(await _carpeta()).path}/$clave';
    if (generacion != _generacion) return;
    final parcial = File('$ruta.${_escrituras++}.tmp');
    await parcial.writeAsString(valor, flush: true);
    if (generacion != _generacion) {
      await parcial.delete();
      return;
    }
    await parcial.rename(ruta);
  }

  /// Espera lo que se esté escribiendo: un archivo que apareciera durante el
  /// borrado lo haría fallar y dejaría datos clínicos en el celular.
  @override
  Future<void> borrarTodo() async {
    _generacion++;
    final antes = _enCurso.toList();
    final anterior = _carpeta();
    await (_abierta = _recordar(() async {
      final dir = await anterior;
      for (final f in antes) {
        try {
          await f;
        } catch (_) {
          // Ya se avisó a quien guardaba.
        }
      }
      if (await dir.exists()) await dir.delete(recursive: true);
      return _abrir();
    }()));
  }
}
