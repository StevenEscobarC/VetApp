import 'package:flutter/material.dart';

import '../widgets/error_perfil.dart';

/// Arranque con sesión pero sin perfil (casi siempre, sin señal). Vive fuera
/// de los dos shells: sin perfil no se sabe si es veterinario o dueño, así que
/// no se muestra ninguna barra. Al cargar el perfil el router lleva a cada rol
/// a su inicio.
class SinPerfilScreen extends StatelessWidget {
  const SinPerfilScreen({super.key});

  @override
  Widget build(BuildContext context) =>
      const Scaffold(body: SafeArea(child: ErrorPerfil()));
}
