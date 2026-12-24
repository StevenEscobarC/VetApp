import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/data/al_reanudar.dart';
import '../../../../core/data/supabase_client_provider.dart';
import '../../data/repositories/supabase_auth_repository.dart';
import '../../domain/auth_failure.dart';
import '../../domain/cierre_cuenta.dart';
import 'cierre_cuenta_providers.dart';

final authRepositoryProvider = Provider<SupabaseAuthRepository>((ref) {
  return SupabaseAuthRepository(
    ref.watch(sesionClientProvider),
    datos: ref.watch(supabaseClientProvider),
  );
});

/// Single long-lived subscription to gotrue's `onAuthStateChange`
/// (backed by a ReplaySubject: every new subscription replays every past
/// event). Do NOT subscribe to `authRepositoryProvider.authStateChanges`
/// anywhere else — [AuthProfileNotifier] is the only listener.
final authStateChangesProvider = StreamProvider<AuthState>((ref) {
  return ref.watch(authRepositoryProvider).authStateChanges;
});

/// Single source of truth for "who is logged in" — no widget keeps its own
/// local session state. Watched by both `routerProvider`'s redirect and
/// every data screen (starting with `InicioScreen`).
///
/// Only an [AuthFailure] (a real profile/session problem) signs the user out.
/// Network errors escape `build` on purpose: Riverpod keeps the previous
/// profile (AsyncError with previous value) and the session survives a pull
/// or a resume without signal (QA F6). The router and Inicio rely on this
/// invariant: an error without a value can only be a network error.
class AuthProfileNotifier extends AsyncNotifier<AuthProfile?> {
  @override
  Future<AuthProfile?> build() async {
    final repo = ref.watch(authRepositoryProvider);

    ref.listen<AsyncValue<AuthState>>(authStateChangesProvider, (
      previous,
      next,
    ) {
      final event = next.value?.event;
      if (event == AuthChangeEvent.signedIn ||
          event == AuthChangeEvent.signedOut ||
          event == AuthChangeEvent.userUpdated ||
          event == AuthChangeEvent.tokenRefreshed) {
        ref.invalidateSelf();
      }
    });

    // Un veterinario retirado conserva su JWT: al volver a la app se relee el
    // perfil para que el router lo mande a /acceso-revocado (T6).
    // [AlReanudar] y no AppLifecycleListener: Inicio invalida este provider
    // en su propio regreso a primer plano (08-17).
    AlReanudar.enRef(ref, ref.invalidateSelf);

    if (repo.currentSession == null) return null;
    // La sesión que abre el código de recuperación solo sirve para poner la
    // contraseña nueva: nunca cuenta como sesión iniciada (el router no se
    // mueve de /reset-password). Si no hay un cambio en curso es que la app se
    // cerró a medias, y se descarta.
    if (repo.codigoVerificado) {
      if (!repo.recuperando) await repo.cancelarRecuperacion();
      return null;
    }

    // Eliminar la cuenta vuelve a iniciar sesión, y eso relee el perfil justo
    // mientras se borra. Durante el envío se conserva el que ya había; el
    // resultado lo decide [CierreCuenta].
    final cierre = ref.read(cierreCuentaProvider.notifier);
    final anterior = state.value;
    bool enCierre() =>
        cierre.eliminada || (cierre.enviando && anterior != null);
    AuthProfile? durante() => cierre.eliminada ? null : anterior;
    if (enCierre()) return durante();

    final usuarioId = repo.currentSession!.user.id;
    var accesoPendiente = true;
    try {
      final perfil = await repo.profileForCurrentUser();
      if (enCierre()) return durante();
      if (!perfil.cerrada) return perfil;
    } on AuthFailure catch (error) {
      if (enCierre()) return durante();
      if (!error.sinPerfil || !cierre.sinConfirmar(usuarioId)) {
        await repo.signOut();
        return null;
      }
      accesoPendiente = false;
    }
    // Antes que cualquier otra pantalla: sin perfil, el router solo puede
    // mostrar el aviso de cuenta eliminada.
    await cierre.terminar(ResultadoCierre(accesoPendiente: accesoPendiente));
    return null;
  }

  Future<void> refrescar() async => ref.invalidateSelf();

  Future<void> signOut() async {
    await ref.read(authRepositoryProvider).signOut();
    if (!ref.mounted) return;
    state = const AsyncData(null);
  }
}

final authProfileProvider =
    AsyncNotifierProvider<AuthProfileNotifier, AuthProfile?>(
      AuthProfileNotifier.new,
    );
