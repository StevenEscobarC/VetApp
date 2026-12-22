/// Error de autenticación con mensaje ya traducido al español para mostrar en UI.
/// La capa de datos ([SupabaseAuthRepository]) traduce las excepciones de Supabase
/// (`AuthException`) a este tipo, así la presentación nunca depende del SDK.
class AuthFailure implements Exception {
  const AuthFailure(this.message, {this.codigoReciente = false});

  final String message;

  /// El servidor no mandó otro correo porque acaba de mandar uno a esa cuenta.
  final bool codigoReciente;

  @override
  String toString() => message;
}
