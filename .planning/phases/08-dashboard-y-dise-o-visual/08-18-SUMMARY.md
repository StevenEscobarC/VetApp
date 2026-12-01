---
phase: 08-dashboard-y-dise-o-visual
plan: 18
subsystem: core-ui
tags: [dark-mode, contrast, a11y, gap-closure, DASH-04, F9, SW-07]
requires: []
provides:
  - ColoresTema (lib/core/theme/colores_tema.dart)
  - test/helpers/contraste.dart (razonContraste, colorDeTexto, fondoDeTexto, esperarContrasteAA)
  - AppFilterChip and AppStatusChip legible in dark mode
affects: [08-19, 08-20]
tech-stack:
  added: []
  patterns: [brightness-aware mapping of existing tokens, WCAG contrast assertions in widget tests]
key-files:
  created:
    - lib/core/theme/colores_tema.dart
    - test/helpers/contraste.dart
    - test/colores_tema_test.dart
    - test/contraste_oscuro_core_test.dart
  modified:
    - lib/core/widgets/chips/app_filter_chip.dart
    - lib/core/widgets/status/app_status_chip.dart
decisions:
  - "ColoresTema maps existing AppColors light tokens to their existing dark twins; no new tokens (D-18)"
  - "AppFilterChip unselected fill/border/label come from colorScheme.surface/outline/onSurface (light values identical)"
  - "AppStatusChip dark: confirmed successBg (label + icon), pending warning, cancelled onSurface label + destructive icon, completed primaryHover label, noShow onSurfaceVariant (label + icon); tint/border keep the status color"
metrics:
  completed: 2026-11-30
  tasks: 2
  files: 6
---

# Phase 8 Plan 18: F9 core dark-mode contrast Summary

`ColoresTema` (a mapping of existing tokens that follows the theme brightness) plus a WCAG contrast test helper. With them, `AppFilterChip` and `AppStatusChip` reach at least 4.5:1 for text and 3:1 for icons in dark mode over `surfaceDark` and `backgroundDark`. Light mode stays the same. This fixes the shared cause of the QA F9 chip failures in every screen that uses these chips.

## Tasks

| Task | Result | Marker | Evidence |
|------|--------|--------|----------|
| 1 ColoresTema + contrast helper | ✅ | `COLORES_TEMA_OK` | `flutter test test/colores_tema_test.dart`: 9/9 passed; `flutter analyze` on the 3 paths: no issues; `dash04_gates.sh lib/core/theme/colores_tema.dart`: `DASH04_GATES: PASS`. RED commit c5d3626 failed to compile (missing helper/class), GREEN e2614b3 passed |
| 2 Chips legible in dark, light unchanged | ✅ | `CHIPS_OSCURO_OK` | New `test/contraste_oscuro_core_test.dart` 18/18 passed. Combined verify run (new tests + colores_tema + the 10 existing chip test files): 222 passed, 0 failed. `AppColors.surface` grep in app_filter_chip: 0 hits. `dash04_gates.sh` on both widgets: `DASH04_GATES: PASS`. Full `flutter analyze`: no issues. RED 2c8a347 had 10 dark failures (filter chip 1.03:1; Confirmada 2.37/2.56; Cancelada 3.18/3.43; Completada 4.03/4.38; No asistió 2.32/2.51). GREEN cd22df4 passed |

Measured dark ratios after the fix, for label and icon on the tinted chip over surfaceDark / backgroundDark:
- Confirmada (successBg): label 14.16 / 15.26, icon the same
- Pendiente (warning, unchanged): 4.52 / 4.90
- Cancelada: label (onSurface) 12.92 / 13.98, icon (destructive) 3.18 / 3.45
- Completada: label (primaryHover) 4.86 / 5.26, icon (primary) 4.05 / 4.38
- No asistió (onSurfaceVariant): 4.84 / 5.22

## Commits

- c5d3626 test(08-18): failing ColoresTema and contrast helper tests
- e2614b3 feat(08-18): ColoresTema and contrast test helper
- 2c8a347 test(08-18): failing dark contrast tests for core chips
- cd22df4 fix(08-18): core chips legible in dark mode (F9, SW-07)

## Deviations from Plan

**1. [Rule 1 - Bug] The Confirmada and No asistió icons also take the dark tone**
- **Found during:** Task 2
- **Issue:** The plan says the icon keeps `spec.color`, but in dark the `success` icon is only 2.37:1 on surfaceDark, below the required 3:1. `textMuted` would also fall below 3:1.
- **Fix:** In dark, the Confirmada icon uses `successBg` and the No asistió icon uses `onSurfaceVariant`, the same tones as their labels. The tint and border still use the status color. Cancelada keeps its `destructive` icon as the plan says. Status is still shown by icon + label.
- **Files:** lib/core/widgets/status/app_status_chip.dart (commit cd22df4)

**2. [Process] `dart format` also reformatted 2 core widgets outside this plan** (`app_photo_picker.dart`, `dosis_estado_chip.dart`). Those changes were reverted before the commit and the files were not touched.

**3. [Test helper] `fondoDeTexto` also composites `ColoredBox`**, because `Container(color:)` builds a ColoredBox and the plan's behaviour example needs it. The test-helper message uses `$texto` instead of `describeMatch`.

## INFO for Linear

- **I-15 (light mode, outside this gap, D-18/D-19):** In light mode, `AppStatusChip` labels on their tint over `background` measure about Pendiente 2.43, Cancelada 3.50 and Completada 2.75, all under 4.5:1. Confirmada (4.74) and No asistió (4.85) pass. Light mode was not changed. Log under team VetApp, module core widgets.

## Notes

- `flutter pub get` changed line endings in the generated desktop plugin registrant files under linux/, macos/ and windows/. They were not staged or committed.
- Light mode stays the same by construction: in the light colorScheme, `surface`, `outline` and `onSurface` equal `AppColors.surface`, `border` and `foreground`, and `labelLarge` was already `foreground`. The light tests check this.

## Known Stubs

None.

## Self-Check: PASSED

- FOUND: lib/core/theme/colores_tema.dart, test/helpers/contraste.dart, test/colores_tema_test.dart, test/contraste_oscuro_core_test.dart
- FOUND commits: c5d3626, e2614b3, 2c8a347, cd22df4
