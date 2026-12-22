import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/colores_tema.dart';
import '../../../../core/widgets/buttons/app_button.dart';
import '../../../../core/widgets/cards/app_card.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../../domain/directorio_failure.dart';
import '../../domain/resena.dart';
import '../providers/directorio_providers.dart';
import 'reportar_resena_sheet.dart';
import 'resena_fila.dart';

/// Reseña de otra persona con su menú: reportarla o bloquear a su autor. La
/// usan el dueño y el veterinario; la propia va en [MiResenaCard].
class ResenaAjenaCard extends StatelessWidget {
  const ResenaAjenaCard({
    super.key,
    required this.resena,
    this.completa = false,
  });

  final Resena resena;
  final bool completa;

  @override
  Widget build(BuildContext context) => AppCard(
    padding: const EdgeInsets.fromLTRB(
      AppSpacing.md,
      AppSpacing.md,
      AppSpacing.xs,
      AppSpacing.md,
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: ResenaFila(resena: resena, completa: completa),
        ),
        _MenuResena(resena: resena),
      ],
    ),
  );
}

enum _Accion { reportar, bloquear }

class _MenuResena extends ConsumerWidget {
  const _MenuResena({required this.resena});

  final Resena resena;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final etiqueta = 'Opciones de la reseña de ${resena.autor}';
    final estilo = Theme.of(context).textTheme.bodyLarge;
    final esVet = ref.watch(authProfileProvider).value?.esVeterinario ?? false;
    return PopupMenuButton<_Accion>(
      tooltip: etiqueta,
      icon: Icon(
        Icons.more_vert,
        semanticLabel: etiqueta,
        color: ColoresTema.textoSecundario(context),
      ),
      onSelected: (accion) => switch (accion) {
        _Accion.reportar => showReportarResenaSheet(context, resena),
        _Accion.bloquear => _bloquear(context, ref, esVet: esVet),
      },
      itemBuilder: (_) => [
        PopupMenuItem(
          value: _Accion.reportar,
          child: Text('Reportar reseña', style: estilo),
        ),
        PopupMenuItem(
          value: _Accion.bloquear,
          child: Text('Bloquear autor', style: estilo),
        ),
      ],
    );
  }

  Future<void> _bloquear(
    BuildContext context,
    WidgetRef ref, {
    required bool esVet,
  }) async {
    final messenger = ScaffoldMessenger.of(context);
    final acciones = ref.read(resenaActionsProvider);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        scrollable: true,
        title: Text('¿Bloquear a ${resena.autor}?'),
        content: Text(
          'Dejarás de ver sus reseñas en todas las veterinarias. No le '
          'avisaremos y la calificación no cambia. Puedes desbloquear a esta '
          'persona en ${esVet ? 'Más > Mi perfil' : 'Cuenta'} > Autores '
          'bloqueados.',
        ),
        actions: [
          AppButton(
            label: 'Cancelar',
            variant: AppButtonVariant.text,
            expand: false,
            onPressed: () => Navigator.of(ctx).pop(false),
          ),
          AppButton(
            label: 'Bloquear',
            variant: AppButtonVariant.destructive,
            expand: false,
            onPressed: () => Navigator.of(ctx).pop(true),
          ),
        ],
      ),
    );
    if (ok != true) return;

    String aviso;
    try {
      await acciones.bloquear(resena.id);
      aviso = 'Autor bloqueado. Ya no verás sus reseñas.';
    } on DirectorioFailure catch (e) {
      aviso = e.message;
    }
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(aviso)));
  }
}
