/// Error del portal del cliente (Mis mascotas, solicitudes) con un mensaje
/// en español listo para la UI. La capa de datos traduce Supabase y la red a
/// este tipo; el texto crudo del servidor nunca llega a la pantalla
/// (T-09-16). [sinConexion] distingue la falta de señal de un fallo del
/// servidor.
class PortalFailure implements Exception {
  const PortalFailure(this.message, {this.sinConexion = false});

  final String message;
  final bool sinConexion;

  @override
  String toString() => message;
}
