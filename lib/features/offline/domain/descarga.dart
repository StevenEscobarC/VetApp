import 'package:flutter/foundation.dart';

/// Cómo va la descarga de la clínica a este celular.
class EstadoDescarga {
  const EstadoDescarga({
    this.enCurso = false,
    this.hechos = 0,
    this.total = 0,
    this.ultima,
    this.aviso,
  });

  final bool enCurso;
  final int hechos;
  final int total;

  /// Última descarga completa; `null` si nunca se hizo o se cerró sesión.
  final DateTime? ultima;

  /// Por qué la última quedó incompleta.
  final String? aviso;
}

/// Corre [tareas] de a [aLaVez] y avisa tras cada una. Para sin empezar otras
/// cuando [seguir] da `false`. Devuelve cuántas fallaron.
Future<int> correrTareas(
  List<Future<Object?> Function()> tareas, {
  required bool Function() seguir,
  required void Function() alTerminarUna,
  int aLaVez = 6,
}) async {
  final cola = tareas.iterator;
  var fallidas = 0;
  Future<void> obrero() async {
    while (seguir() && cola.moveNext()) {
      try {
        await cola.current();
      } catch (e) {
        fallidas++;
        debugPrint('Descarga: ${e.runtimeType}');
      }
      alTerminarUna();
    }
  }

  await Future.wait([for (var i = 0; i < aLaVez; i++) obrero()]);
  return fallidas;
}
