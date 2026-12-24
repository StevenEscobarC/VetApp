import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../domain/registro_pendiente.dart';

/// Registros por subir, uno por clave y separados por cuenta: escribir uno
/// nunca puede dañar otro, y cerrar sesión no los borra.
class ColaLocal {
  ColaLocal(this._prefs, this.usuarioId);

  static const prefijo = 'por_subir_';
  static const prefijoSubidos = 'ya_subido_';

  final SharedPreferences _prefs;
  final String usuarioId;

  String get _mio => '$prefijo${usuarioId}_';

  String get _miosSubidos => '$prefijoSubidos${usuarioId}_';

  /// Del más antiguo al más reciente.
  List<RegistroPendiente> leer() => _leer(_mio);

  /// Los que el servidor ya tiene pero que la historia guardada en el celular
  /// quizá no: sin ellos, una consulta recién subida desaparecería al perder
  /// otra vez la señal.
  List<RegistroPendiente> subidos() => _leer(_miosSubidos);

  /// Uno ilegible no impide ver ni subir los demás.
  List<RegistroPendiente> _leer(String prefijo) {
    final lista = <RegistroPendiente>[];
    for (final clave in _prefs.getKeys()) {
      if (!clave.startsWith(prefijo)) continue;
      try {
        lista.add(
          RegistroPendiente.desdeJson(
            jsonDecode(_prefs.getString(clave)!) as Map<String, dynamic>,
          ),
        );
      } catch (e) {
        debugPrint('Registro por subir ilegible: ${e.runtimeType}');
      }
    }
    return lista..sort((a, b) => a.creado.compareTo(b.creado));
  }

  /// Lanza si el celular no pudo escribir: nunca se dice "guardado" sin que lo
  /// esté.
  Future<void> guardar(RegistroPendiente r) async {
    if (!await _prefs.setString('$_mio${r.id}', jsonEncode(r.aJson()))) {
      // El complemento ya lo dejó en memoria: no puede subirse algo que el
      // veterinario cree que no se guardó.
      await _prefs.remove('$_mio${r.id}');
      throw StateError('No se pudo escribir en el celular.');
    }
  }

  Future<void> quitar(String id) => _prefs.remove('$_mio$id');

  /// El servidor confirmó que lo tiene.
  Future<void> marcarSubido(RegistroPendiente r) async {
    await _prefs.setString('$_miosSubidos${r.id}', jsonEncode(r.aJson()));
    await quitar(r.id);
  }

  Future<void> olvidarSubido(String id) => _prefs.remove('$_miosSubidos$id');

  /// Al cerrar sesión: son datos clínicos que ya están en el servidor.
  static Future<void> borrarSubidos(SharedPreferences prefs) async {
    for (final c in prefs.getKeys().toList()) {
      if (c.startsWith(prefijoSubidos)) await prefs.remove(c);
    }
  }
}
