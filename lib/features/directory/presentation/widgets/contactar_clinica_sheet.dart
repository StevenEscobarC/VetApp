import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/colores_tema.dart';
import '../../../../core/utils/lanzador_externo.dart';
import '../../../../core/utils/telefono_co.dart';
import '../../../../core/utils/whatsapp_uri.dart';
import '../../../../core/widgets/buttons/app_button.dart';

/// Mensaje prellenado del cliente a la clínica (UI-SPEC §4.4). Solo se
/// interpola el nombre; `uriWhatsApp` lo codifica. "VetApp" se queda hasta
/// que pase el control del cambio de marca. Lo reutiliza la fila de
/// contacto del detalle.
String mensajeContactoClinica(String clinica) =>
    'Hola, $clinica. Quisiera agendar una cita para mi mascota. '
    'Encontré su veterinaria en VetApp.';

/// Hoja "Agendar cita en {clínica}" para un cliente no vinculado (UI-SPEC
/// §4, D-08): ofrece WhatsApp (solo con celular), Llamar y el paso a
/// vincular con un código. No crea ningún registro; se cierra al lanzar.
/// Usa `abrir` (con respaldo de navegador, aceptable aquí), no `abrirEnApp`.
Future<void> showContactarClinicaSheet(
  BuildContext context, {
  required String clinicaNombre,
  required String telefono,
}) {
  final messenger = ScaffoldMessenger.of(context);
  final router = GoRouter.of(context);
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (_) => _ContactarClinicaSheet(
      clinicaNombre: clinicaNombre,
      telefono: telefono,
      messenger: messenger,
      router: router,
    ),
  );
}

class _ContactarClinicaSheet extends ConsumerWidget {
  const _ContactarClinicaSheet({
    required this.clinicaNombre,
    required this.telefono,
    required this.messenger,
    required this.router,
  });

  final String clinicaNombre;
  final String telefono;
  final ScaffoldMessengerState messenger;
  final GoRouter router;

  Future<void> _lanzar(
    BuildContext context,
    WidgetRef ref,
    Uri uri,
    String errorTexto,
  ) async {
    final lanzador = ref.read(lanzadorExternoProvider);
    Navigator.of(context).pop();
    final ok = await lanzador.abrir(uri);
    if (!ok) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(errorTexto)));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context).textTheme;
    final secundario = ColoresTema.textoSecundario(context);
    final whatsapp = numeroWhatsApp(telefono);
    final llamada = enlaceLlamada(telefono);

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.only(
          left: AppSpacing.md,
          right: AppSpacing.md,
          bottom: AppSpacing.md,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              header: true,
              child: Text(
                'Agendar cita en $clinicaNombre',
                style: t.headlineSmall,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Esta veterinaria aún no tiene tu cuenta vinculada. Escríbeles '
              'o llámalos para pedir tu cita.',
              style: t.bodyLarge?.copyWith(color: secundario),
            ),
            const SizedBox(height: AppSpacing.lg),
            if (whatsapp != null) ...[
              AppButton(
                label: 'Contactar por WhatsApp',
                icon: Icons.chat_outlined,
                onPressed: () => _lanzar(
                  context,
                  ref,
                  uriWhatsApp(whatsapp, mensajeContactoClinica(clinicaNombre)),
                  'No pudimos abrir WhatsApp. Inténtalo de nuevo.',
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
            ],
            if (llamada != null)
              AppButton(
                label: 'Llamar',
                icon: Icons.call_outlined,
                variant: whatsapp != null
                    ? AppButtonVariant.outline
                    : AppButtonVariant.primary,
                onPressed: () => _lanzar(
                  context,
                  ref,
                  llamada,
                  'No pudimos abrir el teléfono. Inténtalo de nuevo.',
                ),
              ),
            if (whatsapp == null && llamada == null)
              Text(
                'Esta veterinaria no tiene teléfono registrado.',
                style: t.bodyLarge?.copyWith(color: secundario),
              ),
            const SizedBox(height: AppSpacing.md),
            AppButton(
              label: 'Ya tengo un código de mi veterinario',
              icon: Icons.link,
              variant: AppButtonVariant.text,
              onPressed: () {
                Navigator.of(context).pop();
                router.push('/cliente/vincular');
              },
            ),
          ],
        ),
      ),
    );
  }
}
