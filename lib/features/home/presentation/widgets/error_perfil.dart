import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/buttons/app_button.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../../../inventory/data/repositories/supabase_inventario_repository.dart'
    show esErrorDeRed;
import '../../data/supabase_inicio_repository.dart'
    show kMensajeSinConexionLectura;
import 'inicio_colores.dart';

/// Mensaje y 'Reintentar' cuando el perfil no se pudo leer (QA F6). Lo usan
/// SinPerfilScreen (arranque) e Inicio.
class ErrorPerfil extends ConsumerWidget {
  const ErrorPerfil({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final perfil = ref.watch(authProfileProvider);
    final error = perfil.error;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Semantics(
              liveRegion: true,
              child: Text(
                error != null && esErrorDeRed(error)
                    ? kMensajeSinConexionLectura
                    : 'No pudimos cargar tu perfil.',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                  color: InicioColores.secundario(context),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            AppButton(
              label: 'Reintentar',
              variant: AppButtonVariant.text,
              expand: false,
              // Riverpod reintenta solo cerca de un minuto con isLoading en true:
              // sin este filtro el botón no se ve en todo ese tiempo.
              isLoading: perfil.isLoading && !perfil.retrying,
              onPressed: () => ref.invalidate(authProfileProvider),
            ),
          ],
        ),
      ),
    );
  }
}
