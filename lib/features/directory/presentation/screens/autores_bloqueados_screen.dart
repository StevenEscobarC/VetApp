import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/colores_tema.dart';
import '../../../../core/utils/formato.dart';
import '../../../../core/utils/zona_bogota.dart';
import '../../../../core/widgets/app_bar/app_top_bar.dart';
import '../../../../core/widgets/buttons/app_button.dart';
import '../../../../core/widgets/cards/app_card.dart';
import '../../../../core/widgets/status/app_bloque_error.dart';
import '../../data/repositories/supabase_directorio_repository.dart';
import '../../domain/directorio_failure.dart';
import '../../domain/moderacion_resenas.dart';
import '../providers/directorio_providers.dart';

/// Personas cuyas reseñas ocultó esta cuenta, con "Desbloquear". La abren el
/// dueño (Cuenta) y el veterinario (Mi perfil).
class AutoresBloqueadosScreen extends ConsumerStatefulWidget {
  const AutoresBloqueadosScreen({super.key});

  @override
  ConsumerState<AutoresBloqueadosScreen> createState() =>
      _AutoresBloqueadosScreenState();
}

class _AutoresBloqueadosScreenState
    extends ConsumerState<AutoresBloqueadosScreen> {
  /// Id del bloqueo que se está quitando.
  String? _quitando;

  Future<void> _desbloquear(String id) async {
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _quitando = id);
    String aviso;
    try {
      await ref.read(resenaActionsProvider).desbloquear(id);
      aviso = 'Autor desbloqueado. Volverás a ver sus reseñas.';
    } on DirectorioFailure catch (e) {
      aviso = e.message;
    }
    if (mounted) setState(() => _quitando = null);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(aviso)));
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final secundario = ColoresTema.textoSecundario(context);
    final estado = ref.watch(autoresBloqueadosProvider);

    return Scaffold(
      appBar: const AppTopBar(title: 'Autores bloqueados'),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.md),
        children: estado.when(
          loading: () => const [
            AppCard(
              key: ValueKey('bloqueados-esqueleto'),
              child: SizedBox(height: AppSpacing.touchTarget),
            ),
          ],
          error: (e, _) => [
            AppBloqueError(
              mensaje: e is DirectorioFailure
                  ? e.message
                  : kErrorAutoresBloqueados,
              offline: e is DirectorioFailure && e.sinConexion,
              cargando: estado.isLoading,
              onReintentar: () => ref.invalidate(autoresBloqueadosProvider),
            ),
          ],
          data: (autores) => autores.isEmpty
              ? [
                  Text('No has bloqueado a nadie.', style: t.bodyLarge),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    'Para dejar de ver las reseñas de una persona, abre el '
                    'menú de una de ellas y toca "Bloquear autor".',
                    style: t.bodyLarge?.copyWith(color: secundario),
                  ),
                ]
              : [
                  Text(
                    'No ves las reseñas de estas personas. Ellas no lo saben.',
                    style: t.bodyLarge?.copyWith(color: secundario),
                  ),
                  for (final a in autores) ...[
                    const SizedBox(height: AppSpacing.sm),
                    _FilaAutor(
                      autor: a,
                      cargando: _quitando == a.id,
                      onDesbloquear: _quitando == null
                          ? () => _desbloquear(a.id)
                          : null,
                    ),
                  ],
                ],
        ),
      ),
    );
  }
}

class _FilaAutor extends StatelessWidget {
  const _FilaAutor({
    required this.autor,
    required this.cargando,
    required this.onDesbloquear,
  });

  final AutorBloqueado autor;
  final bool cargando;
  final VoidCallback? onDesbloquear;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return AppCard(
      // Con texto grande el botón baja en vez de aplastar el nombre.
      child: OverflowBar(
        alignment: MainAxisAlignment.spaceBetween,
        spacing: AppSpacing.sm,
        overflowSpacing: AppSpacing.sm,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(autor.autor, style: t.bodyLarge),
              Text(
                'Bloqueado el ${formatearFecha(aBogota(autor.bloqueadoEn))}',
                style: t.labelLarge?.copyWith(
                  color: ColoresTema.textoTenue(context),
                ),
              ),
            ],
          ),
          AppButton(
            label: 'Desbloquear',
            variant: AppButtonVariant.outline,
            expand: false,
            isLoading: cargando,
            onPressed: onDesbloquear,
            contenido: Text(
              'Desbloquear',
              semanticsLabel: 'Desbloquear a ${autor.autor}',
            ),
          ),
        ],
      ),
    );
  }
}
