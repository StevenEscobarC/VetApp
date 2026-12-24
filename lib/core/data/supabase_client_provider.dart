import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

import 'cliente_con_copia.dart';
import 'copia_local.dart';

/// The ONLY place in the app allowed to touch `Supabase.instance.client`: the
/// client that owns the session (sign in, sign out, recovery, account
/// closing). Everything else reads and writes through [supabaseClientProvider].
final sesionClientProvider = Provider<SupabaseClient>((ref) {
  return Supabase.instance.client;
});

final copiaLocalProvider = Provider<CopiaLocal>((_) => CopiaLocal());

final clienteConCopiaProvider = Provider<ClienteConCopia>((ref) {
  final cliente = ClienteConCopia(
    http.Client(),
    ref.watch(copiaLocalProvider),
    usuarioId: () => ref.read(sesionClientProvider).auth.currentUser?.id,
  );
  ref.onDispose(cliente.close);
  return cliente;
});

/// Client for every data repository: same project and same session as
/// [sesionClientProvider], but its reads fall back to the copy on the phone
/// when there is no signal.
///
/// It is a second client because the SDK renews an expired token BEFORE the
/// request reaches the HTTP client: without signal, after an hour, every read
/// would fail without a chance to use the copy. [tokenDeDatos] avoids that.
final supabaseClientProvider = Provider<SupabaseClient>((ref) {
  final auth = ref.watch(sesionClientProvider).auth;
  final cliente = SupabaseClient(
    const String.fromEnvironment('SUPABASE_URL'),
    const String.fromEnvironment('SUPABASE_ANON_KEY'),
    httpClient: ref.watch(clienteConCopiaProvider),
    accessToken: () => tokenDeDatos(auth),
    authOptions: const AuthClientOptions(autoRefreshToken: false),
  );
  ref.onDispose(cliente.dispose);
  return cliente;
});

/// Token de la sesión. Si venció y no se puede renovar por falta de señal,
/// devuelve el vencido: la petición fallará en la red (o con 401) y ahí entra
/// la copia. Una sesión rechazada por el servidor sí es un error.
Future<String?> tokenDeDatos(GoTrueClient auth) async {
  final sesion = auth.currentSession;
  if (sesion == null || !sesion.isExpired) return sesion?.accessToken;
  try {
    final nueva = await auth.getSession().timeout(const Duration(seconds: 4));
    return nueva?.accessToken;
  } on TimeoutException {
    return sesion.accessToken;
  } on AuthRetryableFetchException {
    return sesion.accessToken;
  }
}
