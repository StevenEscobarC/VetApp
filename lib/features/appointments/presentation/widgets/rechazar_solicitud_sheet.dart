import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/colores_tema.dart';
import '../../../../core/widgets/buttons/app_button.dart';
import '../../../../core/widgets/inputs/app_text_field.dart';
import '../../../inventory/data/repositories/supabase_inventario_repository.dart'
    show esErrorDeRed;
import '../../../plan/presentation/limite_plan_gate.dart';
import '../../domain/cita_failure.dart';
import '../../domain/entities/solicitud_cita.dart';
import '../providers/citas_providers.dart';
import 'aceptar_solicitud_sheet.dart'
    show ErrorEnLinea, textoSinConexionSolicitud;

const _maxMotivo = 200;

/// Hoja "Rechazar solicitud" (UI-SPEC §10.4, D-09): la hoja misma es la
/// confirmación. El motivo es opcional y el dueño lo ve en su app; la
/// solicitud queda cancelada con `CitaActions.rechazarSolicitud`. El botón
/// rojo es la excepción de contraste registrada para 09-16.
Future<void> showRechazarSolicitudSheet(
  BuildContext context, {
  required SolicitudCita solicitud,
}) {
  final messenger = ScaffoldMessenger.of(context);
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) =>
        _RechazarSolicitudSheet(solicitud: solicitud, messenger: messenger),
  );
}

class _RechazarSolicitudSheet extends ConsumerStatefulWidget {
  const _RechazarSolicitudSheet({
    required this.solicitud,
    required this.messenger,
  });

  final SolicitudCita solicitud;
  final ScaffoldMessengerState messenger;

  @override
  ConsumerState<_RechazarSolicitudSheet> createState() =>
      _RechazarSolicitudSheetState();
}

class _RechazarSolicitudSheetState
    extends ConsumerState<_RechazarSolicitudSheet> {
  final _motivoCtrl = TextEditingController();
  bool _guardando = false;
  String? _error;

  @override
  void dispose() {
    _motivoCtrl.dispose();
    super.dispose();
  }

  Future<void> _rechazar() async {
    if (_guardando) return;
    setState(() {
      _guardando = true;
      _error = null;
    });
    final messenger = widget.messenger;
    final motivo = _motivoCtrl.text.trim();
    try {
      await ref
          .read(citaActionsProvider)
          .rechazarSolicitud(
            widget.solicitud.id,
            motivo: motivo.isEmpty ? null : motivo,
          );
      if (!mounted) return;
      Navigator.of(context).pop();
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text('Solicitud rechazada')));
    } on CitaFailure catch (e) {
      if (!mounted) return;
      setState(() => _guardando = false);
      if (await manejarLimitePlan(context, ref, e)) return;
      if (!mounted) return;
      if (e.yaAtendida) {
        Navigator.of(context).pop();
        messenger
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(e.message)));
        return;
      }
      setState(() => _error = e.message);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _guardando = false;
        _error = esErrorDeRed(e)
            ? textoSinConexionSolicitud
            : 'No pudimos rechazar la solicitud. Inténtalo de nuevo.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final s = widget.solicitud;

    return PopScope(
      canPop: !_guardando,
      child: Padding(
        padding: EdgeInsets.only(
          left: AppSpacing.md,
          right: AppSpacing.md,
          bottom: MediaQuery.viewInsetsOf(context).bottom + AppSpacing.md,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Semantics(
                header: true,
                child: Text('Rechazar solicitud', style: t.headlineSmall),
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                '${s.nombresMascotas} · ${s.clienteNombre}',
                style: t.bodyLarge?.copyWith(
                  color: ColoresTema.textoSecundario(context),
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              AppTextField(
                label: 'Motivo (opcional)',
                hintText:
                    'Ej.: no tenemos agenda ese día, llámenos para otra fecha',
                controller: _motivoCtrl,
                maxLines: 3,
                maxLength: _maxMotivo,
                mostrarContador: true,
                enabled: !_guardando,
                textCapitalization: TextCapitalization.sentences,
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                'El dueño verá este motivo en su app.',
                style: t.labelLarge?.copyWith(
                  color: ColoresTema.textoTenue(context),
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: AppSpacing.md),
                ErrorEnLinea(mensaje: _error!),
              ],
              const SizedBox(height: AppSpacing.lg),
              AppButton(
                label: 'Rechazar solicitud',
                variant: AppButtonVariant.destructive,
                isLoading: _guardando,
                onPressed: _rechazar,
              ),
              const SizedBox(height: AppSpacing.sm),
              AppButton(
                label: 'Volver',
                variant: AppButtonVariant.text,
                onPressed: _guardando
                    ? null
                    : () => Navigator.of(context).pop(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
