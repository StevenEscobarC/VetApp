import 'copia_local_memoria.dart'
    if (dart.library.io) 'copia_local_archivos.dart';

/// Dónde quedan las lecturas guardadas para trabajar sin señal. Solo guarda
/// texto por clave: qué se guarda y cuándo se usa lo decide
/// `ClienteConCopia`.
abstract interface class CopiaLocal {
  /// En el celular, archivos privados de la app; en web, memoria (se pierde
  /// al recargar: la web no es para trabajo de campo).
  factory CopiaLocal() = CopiaLocalPlataforma;

  Future<String?> leer(String clave);
  Future<void> guardar(String clave, String valor);
  Future<void> borrarTodo();
}
