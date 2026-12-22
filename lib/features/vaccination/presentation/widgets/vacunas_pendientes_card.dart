import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/colores_tema.dart';
import '../../../../core/widgets/buttons/app_button.dart';
import '../../../../core/widgets/cards/app_card.dart';
import '../../../../core/widgets/status/dosis_estado_chip.dart';
import '../providers/alertas_providers.dart';

/// Tarjeta de Inicio con los conteos de vacunas de toda la clínica (D-10,
/// D-14). Siempre visible; abre la pantalla de pendientes.
class VacunasPendientesCard extends ConsumerWidget {
  const VacunasPendientesCard({super.key, this.mostrarSiVacia = true});

  /// Con `false` la tarjeta no ocupa espacio en 0/0: Inicio solo muestra las
  /// alertas que tienen algo (D-12). Carga y error se siguen mostrando.
  final bool mostrarSiVacia;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;
    final async = ref.watch(resumenVacunasProvider);
    final resumen = async.hasError ? null : async.value;
    if (!mostrarSiVacia &&
        resumen != null &&
        resumen.vencidas + resumen.proximas == 0) {
      return const SizedBox.shrink();
    }

    final Widget contenido = async.when(
      loading: () => Container(
        height: 28,
        decoration: BoxDecoration(
          color: ColoresTema.superficieSuave(context),
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        ),
      ),
      error: (_, _) => Row(
        children: [
          Expanded(
            child: Text(
              'No pudimos cargar las vacunas.',
              style: textTheme.labelMedium,
            ),
          ),
          AppButton(
            label: 'Reintentar',
            variant: AppButtonVariant.text,
            expand: false,
            onPressed: () => ref.invalidate(resumenVacunasProvider),
          ),
        ],
      ),
      data: (r) {
        if (r.vencidas == 0 && r.proximas == 0) {
          return Row(
            children: [
              Icon(
                Icons.check_circle_outline,
                color: ColoresTema.textoExito(context),
                size: 20,
              ),
              const SizedBox(width: AppSpacing.sm),
              Text('Todo al día', style: textTheme.bodyLarge),
            ],
          );
        }
        return Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (r.vencidas > 0) ...[
              const DosisEstadoChip(estado: DosisEstado.vencida, compact: true),
              Text('${r.vencidas} vencidas', style: textTheme.bodyLarge),
            ],
            if (r.proximas > 0) ...[
              const DosisEstadoChip(estado: DosisEstado.proxima, compact: true),
              Text('${r.proximas} próximas', style: textTheme.bodyLarge),
            ],
          ],
        );
      },
    );

    return Semantics(
      button: true,
      child: AppCard(
        onTap: () => context.push('/vacunas'),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Row(
            children: [
              const Icon(Icons.vaccines_outlined),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Vacunas pendientes', style: textTheme.titleLarge),
                    const SizedBox(height: AppSpacing.sm),
                    contenido,
                  ],
                ),
              ),
              const Icon(Icons.chevron_right),
            ],
          ),
        ),
      ),
    );
  }
}
