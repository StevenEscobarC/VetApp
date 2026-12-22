import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/colores_tema.dart';
import '../../../../core/widgets/buttons/app_button.dart';
import '../../../../core/widgets/inputs/app_text_field.dart';
import '../../domain/directorio_failure.dart';
import '../../domain/moderacion_resenas.dart';
import '../../domain/resena.dart';
import '../providers/directorio_providers.dart';
import 'aviso_error_hoja.dart';

const _maxDetalle = 300;

/// Hoja "Reportar reseña" para una reseña ajena: un motivo obligatorio y un
/// detalle opcional. La revisa el equipo de VetApp; ni la clínica ni el autor
/// reciben aviso. Mientras envía, Atrás y la barrera no la cierran.
Future<void> showReportarResenaSheet(BuildContext context, Resena resena) {
  final messenger = ScaffoldMessenger.of(context);
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _ReportarResenaSheet(resena: resena, messenger: messenger),
  );
}

class _ReportarResenaSheet extends ConsumerStatefulWidget {
  const _ReportarResenaSheet({required this.resena, required this.messenger});

  final Resena resena;
  final ScaffoldMessengerState messenger;

  @override
  ConsumerState<_ReportarResenaSheet> createState() =>
      _ReportarResenaSheetState();
}

class _ReportarResenaSheetState extends ConsumerState<_ReportarResenaSheet> {
  final _detalleCtrl = TextEditingController();
  MotivoReporte? _motivo;
  bool _enviando = false;
  String? _error;

  @override
  void dispose() {
    _detalleCtrl.dispose();
    super.dispose();
  }

  void _avisar(String texto) {
    widget.messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(texto)));
  }

  Future<void> _enviar() async {
    final motivo = _motivo;
    if (_enviando || motivo == null) return;
    final detalle = _detalleCtrl.text.trim();
    // El contador cuenta grafemas y el servidor code points (ResenaSheet).
    if (detalle.runes.length > _maxDetalle) {
      setState(() => _error = 'Tu detalle es muy largo. Acórtalo un poco.');
      return;
    }
    setState(() {
      _enviando = true;
      _error = null;
    });
    try {
      final yaReportada = await ref
          .read(resenaActionsProvider)
          .reportar(
            resenaId: widget.resena.id,
            motivo: motivo,
            detalle: detalle.isEmpty ? null : detalle,
          );
      if (mounted) Navigator.of(context).pop();
      _avisar(
        yaReportada
            ? 'Ya habías reportado esta reseña. No hace falta enviarla otra '
                  'vez.'
            : 'Gracias por avisarnos. Nuestro equipo revisará la reseña. No '
                  'le diremos a la clínica que la reportaste.',
      );
    } on DirectorioFailure catch (e) {
      if (!mounted) {
        _avisar(e.message);
        return;
      }
      setState(() {
        _enviando = false;
        _error = e.message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return PopScope(
      canPop: !_enviando,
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
                child: Text('Reportar reseña', style: t.headlineSmall),
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                '¿Qué pasa con la reseña de ${widget.resena.autor}?',
                style: t.bodyLarge?.copyWith(
                  color: ColoresTema.textoSecundario(context),
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              RadioGroup<MotivoReporte>(
                groupValue: _motivo,
                onChanged: (m) => setState(() => _motivo = m),
                child: Column(
                  children: [
                    for (final m in MotivoReporte.values)
                      RadioListTile<MotivoReporte>(
                        value: m,
                        enabled: !_enviando,
                        contentPadding: EdgeInsets.zero,
                        fillColor: WidgetStateProperty.resolveWith(
                          (estados) => estados.contains(WidgetState.selected)
                              ? ColoresTema.acentoFuerte(context)
                              : ColoresTema.textoSecundario(context),
                        ),
                        title: Text(m.etiqueta, style: t.bodyLarge),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              AppTextField(
                label: 'Detalle (opcional)',
                hintText: 'Cuéntanos qué deberíamos revisar',
                controller: _detalleCtrl,
                minLines: 2,
                maxLines: 4,
                maxLength: _maxDetalle,
                mostrarContador: true,
                enabled: !_enviando,
                textCapitalization: TextCapitalization.sentences,
              ),
              if (_error != null) ...[
                const SizedBox(height: AppSpacing.md),
                AvisoErrorHoja(_error!),
              ],
              const SizedBox(height: AppSpacing.lg),
              AppButton(
                label: 'Enviar reporte',
                isLoading: _enviando,
                onPressed: _motivo == null ? null : _enviar,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
