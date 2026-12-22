import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/status/app_bloque_error.dart';
import '../../domain/cita_failure.dart';
import '../../domain/entities/cita.dart';
import '../providers/citas_providers.dart';

const textoCitaYaNoExiste = 'Esta cita ya no existe.';

/// `true` si [error] dice que la cita se borró: ahí ya no sirve mostrar la
/// última que se leyó.
bool citaYaNoExiste(Object? error) =>
    error is CitaFailure && error.message == textoCitaYaNoExiste;

/// Contenido de una cita ya cargada. Si su última relectura ([citaProvider]
/// se relee al volver a la app) falló, avisa arriba sin quitar lo que se ve.
class CitaConAviso extends StatelessWidget {
  const CitaConAviso({
    super.key,
    required this.lectura,
    required this.onReintentar,
    required this.child,
  });

  final AsyncValue<Cita> lectura;
  final VoidCallback onReintentar;
  final Widget child;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      if (lectura.hasError)
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.md,
            AppSpacing.md,
            0,
          ),
          child: AppBloqueError(
            mensaje: 'No pudimos cargar la cita. Intenta de nuevo.',
            offline: false,
            cargando: lectura.isLoading,
            onReintentar: onReintentar,
          ),
        ),
      Expanded(child: child),
    ],
  );
}
