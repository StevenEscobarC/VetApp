import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/colores_tema.dart';

enum AppStatus {
  confirmed,
  pending,
  cancelled,
  completed,
  noShow,
  requested,
  rejected,
  expired,
}

/// Status indicator for appointments/records. Per accessibility rule
/// `color-not-only`, status is conveyed by icon + label, never color alone.
///
/// Built on a plain [Container] instead of [Chip]: Chip's internal
/// size animation can lock in a stale (too-narrow) width when Google
/// Fonts swaps in the real font after first layout, clipping the label.
class AppStatusChip extends StatelessWidget {
  const AppStatusChip({super.key, required this.status});

  final AppStatus status;

  ({Color color, IconData icon, String label}) get _spec => switch (status) {
    AppStatus.confirmed => (
      color: AppColors.success,
      icon: Icons.check_circle_outline,
      label: 'Confirmada',
    ),
    AppStatus.pending => (
      color: AppColors.warning,
      icon: Icons.schedule_outlined,
      label: 'Pendiente',
    ),
    AppStatus.cancelled => (
      color: AppColors.destructive,
      icon: Icons.cancel_outlined,
      label: 'Cancelada',
    ),
    AppStatus.completed => (
      color: AppColors.primary,
      icon: Icons.task_alt_outlined,
      label: 'Completada',
    ),
    AppStatus.noShow => (
      color: AppColors.textMuted,
      icon: Icons.person_off_outlined,
      label: 'No asistió',
    ),
    // A request is not yet a cita: neutral tone (UI-SPEC §Color, Fase 9).
    AppStatus.requested => (
      color: AppColors.textSecondary,
      icon: Icons.schedule_outlined,
      label: 'Solicitada',
    ),
    // Owner-side rejected request: same tones as cancelled.
    AppStatus.rejected => (
      color: AppColors.destructive,
      icon: Icons.event_busy_outlined,
      label: 'No aceptada',
    ),
    // Owner-side request whose day passed without an answer (09-24): neutral
    // like requested, with its own icon so status never relies on color.
    AppStatus.expired => (
      color: AppColors.textSecondary,
      icon: Icons.hourglass_disabled,
      label: 'Vencida',
    ),
  };

  /// Label and icon tones per status. Light keeps [_spec]'s color for both,
  /// except pending/completed, which use darker terracota tones, and
  /// cancelled/rejected: destructive stays on the icon in both modes
  /// and the label uses `onSurface`, since destructive text on its tint only
  /// reaches ~3.7:1 (brand audit W-10). Dark swaps the light-only text
  /// constants for existing dark twins so the label reaches 4.5:1 and the
  /// icon 3:1 on the tinted chip over `surfaceDark`/`backgroundDark` (QA F9,
  /// UI-SPEC SW-07, D-18). The tint and border always keep the status color,
  /// and status is still icon + label, never color alone.
  ({Color icono, Color texto}) _tonos(BuildContext context, Color color) {
    final colorScheme = Theme.of(context).colorScheme;
    if (Theme.of(context).brightness != Brightness.dark) {
      return switch (status) {
        AppStatus.cancelled ||
        AppStatus.rejected => (icono: color, texto: colorScheme.onSurface),
        // warning y primary no llegan a 3:1 sobre su tinte claro (VET-97).
        AppStatus.pending || AppStatus.completed => (
          icono: AppColors.primaryStrong,
          texto: AppColors.primaryText,
        ),
        _ => (icono: color, texto: color),
      };
    }
    return switch (status) {
      AppStatus.confirmed => (
        icono: ColoresTema.textoExito(context),
        texto: ColoresTema.textoExito(context),
      ),
      // warning measures >= 4.5:1 on its tint over both dark backgrounds.
      AppStatus.pending => (icono: color, texto: color),
      // destructive stays on the icon (>= 3:1); the label uses onSurface.
      AppStatus.cancelled ||
      AppStatus.rejected => (icono: color, texto: colorScheme.onSurface),
      AppStatus.completed => (
        icono: color,
        texto: ColoresTema.textoDinero(context),
      ),
      AppStatus.noShow => (
        icono: ColoresTema.textoTenue(context),
        texto: ColoresTema.textoTenue(context),
      ),
      AppStatus.requested || AppStatus.expired => (
        icono: ColoresTema.textoSecundario(context),
        texto: ColoresTema.textoSecundario(context),
      ),
    };
  }

  @override
  Widget build(BuildContext context) {
    final spec = _spec;
    final tonos = _tonos(context, spec.color);
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: spec.color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
        border: Border.all(color: spec.color.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(spec.icon, size: 16, color: tonos.icono),
          const SizedBox(width: AppSpacing.xs),
          Text(
            spec.label,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
              color: tonos.texto,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
