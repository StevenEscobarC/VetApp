import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/data/error_de_red.dart';
import '../../../team/domain/codigo_invitacion.dart';
import '../../domain/auth_failure.dart';

class AuthProfile {
  const AuthProfile({
    required this.id,
    required this.nombre,
    required this.email,
    required this.rol,
    required this.telefono,
    this.clinicaId,
    this.clinicaNombre,
    this.rolClinica,
    this.activo = true,
    this.matricula,
    this.cerrada = false,
  });

  final String? rolClinica;
  final bool activo;
  final String? matricula;

  /// La cuenta fue eliminada, pero su acceso aún no se ha quitado.
  final bool cerrada;

  /// Administrador activo de la clínica; la UI lo usa solo como comodidad,
  /// la autoridad real la imponen las RPC y RLS.
  bool get esAdmin => rolClinica == 'admin' && activo;

  final String id;
  final String nombre;
  final String email;
  final String rol;
  final String telefono;
  final String? clinicaId;
  final String? clinicaNombre;

  bool get esVeterinario => rol == 'VETERINARIO';
}

class SupabaseAuthRepository {
  /// [datos] lee el perfil con respaldo en el celular (sin señal la app abre
  /// igual); sin él se usa el mismo cliente de la sesión.
  SupabaseAuthRepository(this._client, {SupabaseClient? datos})
    : _datos = datos ?? _client;

  final SupabaseClient _client;
  final SupabaseClient _datos;

  Stream<AuthState> get authStateChanges => _client.auth.onAuthStateChange;

  Session? get currentSession => _client.auth.currentSession;

  Future<AuthProfile> signIn({
    required String email,
    required String password,
  }) async {
    try {
      final response = await _client.auth.signInWithPassword(
        email: email.trim(),
        password: password,
      );
      return _profileFor(response.user!.id);
    } on AuthException catch (error) {
      throw AuthFailure(_messageFor(error));
    } catch (_) {
      throw const AuthFailure(
        'No fue posible iniciar sesión. Intenta de nuevo.',
      );
    }
  }

  Future<void> signUp({
    required String email,
    required String password,
    required String nombre,
    required String telefono,
    required String rol,
    String? clinicaNombre,
    String? ciudad,
    String? direccion,
    String? clinicaTelefono,
    String? codigoInvitacion,
  }) async {
    final data = datosRegistro(
      nombre: nombre,
      telefono: telefono,
      rol: rol,
      clinicaNombre: clinicaNombre,
      ciudad: ciudad,
      direccion: direccion,
      clinicaTelefono: clinicaTelefono,
      codigoInvitacion: codigoInvitacion,
    );
    try {
      await _client.auth.signUp(
        email: email.trim(),
        password: password,
        data: data,
      );
    } on AuthException catch (error) {
      throw AuthFailure(
        mensajeErrorAuth(
          error,
          conCodigo: data.containsKey('codigo_invitacion'),
        ),
      );
    } catch (_) {
      throw const AuthFailure(
        'No fue posible crear la cuenta. Intenta de nuevo.',
      );
    }
  }

  Future<void> resetPassword(String email) async {
    try {
      await _client.auth.resetPasswordForEmail(email.trim());
    } on AuthException catch (error) {
      throw AuthFailure(
        _messageFor(error),
        codigoReciente: _segundosDeEspera(error) != null,
      );
    } catch (_) {
      throw const AuthFailure(
        'No fue posible enviar el correo de recuperación.',
      );
    }
  }

  bool _recuperando = false;

  /// Hay un cambio de contraseña con código en curso en esta ejecución.
  bool get recuperando => _recuperando;

  /// La sesión actual la abrió un código de recuperación y no una contraseña.
  /// Lo dice el propio token (`amr`), así que sigue siendo cierto si la app se
  /// cierra a medias y restaura la sesión guardada. Un token ilegible cuenta
  /// como sesión normal: esto se consulta en cada arranque y no puede dejar a
  /// nadie por fuera.
  bool get codigoVerificado {
    try {
      return _client.auth.mfa
          .getAuthenticatorAssuranceLevel()
          .currentAuthenticationMethods
          .any(
            (m) => m.method == AMRMethod.otp || m.method == AMRMethod.recovery,
          );
    } catch (_) {
      return false;
    }
  }

  /// Verifica el [codigo] del correo y pone la contraseña nueva. El código
  /// sirve una sola vez: si falla el cambio (clave débil, repetida, sin red),
  /// [codigoVerificado] queda en true y el siguiente intento reutiliza la
  /// sesión. Al terminar bien no queda sesión: hay que llamar [signIn].
  Future<void> cambiarContrasenaConCodigo({
    required String email,
    required String codigo,
    required String password,
  }) async {
    _recuperando = true;
    try {
      if (!codigoVerificado) {
        await _client.auth.verifyOTP(
          email: email.trim(),
          token: codigo,
          type: OtpType.recovery,
        );
        // Abandonó mientras se verificaba: la sesión recién creada sobra.
        if (!_recuperando) {
          await cancelarRecuperacion();
          throw const AuthFailure('Cancelaste el cambio de contraseña.');
        }
      }
      await _client.auth.updateUser(UserAttributes(password: password));
      await cancelarRecuperacion();
    } on AuthFailure {
      rethrow;
    } on AuthException catch (error) {
      // 401/403: el código no vale o la sesión que abrió ya no existe.
      if (error is AuthSessionMissingException ||
          error.statusCode == '401' ||
          error.statusCode == '403') {
        await cancelarRecuperacion();
      }
      if (!codigoVerificado) _recuperando = false;
      throw AuthFailure(_messageFor(error));
    } catch (_) {
      if (!codigoVerificado) _recuperando = false;
      throw const AuthFailure(
        'No fue posible cambiar la contraseña. Intenta de nuevo.',
      );
    }
  }

  /// Cierra la sesión abierta por el código, si la hay; una sesión iniciada
  /// con contraseña no se toca. No falla sin red: gotrue borra la sesión local
  /// antes de avisar al servidor.
  Future<void> cancelarRecuperacion() async {
    _recuperando = false;
    if (!codigoVerificado) return;
    try {
      await signOut();
    } catch (_) {}
  }

  Future<AuthProfile> profileForCurrentUser() async {
    final user = _client.auth.currentUser;
    if (user == null) {
      throw const AuthFailure('No hay una sesión activa.');
    }
    return _profileFor(user.id);
  }

  Future<AuthProfile> _profileFor(String userId) async {
    try {
      // `*` y no una lista: la app puede llegar antes que la migración que
      // agrega `cerrada_at`, y pedir una columna que no existe es un error.
      final data = await _datos
          .from('perfiles')
          .select('*, clinicas(nombre)')
          .eq('id', userId)
          .single();
      final clinic = data['clinicas'] as Map<String, dynamic>?;
      return AuthProfile(
        id: data['id'] as String,
        nombre: data['nombre'] as String? ?? '',
        email: _client.auth.currentUser?.email ?? '',
        rol: data['rol'] as String,
        telefono: data['telefono'] as String? ?? '',
        clinicaId: data['clinica_id'] as String?,
        clinicaNombre: clinic?['nombre'] as String?,
        rolClinica: data['rol_clinica'] as String?,
        activo: data['activo'] as bool? ?? true,
        matricula: data['matricula'] as String?,
        cerrada: data['cerrada_at'] != null,
      );
    } catch (error, stack) {
      Error.throwWithStackTrace(errorAlLeerPerfil(error), stack);
    }
  }

  Future<void> signOut() => _client.auth.signOut();

  String _messageFor(AuthException error) => mensajeErrorAuth(error);
}

/// Traduce un fallo al leer `perfiles`. Un error de red (sin señal, timeout)
/// pasa intacto: no dice nada del perfil, y convertirlo en [AuthFailure]
/// hacía que [AuthProfileNotifier] cerrara la sesión al deslizar o reanudar
/// sin conexión (QA F6), y ahora además borraría lo guardado para trabajar
/// así. Lo mismo un servidor caído o una sesión por renovar. Cualquier otra
/// cosa (sin fila, sin permiso, forma inesperada) sí es un problema real del
/// perfil.
Object errorAlLeerPerfil(Object error) {
  if (esErrorDeRed(error)) return error;
  if (error is PostgrestException &&
      error.code != 'PGRST116' &&
      !esRechazoDelServidor(error)) {
    return error;
  }
  return AuthFailure(
    'No encontramos tu perfil. Intenta de nuevo.',
    sinPerfil: error is PostgrestException && error.code == 'PGRST116',
  );
}

/// Arma la metadata de `auth.signUp`. Con código de invitación (solo
/// VETERINARIO) viaja únicamente `codigo_invitacion`; nunca se envían
/// `clinica_id`, `rol_clinica`, `activo` ni `matricula` (el servidor los
/// decide).
Map<String, dynamic> datosRegistro({
  required String nombre,
  required String telefono,
  required String rol,
  String? clinicaNombre,
  String? ciudad,
  String? direccion,
  String? clinicaTelefono,
  String? codigoInvitacion,
}) {
  final codigo = rol == 'VETERINARIO' && codigoInvitacion != null
      ? normalizarCodigoInvitacion(codigoInvitacion)
      : '';
  return {
    'nombre': nombre.trim(),
    'telefono': telefono.trim(),
    'rol': rol,
    if (codigo.isNotEmpty) 'codigo_invitacion': codigo,
    if (codigo.isEmpty) ...{
      if (clinicaNombre != null) 'clinica_nombre': clinicaNombre.trim(),
      if (ciudad != null) 'clinica_ciudad': ciudad.trim(),
      if (direccion != null) 'clinica_direccion': direccion.trim(),
      if (clinicaTelefono != null) 'clinica_telefono': clinicaTelefono.trim(),
    },
  };
}

/// Segundos que pide esperar el servidor cuando acaba de mandar un correo a
/// esa cuenta; null si el error es otro.
String? _segundosDeEspera(AuthException error) => RegExp(
  r'only request this after (\d+) second',
).firstMatch(error.message)?.group(1);

/// Traduce errores de Supabase Auth a mensajes en español. Con [conCodigo] el
/// 500 genérico del trigger de signup se interpreta como código inválido (el
/// mensaje SQL real no llega al cliente).
String mensajeErrorAuth(AuthException error, {bool conCodigo = false}) {
  final message = error.message.toLowerCase();
  if (conCodigo && message.contains('database error saving new user')) {
    return 'Ese código no es válido o ya venció. Pídele al administrador uno nuevo.';
  }
  // Sin respuesta del servidor (sin red) o 5xx: el texto es de la excepción o
  // del servidor y no debe caer en las búsquedas por palabra de abajo.
  if (error is AuthRetryableFetchException) {
    return error.statusCode == null
        ? 'Sin conexión. Inténtalo de nuevo cuando tengas señal.'
        : _errorGenerico;
  }
  final segundos = _segundosDeEspera(error);
  if (segundos != null) {
    return 'Espera $segundos segundos antes de pedir otro correo.';
  }
  if (error is AuthSessionMissingException) return _verificacionVencida;
  if (error is AuthWeakPasswordException) {
    if (error.reasons.contains('pwned')) {
      return 'Esa contraseña es fácil de adivinar. Elige otra.';
    }
    if (error.reasons.contains('characters')) {
      return 'Combina mayúsculas, minúsculas, números y símbolos en la contraseña.';
    }
  }
  switch (error.code) {
    case 'otp_expired':
      return 'El código no es válido o ya venció. Revísalo o pide otro.';
    case 'over_request_rate_limit':
      return 'Demasiados intentos. Espera unos minutos e inténtalo de nuevo.';
    case 'same_password':
      return 'Elige una contraseña distinta de la anterior.';
    case 'session_not_found' || 'session_expired' || 'bad_jwt':
      return _verificacionVencida;
    case 'email_address_not_authorized':
      return _errorGenerico;
  }
  if (message.contains('invalid login credentials')) {
    return 'Correo o contraseña incorrectos.';
  }
  if (message.contains('already registered') ||
      message.contains('already exists')) {
    return 'Ya existe una cuenta con este correo.';
  }
  if (message.contains('email not confirmed')) {
    return 'Confirma tu correo electrónico antes de iniciar sesión.';
  }
  // Dev note: if this fires often during local testing, disable "Confirm
  // email" in Supabase (Authentication > Providers > Email) to stop the
  // rate-limited confirmation emails entirely.
  if (message.contains('rate limit')) {
    return 'Se alcanzó el límite de correos por ahora. Intenta de nuevo en unos minutos.';
  }
  if (message.contains('longer than 72')) {
    return 'La contraseña puede tener máximo 72 caracteres.';
  }
  if (message.contains('password')) {
    return 'La contraseña debe tener al menos 8 caracteres.';
  }
  if (message.contains('email')) return 'Ingresa un correo válido.';
  return _errorGenerico;
}

const _errorGenerico =
    'No fue posible completar la solicitud. Intenta de nuevo.';
const _verificacionVencida = 'La verificación venció. Pide un código nuevo.';
