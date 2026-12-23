import 'package:go_router/go_router.dart';

import '../../auth/presentation/screens/eliminar_cuenta_screen.dart';
import '../../directory/presentation/screens/autores_bloqueados_screen.dart';
import '../../directory/presentation/screens/clinica_detalle_screen.dart';
import '../../directory/presentation/screens/directorio_screen.dart';
import '../../directory/presentation/screens/resenas_screen.dart';
import '../../directory/presentation/screens/solicitud_cita_screen.dart';
import '../../vaccination/presentation/screens/carne_screen.dart';
import 'cliente_shell.dart';
import 'screens/cuenta_screen.dart';
import 'screens/mis_mascotas_screen.dart';
import 'screens/vincular_screen.dart';

/// Shell del dueño (D-01): composition root de la app CLIENTE, por eso puede
/// importar pantallas del directorio y de vacunación.
///
/// `/cliente` es la raíz del directorio y `/cliente/mascotas` y
/// `/cliente/cuenta` son ramas hermanas con el mismo prefijo: go_router
/// 17.3.0 descarta una ruta padre cuando ninguna subruta casa con el resto
/// de la ubicación (match.dart:278-282), así que `/cliente/mascotas` no cae
/// dentro de la rama del directorio. Las subpantallas (detalle, reseñas,
/// solicitud y carné) no viven aquí sino en [clienteRutasPantallaCompleta],
/// para que tapen la barra inferior.
final StatefulShellRoute clienteShellRoute = StatefulShellRoute.indexedStack(
  builder: (_, _, navigationShell) =>
      ClienteShell(navigationShell: navigationShell),
  branches: [
    StatefulShellBranch(
      routes: [
        GoRoute(path: '/cliente', builder: (_, _) => const DirectorioScreen()),
      ],
    ),
    StatefulShellBranch(
      routes: [
        GoRoute(
          path: '/cliente/mascotas',
          builder: (_, _) => const MisMascotasScreen(),
        ),
      ],
    ),
    StatefulShellBranch(
      routes: [
        GoRoute(
          path: '/cliente/cuenta',
          builder: (_, _) => const CuentaScreen(),
        ),
      ],
    ),
  ],
);

/// Vincular con el veterinario (D-10): pantalla completa fuera del shell.
/// Solo se empuja desde páginas de rama (Mis mascotas, Cuenta) y regresa con
/// `go('/cliente/mascotas')`: empujar una ruta de rama desde una ruta de
/// primer nivel duplicaría la página del shell en el Navigator raíz
/// (vacunacion_routes.dart, G5).
final GoRoute vincularRoute = GoRoute(
  path: '/cliente/vincular',
  builder: (_, _) => const VincularScreen(),
);

/// Subpantallas del dueño a pantalla completa: tapan la barra inferior
/// (UI-SPEC §1, brand W-01), así la solicitud nunca muestra la barra bajo el
/// teclado. Son de primer nivel como [vincularRoute] y `vacunacionRoutes`, y
/// el router debe listarlas antes de [clienteShellRoute] porque go_router
/// toma la primera ruta de primer nivel que casa. Al hacer `pop` vuelven a
/// la pestaña que las empujó. El carné del dueño siempre es de solo lectura
/// (T-09-37).
final List<GoRoute> clienteRutasPantallaCompleta = [
  GoRoute(
    path: '/cliente/clinica/:id',
    builder: (_, state) =>
        ClinicaDetalleScreen(clinicaId: state.pathParameters['id']!),
    routes: [
      GoRoute(
        path: 'resenas',
        builder: (_, state) =>
            ResenasScreen(clinicaId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: 'solicitar',
        builder: (_, state) =>
            SolicitudCitaScreen(clinicaId: state.pathParameters['id']!),
      ),
    ],
  ),
  GoRoute(
    path: '/cliente/mascotas/:id/carne',
    builder: (_, state) =>
        CarneScreen(mascotaId: state.pathParameters['id']!, soloLectura: true),
  ),
  GoRoute(
    path: '/cliente/bloqueados',
    builder: (_, _) => const AutoresBloqueadosScreen(),
  ),
  GoRoute(
    path: '/cliente/cuenta/eliminar',
    builder: (_, _) => const EliminarCuentaScreen(),
  ),
];
