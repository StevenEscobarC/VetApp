import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/data/supabase_client_provider.dart';
import '../../data/repositories/supabase_auth_repository.dart';
import '../../domain/auth_failure.dart';

final authRepositoryProvider = Provider<SupabaseAuthRepository>((ref) {
  return SupabaseAuthRepository(ref.watch(supabaseClientProvider));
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
    final alReanudar = _AlReanudar(ref.invalidateSelf);
    WidgetsBinding.instance.addObserver(alReanudar);
    ref.onDispose(alReanudar.quitar);

    if (repo.currentSession == null) return null;
    try {
      return await repo.profileForCurrentUser();
    } on AuthFailure {
      await repo.signOut();
      return null;
    }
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

/// Relee el perfil al volver a la app. No es un [AppLifecycleListener]: Inicio
/// invalida este provider en su propio `onResume`, lo que desecha la escucha
/// en medio del reparto del evento; el binding igual la llama (itera una
/// copia) y un [AppLifecycleListener] desechado falla (assert en debug, `Ref`
/// muerto en release). Esta escucha, ya quitada, simplemente se ignora.
class _AlReanudar with WidgetsBindingObserver {
  _AlReanudar(this._alReanudar);

  final VoidCallback _alReanudar;
  bool _activa = true;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_activa && state == AppLifecycleState.resumed) _alReanudar();
  }

  void quitar() {
    _activa = false;
    WidgetsBinding.instance.removeObserver(this);
  }
}
