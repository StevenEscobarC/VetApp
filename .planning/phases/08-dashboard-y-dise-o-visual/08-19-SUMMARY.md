---
phase: 08-dashboard-y-dise-o-visual
plan: 19
subsystem: features-ui
tags: [dark-mode, contrast, a11y, gap-closure, DASH-04, F9, SW-07]
requires: [08-18]
provides:
  - Equipo invitation card, carné dose card/header/banner and Pacientes card legible in dark mode
  - test/contraste_oscuro_features_test.dart (dark AA guards on the real F9 screens)
affects: [08-20]
tech-stack:
  added: []
  patterns: [ColoresTema lookups in feature widgets instead of light-only AppColors constants]
key-files:
  created:
    - test/contraste_oscuro_features_test.dart
  modified:
    - lib/features/team/presentation/widgets/invitacion_card.dart
    - lib/features/vaccination/presentation/widgets/dosis_card.dart
    - lib/features/vaccination/presentation/widgets/carne_clinica_header.dart
    - lib/features/vaccination/presentation/screens/carne_screen.dart
    - lib/features/patients/presentation/screens/pacientes_list_screen.dart
decisions:
  - "Feature widgets use ColoresTema (08-18) for muted fills, secondary/muted text, borders, the success icon and primaryText; light values are identical"
  - "The invitation 'por vencer' icon keeps AppColors.warning: it measures >= 3:1 on mutedDark"
  - "DosisCard's coloured state stripe (success/warning/destructive) stays as is; only its neutral border tone uses ColoresTema.borde"
metrics:
  completed: 2026-11-30
  tasks: 2
  files: 6
---

# Phase 8 Plan 19: F9 dark contrast in features Summary

The QA F9 screens that painted light-only `AppColors` constants in dark mode now use `ColoresTema` from 08-18. This covers the Equipo invitation-code card, the carné dose card (the "Primera dosis" tag, the "Aplicó" line, the clinic header and the "Al día" banner) and the secondary lines on the Pacientes cards. In dark mode these get dark muted fills and their text reaches at least 4.5:1. Widget tests on the real widgets and screens prove it. Light mode keeps the same `AppColors` values.

## Tasks

| Task | Result | Marker | Evidence |
|------|--------|--------|----------|
| 1 RED dark-contrast tests on the F9 screens | ✅ | `F9_RED_OK` | New `test/contraste_oscuro_features_test.dart` with 13 tests. Before the fix: 7 passed, 6 failed. The invitation card fill, the "Primera dosis" tag fill and the carné banner fill were still `surfaceMuted` (cream) in dark. The "por vencer" warning icon on cream measured 2.38:1. The clinic header measured 1.78:1 and the Pacientes secondary line 1.65:1. As the plan expected, the "chips en contexto" group (cita form Motivo/Duración and the 6 Marcar como pagada methods) and the light group already passed. Commit cda2480 |
| 2 GREEN, ColoresTema in the 5 files | ✅ | `F9_FEATURES_OSCURO_OK` | Plan verify run from the worktree root. The new test plus equipo_screen, barrido_equipo_vacunas, carne_screen, pacientes_list_screen, mascota_detail_screen, router_equipo, cita_form_screen and marcar_pagada_sheet: **183 passed, 0 failed** (the new file alone: 13/13). Grep for `AppColors.(surfaceMuted\|textSecondary\|textMuted\|primaryText)` in the 4 vaccination/team files: 0 hits. Pacientes lines 195-230: 0 hits. `dash04_gates.sh` on the 5 files: `DASH04_GATES: PASS`. `flutter analyze`: No issues found. Commit d67911c |

## Commits

- cda2480 test(08-19): failing dark contrast tests for F9 screens
- d67911c fix(08-19): F9 dark contrast in Equipo, carne and Pacientes

## TDD Gate Compliance

The RED commit (`test(08-19)`, cda2480) comes before the GREEN commit (`fix(08-19)`, d67911c). The plan names the GREEN commit `fix`, not `feat`, because this is gap closure. No refactor commit was needed.

## Deviations from Plan

**1. [Test scope] Two extra guards in the new test file.** The first checks the "por vencer" invitation icon in dark: `AppColors.warning` stays and must reach 3:1, which is what the plan says it measures. The second checks the carné "N pendientes" banner line (carne_screen ~l.279). Both pass after the fix. The pendientes line also passed before the fix, because it was a light pair on a cream fill, so it only guards against a regression.

**2. [Test harness] The invitation code is a `SelectableText`, which has no `RichText`,** so `colorDeTexto` cannot read it. The test reads the color from the inner `EditableText` style instead and uses `fondoDeTexto` for the background.

**3. [Process] The verify commands ran from the worktree root, not from `/c/Trabajo/VetApp`,** as the orchestrator asked. The checks and file list are the same.

**4. The empty-state circle in carne_screen (l.232) lost `const` on its `BoxDecoration`,** because it now looks up `ColoresTema.superficieSuave(context)`. That is the only `const` dropped. There is no layout, spacing, copy or flow change.

## Notes

- Light mode is unchanged. Every `ColoresTema` function returns the original `AppColors` constant when the brightness is light, and the "claro" test group checks the invitation fill/validity text/icon, the tag fill, the aplicador colour, the carné banner fill, the header colour and the Pacientes secondary/dueño colours.
- `flutter pub get` changed line endings in the generated desktop plugin registrant files under linux/, macos/ and windows/. They were not staged or committed. `.claude/settings.local.json` was left alone.
- The other light-only constants listed as INFO I-12 (equipo_screen, protocolos_screen, registrar_dosis_screen, vacunas_pendientes_screen, mascota_detail_screen, acceso_revocado_screen, compartir_carne_sheet) were not touched, as the plan says.
- STATE.md and ROADMAP.md were not touched, as the orchestrator asked.

## Known Stubs

None.

## Self-Check: PASSED

- FOUND: test/contraste_oscuro_features_test.dart and the 5 modified lib files
- FOUND commits: cda2480, d67911c
