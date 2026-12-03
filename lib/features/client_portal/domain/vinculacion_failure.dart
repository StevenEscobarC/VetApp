/// Clase de fallo al vincular por código. `limite` es el bloqueo de una hora
/// tras 5 intentos; el servidor nunca distingue un código vencido, usado o
/// inexistente (T-09-02), así que todo eso es `invalido`.
enum TipoVinculacion { invalido, limite, sinConexion, otro }

/// Error de vinculación con el texto de UI-SPEC §7.2 ya listo. El servidor
/// responde `{ok: false, motivo}` en vez de lanzar (D-10); el repositorio lo
/// convierte en este tipo, así la UI solo atrapa una excepción.
class VinculacionFailure implements Exception {
  const VinculacionFailure(this.message, {required this.tipo});

  final String message;
  final TipoVinculacion tipo;

  @override
  String toString() => message;
}
