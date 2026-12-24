import 'dart:async';

import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

/// `true` si [e] significa que la petición no llegó o no volvió: sin señal,
/// servidor inalcanzable o espera agotada. Un rechazo del servidor no cuenta.
///
/// `http.ClientException` se reconoce por tipo, así que cubre sus subclases
/// privadas (`_ClientSocketException` de `IOClient`, el caso típico) y
/// sobrevive a `--obfuscate`. Sin importar la librería de IO (el target web
/// debe compilar), un `SocketException` suelto se reconoce por su nombre. Igual
/// los de TLS: un wifi con portal de acceso, el reloj mal puesto o un corte
/// durante el saludo seguro no dicen nada de la cuenta ni del registro.
bool esErrorDeRed(Object e) {
  if (e is TimeoutException || e is http.ClientException) return true;
  return RegExp(
    'SocketException|HandshakeException|TlsException|CertificateException',
  ).hasMatch(e.runtimeType.toString());
}

/// `true` si el servidor leyó la petición y no la aceptó: un error de SQL de
/// datos, permisos o plan. Lo demás (servidor caído, sesión vencida, espera
/// agotada en la base) es pasajero: no se sabe si se guardó y vale reintentar.
bool esRechazoDelServidor(PostgrestException e) =>
    RegExp(r'^(22|23|42|P0|LP)[0-9A-Z]{3}$').hasMatch(e.code ?? '');
