import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/colores_tema.dart';
import '../../../../core/widgets/buttons/app_button.dart';
import '../../../../core/widgets/cards/app_card.dart';
import '../providers/aviso_directorio_provider.dart';

/// Aviso de Inicio para el administrador de una clínica oculta. No publica
/// nada: "Ver opciones" abre Datos de la clínica, donde está el interruptor.
/// No pinta nada mientras carga ni con error. Incluye su propio espacio
/// superior, para no dejar hueco cuando está oculto.
class AvisoDirectorioCard extends ConsumerWidget {
  const AvisoDirectorioCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!(ref.watch(avisoDirectorioProvider).value ?? false)) {
      return const SizedBox.shrink();
    }

    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.lg),
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.storefront_outlined,
                  color: ColoresTema.acentoFuerte(context),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    'Tu clínica no aparece en el directorio',
                    style: textTheme.titleMedium,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              'Si la muestras, los dueños de mascotas podrán encontrarla, ver '
              'tu teléfono y dirección, y calificarla.',
              style: textTheme.bodyLarge,
            ),
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.xs,
              children: [
                AppButton(
                  label: 'Ver opciones',
                  variant: AppButtonVariant.text,
                  expand: false,
                  onPressed: () => context.push('/mas/clinica'),
                ),
                AppButton(
                  label: 'Ahora no',
                  variant: AppButtonVariant.text,
                  expand: false,
                  onPressed: () =>
                      ref.read(avisoDirectorioProvider.notifier).descartar(),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
