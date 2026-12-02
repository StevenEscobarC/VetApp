---
phase: 09-directorio-de-veterinarias
plan: 01
subsystem: core-widgets
tags: [core, widgets, theme, riverpod, tdd]
requires: []
provides:
  - AppStatus.requested / AppStatus.rejected
  - AppTextField readOnly, onTap, minLines, autofillHints, style, mostrarContador
  - AppBloqueError (lib/core/widgets/status/app_bloque_error.dart)
  - AppInicial + inicialDe (lib/core/widgets/status/app_inicial.dart)
  - ColoresTema.acentoFuerte
  - vinculacionRevisionProvider (lib/core/data/vinculacion_revision.dart)
affects: [09-04..09-15 feature plans]
tech-stack:
  added: []
  patterns: [Notifier<int> revision counter in core, ValueListenableBuilder counter]
key-files:
  created:
    - lib/core/widgets/status/app_bloque_error.dart
    - lib/core/widgets/status/app_inicial.dart
    - lib/core/data/vinculacion_revision.dart
    - test/app_bloque_error_test.dart
    - test/app_inicial_test.dart
  modified:
    - lib/core/widgets/status/app_status_chip.dart
    - lib/core/theme/colores_tema.dart
    - lib/core/widgets/inputs/app_text_field.dart
    - test/contraste_oscuro_core_test.dart
    - test/app_text_field_test.dart
decisions:
  - "AppStatus.requested uses PATTERNS C1 option 1 (spec color AppColors.textSecondary, dark ColoresTema.textoSecundario); rejected shares the cancelled tones"
  - "ColoresTema.acentoFuerte maps primaryStrong (light) / primaryHover (dark); no new token"
  - "AppInicial uses labelLarge for size <= 40 and headlineSmall otherwise"
  - "mostrarContador counter turns textoSecundario at n >= maxLength; hint '{n} de {max} caracteres' goes on the existing Semantics wrapper"
metrics:
  completed: 2026-12-01
  tasks: 3
  files: 10
---

# Phase 9 Plan 01: Core widgets for the directory Summary

This plan adds the core pieces the Phase 9 screens need:
- two new `AppStatusChip` states: "Solicitada" (neutral) and "No aceptada" (uses the cancelled tones);
- six optional `AppTextField` parameters, including a semantic `{n}/{max}` counter;
- `AppBloqueError`, the per-block error card;
- `AppInicial`, the circle with an accent-stripped initial letter;
- `ColoresTema.acentoFuerte`;
- the `vinculacionRevisionProvider` counter in `core/data`.

Every piece is tested in light and dark mode.

## Task evidence

| Task | Result | Marker | Tests | Commits (RED -> GREEN) |
|------|--------|--------|-------|------------------------|
| 1. requested/rejected chips, acentoFuerte, dark-contrast tests | ✅ | `CHIPS_F9_OK` | `test/contraste_oscuro_core_test.dart`: 33 passed; `flutter analyze lib/core test/contraste_oscuro_core_test.dart`: No issues found | ee7858e -> f2e166c |
| 2. AppTextField parameters | ✅ | `TEXTFIELD_F9_OK` | `test/app_text_field_test.dart`: 12 passed (the 3 existing tests unchanged); `flutter analyze lib/core/widgets/inputs test/app_text_field_test.dart`: No issues found | 887de62 -> 173947a |
| 3. AppBloqueError, AppInicial, vinculacionRevisionProvider | ✅ | `CORE_WIDGETS_F9_OK` | `test/app_bloque_error_test.dart` + `test/app_inicial_test.dart`: 24 passed. Import count 1, no `features/` import, no light-only `AppColors` text constant, `DASH04_GATES: PASS`. Full `flutter analyze`: No issues found | 5395d52 -> 320fed4 |

The final combined run of the 4 plan test files passed all 69 tests. The verifies ran from the worktree root, not from `/c/Trabajo/VetApp`.

RED gate: each `test(09-01)` commit failed to compile because the new members did not exist yet (`ColoresTema.acentoFuerte`, `readOnly`/`minLines`/`mostrarContador`, missing `app_bloque_error.dart`/`vinculacion_revision.dart`).

## TDD Gate Compliance

`test(...)` commits come before each `feat(...)` commit: ee7858e < f2e166c, 887de62 < 173947a, 5395d52 < 320fed4. No refactor commit was needed.

## Deviations from Plan

### Auto-fixed Issues

**1. [Rule 1 - Bug] Test built AppTheme at group-declaration time**
- **Found during:** Task 3 GREEN
- **Issue:** The RED version of `test/app_inicial_test.dart` read `AppTheme.light`/`AppTheme.dark` inside the `for` loop at group level. That runs before the test binding is initialized. google_fonts then failed to load Caprasimo, and 2 tests "did not complete".
- **Fix:** The loop now passes an `oscuro` flag, and the theme is built inside each `testWidgets`. Assertions are unchanged.
- **Files modified:** test/app_inicial_test.dart
- **Commit:** 320fed4

**2. Verify-script note (no code change):** The plan's verify commands pipe `flutter test` through other commands. When I first ran the Task 3 command without `set -o pipefail`, it printed `CORE_WIDGETS_F9_OK` even though 2 tests were failing (deviation 1). After the fix, I re-ran it with `pipefail`. The recorded evidence comes from that run.

The dark-mode AA checks for the two new chips are covered twice. The existing `_estadosLight` dark loop now includes them, and a dedicated group also checks the icons, AA and the dark tones (requested = `textSecondaryDark`, rejected label = cancelled label).

No `AppStatus` switch elsewhere in `lib/` needed new cases. `estado_cita_ui.dart` maps *to* `AppStatus` and does not switch over it.

## Known Stubs

None.

## Threat Flags

None. T-09-06 is mitigated: `AppBloqueError` only takes a `mensaje` string and never an exception object.

## Self-Check: PASSED

- All 5 created files and 5 modified files exist.
- Commits ee7858e, f2e166c, 887de62, 173947a, 5395d52 and 320fed4 are in `git log`.
