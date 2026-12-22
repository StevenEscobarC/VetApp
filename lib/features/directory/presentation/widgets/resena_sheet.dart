import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/colores_tema.dart';
import '../../../../core/widgets/buttons/app_button.dart';
import '../../../../core/widgets/inputs/app_text_field.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../../domain/directorio_failure.dart';
import '../../domain/resena.dart';
import '../providers/directorio_providers.dart';
import 'selector_estrellas.dart';

const _maxComentario = 500;

/// Hoja de reseña (UI-SPEC §5, REV-01, REV-02, REV-04): crea la reseña del
/// cliente o, con [existente], la edita o la elimina. Guardar es un upsert
/// por (clínica, autor), así nunca hay dos reseñas del mismo dueño. La vista
/// previa "Se publicará como …" muestra el nombre corto (nunca el email)
/// para que el cliente sepa qué queda público. Mientras guarda, Atrás y la
/// barrera no la cierran.
Future<void> showResenaSheet(
  BuildContext context, {
  required String clinicaId,
  required String clinicaNombre,
  Resena? existente,
}) {
  final messenger = ScaffoldMessenger.of(context);
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _ResenaSheet(
      clinicaId: clinicaId,
      clinicaNombre: clinicaNombre,
      existente: existente,
      messenger: messenger,
    ),
  );
}

class _ResenaSheet extends ConsumerStatefulWidget {
  const _ResenaSheet({
    required this.clinicaId,
    required this.clinicaNombre,
    required this.existente,
    required this.messenger,
  });

  final String clinicaId;
  final String clinicaNombre;
  final Resena? existente;
  final ScaffoldMessengerState messenger;

  @override
  ConsumerState<_ResenaSheet> createState() => _ResenaSheetState();
}

class _ResenaSheetState extends ConsumerState<_ResenaSheet> {
  late final TextEditingController _comentarioCtrl = TextEditingController(
    text: widget.existente?.comentario ?? '',
  );
  late int _valor = widget.existente?.estrellas ?? 0;
  bool _guardando = false;
  String? _error;

  bool get _editando => widget.existente != null;

  @override
  void dispose() {
    _comentarioCtrl.dispose();
    super.dispose();
  }

  void _avisar(String texto) {
    widget.messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(texto)));
  }

  Future<void> _guardar() async {
    if (_guardando || _valor < 1) return;
    final comentario = _comentarioCtrl.text.trim();
    // El contador cuenta grafemas; el servidor (char_length) cuenta code
    // points. Un emoji compuesto pasa el contador pero no el check 23514.
    if (comentario.runes.length > _maxComentario) {
      setState(() => _error = 'Tu comentario es muy largo. Acórtalo un poco.');
      return;
    }
    setState(() {
      _guardando = true;
      _error = null;
    });
    try {
      await ref
          .read(resenaActionsProvider)
          .guardar(
            clinicaId: widget.clinicaId,
            estrellas: _valor,
            comentario: comentario.isEmpty ? null : comentario,
          );
      if (mounted) Navigator.of(context).pop();
      _avisar(_editando ? 'Reseña actualizada' : 'Reseña publicada');
    } on DirectorioFailure catch (e) {
      if (!mounted) {
        _avisar(e.message);
        return;
      }
      setState(() {
        _guardando = false;
        _error = e.message;
      });
    }
  }

  Future<void> _confirmarEliminar() async {
    if (_guardando) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('¿Eliminar tu reseña?'),
        content: Text(
          'Se quitará del directorio y dejará de contar en la calificación '
          'de ${widget.clinicaNombre}.',
        ),
        actions: [
          AppButton(
            label: 'Cancelar',
            variant: AppButtonVariant.text,
            expand: false,
            onPressed: () => Navigator.of(ctx).pop(false),
          ),
          AppButton(
            label: 'Eliminar',
            variant: AppButtonVariant.destructive,
            expand: false,
            onPressed: () => Navigator.of(ctx).pop(true),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() {
      _guardando = true;
      _error = null;
    });
    try {
      await ref.read(resenaActionsProvider).borrar(widget.clinicaId);
      if (mounted) Navigator.of(context).pop();
      _avisar('Reseña eliminada');
    } on DirectorioFailure catch (e) {
      if (mounted) setState(() => _guardando = false);
      _avisar(e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final secundario = ColoresTema.textoSecundario(context);
    final nombre = ref.watch(authProfileProvider).value?.nombre ?? '';
    final autor = widget.existente?.autor ?? nombreCortoAutor(nombre);

    return PopScope(
      canPop: !_guardando,
      child: Padding(
        padding: EdgeInsets.only(
          left: AppSpacing.md,
          right: AppSpacing.md,
          bottom: MediaQuery.viewInsetsOf(context).bottom + AppSpacing.lg,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Semantics(
                header: true,
                child: Text(
                  _editando
                      ? 'Editar tu reseña'
                      : 'Calificar ${widget.clinicaNombre}',
                  style: t.headlineSmall,
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              Center(
                child: SelectorEstrellas(
                  valor: _valor,
                  onCambio: (v) {
                    if (_guardando) return;
                    setState(() => _valor = v);
                  },
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              AppTextField(
                label: 'Comentario (opcional)',
                hintText: 'Cuéntales a otros dueños cómo te atendieron',
                controller: _comentarioCtrl,
                minLines: 3,
                maxLines: 5,
                maxLength: _maxComentario,
                mostrarContador: true,
                enabled: !_guardando,
                textCapitalization: TextCapitalization.sentences,
              ),
              if (autor.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.sm),
                Text(
                  // "María G." ya cierra con punto; un nombre de una sola
                  // palabra lleva el punto final de la frase.
                  autor.endsWith('.')
                      ? 'Se publicará como $autor'
                      : 'Se publicará como $autor.',
                  style: t.labelLarge?.copyWith(
                    color: ColoresTema.textoTenue(context),
                  ),
                ),
              ],
              if (_error != null) ...[
                const SizedBox(height: AppSpacing.md),
                Semantics(
                  liveRegion: true,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ExcludeSemantics(
                        child: Icon(
                          Icons.error_outline,
                          size: 20,
                          color: secundario,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Text(
                          _error!,
                          style: t.bodyLarge?.copyWith(color: secundario),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.lg),
              AppButton(
                label: _editando ? 'Guardar cambios' : 'Publicar reseña',
                isLoading: _guardando,
                onPressed: _valor >= 1 && !_guardando ? _guardar : null,
              ),
              if (_editando) ...[
                const SizedBox(height: AppSpacing.sm),
                AppButton(
                  label: 'Eliminar reseña',
                  icon: Icons.delete_outline,
                  variant: AppButtonVariant.text,
                  onPressed: _guardando ? null : _confirmarEliminar,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
