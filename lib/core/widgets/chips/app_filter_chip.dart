import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';

/// Reusable pill-shaped single-select chip. Introduced for the especie
/// selector in [MascotaCamposSection] (Plan 04); reused as-is for the
/// species filter row on `PacientesListScreen` (Plan 06) and any future
/// single-select filter (Agenda, Inventario) — keep this widget generic,
/// never fork a feature-local copy.
///
/// Built on [Container]+[InkWell], not Material's `FilterChip`/`ChoiceChip`
/// — same reasoning as [AppStatusChip]: `Chip`'s internal size animation can
/// lock in a stale (too-narrow) width when Google Fonts swaps in the real
/// font after first layout, clipping the label.
class AppFilterChip extends StatelessWidget {
  const AppFilterChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    // Unselected tones come from the colorScheme: in light it maps to the
    // same AppColors constants (surface/border/foreground), in dark to the
    // dark twins, so the label never renders cream-on-cream (QA F9).
    final colorScheme = Theme.of(context).colorScheme;
    // Announced as a button with its selected state. No explicit label: the
    // Text below already provides it and a second one would be read twice.
    return Semantics(
      button: true,
      selected: selected,
      container: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
        child: Container(
          constraints: const BoxConstraints(minHeight: AppSpacing.touchTarget),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.sm,
          ),
          decoration: BoxDecoration(
            color: selected ? AppColors.primary : colorScheme.surface,
            borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
            border: Border.all(
              color: selected ? AppColors.primary : colorScheme.outline,
            ),
          ),
          // Factores en 1: `Container.alignment` estiraría el chip a todo el
          // ancho disponible y en un `Wrap` quedaría uno por fila.
          child: Center(
            widthFactor: 1,
            heightFactor: 1,
            child: Text(
              label,
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                color: selected ? AppColors.onPrimary : colorScheme.onSurface,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
