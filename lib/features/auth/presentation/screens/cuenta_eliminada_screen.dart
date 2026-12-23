import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/config/soporte_config.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/utils/lanzador_externo.dart';
import '../../../../core/utils/whatsapp_soporte.dart';
import '../../../../core/widgets/buttons/app_button.dart';
import '../../../plan/presentation/providers/plan_providers.dart'
    show soporteWhatsappProvider;
import '../providers/cierre_cuenta_providers.dart';
import 'auth_scaffold.dart';

/// Aviso final, ya sin sesión. También es lo primero que ve quien entra con
/// una cuenta que el servidor ya cerró. El router no deja ver nada más
/// mientras [FaseCierre.eliminada] siga activa.
class CuentaEliminadaScreen extends ConsumerWidget {
  const CuentaEliminadaScreen({super.key});

  Future<void> _escribir(
    BuildContext context,
    WidgetRef ref,
    String numero,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final lanzador = ref.read(lanzadorExternoProvider);
    final uri = enlaceSoporte(
      numero,
      'Hola. Eliminé mi cuenta de $kNombreApp y se cerró mi clínica. Quiero '
      'recuperar los datos de la clínica.',
    );
    if (await lanzador.abrirEnApp(uri) || await lanzador.abrir(uri)) return;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(content: Text('No pudimos abrir WhatsApp.')),
      );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cierre = ref.watch(cierreCuentaProvider);
    final soporte = ref.watch(soporteWhatsappProvider);
    final estilo = Theme.of(context).textTheme.bodyLarge;
    return AuthScaffold(
      title: 'Tu cuenta fue eliminada',
      subtitle: cierre.terminando
          ? 'Estamos terminando de quitar tu acceso.'
          : 'Cerramos tu sesión en este teléfono.',
      children: [
        if (cierre.accesoPendiente) ...[
          Semantics(
            liveRegion: true,
            child: Text(
              'Nos faltó quitar tu correo y tu contraseña del sistema. Entra '
              'otra vez con ellos cuando tengas buena señal y la app lo '
              'termina.',
              style: estilo,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
        ],
        if (cierre.clinicaCerrada) ...[
          Text(
            'Tu clínica quedó cerrada. Si tenía datos, se conservan '
            '${cierre.diasConservacion} días y después soporte los borra para '
            'siempre. Si cambias de opinión antes, escríbele a soporte.',
            style: estilo,
          ),
          const SizedBox(height: AppSpacing.md),
          if (soporte != null) ...[
            AppButton(
              label: 'Escribir a soporte',
              icon: Icons.chat_outlined,
              variant: AppButtonVariant.outline,
              onPressed: () => _escribir(context, ref, soporte),
            ),
            const SizedBox(height: AppSpacing.sm),
          ],
        ],
        AppButton(
          label: 'Entendido',
          isLoading: cierre.terminando,
          onPressed: ref.read(cierreCuentaProvider.notifier).entendido,
        ),
      ],
    );
  }
}
