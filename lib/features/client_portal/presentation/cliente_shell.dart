import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// Barra inferior del dueño (D-01, UI-SPEC §1) sobre las 3 ramas de
/// `clienteShellRoute`: Veterinarias, Mis mascotas y Cuenta. A propósito no
/// reutiliza `AppShell`: aquel relee el plan y la revisión de Inicio de la
/// clínica, providers que una cuenta CLIENTE nunca debe disparar.
/// Re-tocar la pestaña activa devuelve su rama a la raíz.
class ClienteShell extends StatelessWidget {
  const ClienteShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: navigationShell,
    bottomNavigationBar: NavigationBar(
      selectedIndex: navigationShell.currentIndex,
      onDestinationSelected: (index) => navigationShell.goBranch(
        index,
        initialLocation: index == navigationShell.currentIndex,
      ),
      destinations: const [
        NavigationDestination(
          icon: Icon(Icons.storefront_outlined),
          selectedIcon: Icon(Icons.storefront),
          label: 'Veterinarias',
        ),
        NavigationDestination(
          icon: Icon(Icons.pets_outlined),
          selectedIcon: Icon(Icons.pets),
          label: 'Mis mascotas',
        ),
        NavigationDestination(
          icon: Icon(Icons.person_outline),
          selectedIcon: Icon(Icons.person),
          label: 'Cuenta',
        ),
      ],
    ),
  );
}
