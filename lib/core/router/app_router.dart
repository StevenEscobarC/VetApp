import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/appointments/presentation/agenda_routes.dart';
import '../../features/auth/presentation/providers/auth_providers.dart';
import '../../features/auth/presentation/providers/cierre_cuenta_providers.dart';
import '../../features/auth/presentation/screens/cuenta_eliminada_screen.dart';
import '../../features/auth/presentation/screens/eliminar_cuenta_screen.dart';
import '../../features/auth/presentation/screens/login_screen.dart';
import '../../features/auth/presentation/screens/register_screen.dart';
import '../../features/auth/presentation/screens/reset_password_screen.dart';
import '../../features/billing/presentation/cobros_routes.dart';
import '../../features/billing/presentation/servicios_routes.dart';
import '../../features/client_portal/presentation/cliente_routes.dart';
import '../../features/clients/presentation/clientes_routes.dart';
import '../../features/appointments/presentation/screens/recordatorios_screen.dart';
import '../../features/home/presentation/app_shell.dart';
import '../../features/home/presentation/screens/inicio_screen.dart';
import '../../features/home/presentation/screens/mas_screen.dart';
import '../../features/home/presentation/screens/sin_perfil_screen.dart';
import '../../features/offline/presentation/screens/sin_conexion_screen.dart';
import '../../features/patients/presentation/pacientes_routes.dart';
import '../../features/plan/presentation/plan_routes.dart';
import '../../features/team/presentation/equipo_routes.dart';
import '../../features/team/presentation/screens/acceso_revocado_screen.dart';
import '../../features/inventory/presentation/inventario_routes.dart';
import '../../features/vaccination/presentation/vacunacion_routes.dart';
import '../../features/vaccination/presentation/protocolos_routes.dart';

const _publicPaths = {'/login', '/register', '/reset-password'};

/// Bridges [authProfileProvider] to [GoRouter.refreshListenable] so the
/// router re-evaluates `redirect:` the instant the session changes, not
/// just on the next navigation.
class _AuthRefreshNotifier extends ChangeNotifier {
  _AuthRefreshNotifier(Ref ref) {
    ref.listen(authProfileProvider, (previous, next) => notifyListeners());
    ref.listen(
      cierreCuentaProvider.select((c) => c.fase == FaseCierre.eliminada),
      (previous, next) => notifyListeners(),
    );
  }
}

/// The single auth gate for the whole app — no widget re-implements this
/// branching. Reads [authProfileProvider] and `state.matchedLocation`.
final routerProvider = Provider<GoRouter>((ref) {
  final refresh = _AuthRefreshNotifier(ref);

  final router = GoRouter(
    initialLocation: '/splash',
    refreshListenable: refresh,
    redirect: (context, state) {
      final auth = ref.read(authProfileProvider);
      final location = state.matchedLocation;

      // Cuenta eliminada: antes que el perfil, la clínica o el acceso
      // retirado, y también sin sesión.
      if (ref.read(cierreCuentaProvider).fase == FaseCierre.eliminada) {
        return location == '/cuenta-eliminada' ? null : '/cuenta-eliminada';
      }

      // Only network errors escape AuthProfileNotifier.build (see its doc):
      // the session is kept and /sin-perfil (no bar: the role is unknown) offers
      // 'Reintentar'. Checked before the loading branch because a retry
      // alternates loading/error. Once the profile loads, the redirect
      // re-routes normally (e.g. a cliente to /cliente). QA F6.
      if (auth.hasError && !auth.hasValue) {
        return location == '/sin-perfil' ? null : '/sin-perfil';
      }

      if (auth.isLoading && !auth.hasValue) {
        return location == '/splash' ? null : '/splash';
      }

      final profile = auth.value;
      if (profile == null) {
        return _publicPaths.contains(location) ? null : '/login';
      }

      // El dueño vive bajo el prefijo `/cliente/` y nunca se compara con un
      // `startsWith('/cliente')` pelado: dejaría entrar a `/clientes` del vet
      // (C1, T-09-36).
      final rutaDeCliente =
          location == '/cliente' || location.startsWith('/cliente/');
      if (!profile.esVeterinario) {
        return rutaDeCliente ? null : '/cliente';
      }

      if (!profile.activo) {
        return location == '/acceso-revocado' || location == '/eliminar-cuenta'
            ? null
            : '/acceso-revocado';
      }
      if (location == '/acceso-revocado') return '/inicio';

      const vetExitPaths = {
        '/splash',
        '/sin-perfil',
        '/login',
        '/register',
        '/reset-password',
        '/cuenta-eliminada',
      };
      if (vetExitPaths.contains(location)) return '/inicio';
      if (rutaDeCliente) return '/inicio';

      return null;
    },
    routes: [
      GoRoute(
        path: '/splash',
        builder: (_, _) =>
            const Scaffold(body: Center(child: CircularProgressIndicator())),
      ),
      GoRoute(path: '/sin-perfil', builder: (_, _) => const SinPerfilScreen()),
      GoRoute(path: '/login', builder: (_, _) => const LoginScreen()),
      GoRoute(path: '/register', builder: (_, _) => const RegisterScreen()),
      GoRoute(
        path: '/reset-password',
        builder: (_, _) => const ResetPasswordScreen(),
      ),
      vincularRoute,
      ...clienteRutasPantallaCompleta,
      clienteShellRoute,
      GoRoute(
        path: '/acceso-revocado',
        builder: (_, _) => const AccesoRevocadoScreen(),
      ),
      GoRoute(
        path: '/eliminar-cuenta',
        builder: (_, _) => const EliminarCuentaScreen(),
      ),
      GoRoute(
        path: '/cuenta-eliminada',
        builder: (_, _) => const CuentaEliminadaScreen(),
      ),
      ...vacunacionRoutes,
      ...inventarioRoutes,
      ...cobrosRoutes,
      ...serviciosRoutes,
      citaNuevaRaizRoute,
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) =>
            AppShell(navigationShell: navigationShell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(path: '/inicio', builder: (_, _) => const InicioScreen()),
            ],
          ),
          StatefulShellBranch(routes: [pacientesRoute]),
          StatefulShellBranch(routes: [agendaRoute]),
          StatefulShellBranch(routes: [clientesRoute]),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/mas',
                builder: (_, _) => const MasScreen(),
                routes: [
                  GoRoute(
                    path: 'recordatorios',
                    builder: (_, _) => const RecordatoriosScreen(),
                  ),
                  GoRoute(
                    path: 'sin-conexion',
                    builder: (_, _) => const SinConexionScreen(),
                  ),
                  ...masTeamRoutes,
                  ...masProtocolosRoutes,
                  ...masPlanRoutes,
                ],
              ),
            ],
          ),
        ],
      ),
    ],
  );

  ref.onDispose(() {
    router.dispose();
    refresh.dispose();
  });

  return router;
});
