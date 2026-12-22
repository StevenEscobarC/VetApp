---
phase: 09-directorio-de-veterinarias
plan: 22
subsystem: core-widgets, clinic
tags: [accessibility, semantics, contrast, dark-mode, gap-closure]
requires: ["09-16"]
provides:
  - "AppFilterChip announced as button with selected state"
  - "AppStatusChip cancelled/rejected label on onSurface in light and dark"
  - "Datos de la clínica secondary/muted text through ColoresTema"
affects:
  - lib/core/widgets/chips/app_filter_chip.dart (every filter chip: city, pet, franja, Pendiente/Confirmada, species, payment)
  - lib/core/widgets/status/app_status_chip.dart (every status chip in light mode)
tech-stack:
  added: []
  patterns:
    - "Semantics(button, selected, container) around a custom chip, no explicit label so the Text is read once"
    - "Theme built inside testWidgets (google_fonts must load inside a test zone)"
key-files:
  created: []
  modified:
    - lib/core/widgets/chips/app_filter_chip.dart
    - lib/core/widgets/status/app_status_chip.dart
    - lib/features/clinic/presentation/screens/datos_clinica_screen.dart
    - test/contraste_oscuro_core_test.dart
    - test/datos_clinica_screen_test.dart
decisions:
  - "Destructive status labels (Cancelada, No aceptada) use colorScheme.onSurface in both modes; destructive stays on the icon, tint and border"
  - "Filter chip semantics use isSemantics in tests (containsSemantics is deprecated after Flutter 3.40)"
metrics:
  duration: "~35 min"
  completed: 2026-12-21
  tasks: 2
  files: 5
---

# Phase 9 Plan 22: Core chips and Datos de la clínica contrast/semantics gap closure Summary

Filter chips now announce "button, selected" with their label once, the light 'Cancelada'/'No aceptada' labels moved from destructive red (~3.7:1) to `onSurface`, and Datos de la clínica reads every secondary/muted text and the plan-hint lock icon from `ColoresTema`, so it stays legible in dark mode. Closes brand audit W-02, W-10 and W-09.

## Tasks

| Task | Name | Commits | Files |
|------|------|---------|-------|
| 1 | Core chips: selected semantics (W-02) and light onSurface label (W-10) | 3114643 (RED), d87fac7 (GREEN) | test/contraste_oscuro_core_test.dart, lib/core/widgets/chips/app_filter_chip.dart, lib/core/widgets/status/app_status_chip.dart |
| 2 | Datos de la clínica theme-aware secondary and muted text (W-09) | ef2dd57 (RED), 4627f37 (GREEN) | test/datos_clinica_screen_test.dart, lib/features/clinic/presentation/screens/datos_clinica_screen.dart |

### Task 1 details
- `AppFilterChip`: `InkWell` wrapped in `Semantics(button: true, selected: selected, container: true)`. No `label:`, so the label is announced once. Visual unchanged.
- `AppStatusChip._tonos`: the light branch returns `(icono: color, texto: colorScheme.onSurface)` for `cancelled`/`rejected` and `(icono: color, texto: color)` for the rest. The doc comment now says destructive stays on the icon in both modes.
- Tests: the selected chip node has `isButton`, `hasSelectedState`, `isSelected`, `hasTapAction` and the label 'Bogotá'. The unselected chip has `hasSelectedState` with `isSelected: false`. In light mode, 'No aceptada'/'Cancelada' use `onSurface` (AA over `background`) and the icon stays `AppColors.destructive`. The existing light loop now expects `onSurface` for the two destructive statuses and the spec color for the rest. Dark-mode tests are unchanged and pass.
- RED: 4 failures (semantics test, 2 light loop rows, new W-10 test).

### Task 2 details
- Line 117 (read-only field labels) uses `ColoresTema.textoSecundario(context)`. Lines 149, 324, 334 and 549 (admin-only note, logo help, saved-hidden note, plan hint) and the line 542 lock icon use `ColoresTema.textoTenue(context)`. The icon lost `const`.
- The `AppColors` import stays because `destructive` (line 436) and `surfaceMuted` (line 589) are still used. Neither is in the audit list, and neither matches the gate grep.
- Tests: a new group pumps `DatosClinicaScreen` in dark and light, both for a non-admin (5 read-only labels plus the admin-only note) and for an admin on Gratis with a saved logo (logo help, saved-hidden note, plan hint text and lock icon). Dark must equal the `ColoresTema` value and differ from the light constant. Light must equal the old constant.
- RED: 2 failures (the two dark tests); the light tests passed as the plan requires.

## Verification

- CHIPS_GAPS_OK: plan command passed: 5 test files (106 tests) plus the greps. The first run's `flutter analyze` flagged 2 `containsSemantics` deprecation infos. They were fixed with `isSemantics` before the GREEN commit, and the re-run found no issues.
- DATOS_CLINICA_OSCURO_OK printed: 46 tests in `datos_clinica_screen_test.dart` + `guardar_datos_clinica_test.dart`, no light-only constants left, `DASH04_GATES: PASS`, and `flutter analyze` on the whole project found no issues.
- Full `flutter test`: **2153 passed, 0 failed**.
- `flutter analyze` (project): No issues found.

## VALIDATION rows (for 09-VALIDATION.md, Per-Task Verification Map)

| Task ID | Plan | Wave | Requirement | Threat Ref | Secure Behavior | Test Type | Automated Command | File Exists | Status |
|---------|------|------|-------------|------------|-----------------|-----------|-------------------|-------------|--------|
| 9-22-01 | 22 | 7 | DIR-02, DIR-05 | T-09-49 | Chip de filtro anuncia botón + seleccionado; 'No aceptada'/'Cancelada' con etiqueta onSurface en claro | widget | `flutter test test/contraste_oscuro_core_test.dart ...` -> CHIPS_GAPS_OK | ✅ ampliar | ✅ green (106 tests en los 5 archivos; analyze sin issues) |
| 9-22-02 | 22 | 7 | DIR-01, DIR-04 | T-09-49 | Datos de la clínica sin constantes solo-claro (incl. líneas previas a la Fase 9) | widget | `flutter test test/datos_clinica_screen_test.dart ...` -> DATOS_CLINICA_OSCURO_OK | ✅ ampliar | ✅ green (46 tests; DASH04_GATES: PASS; analyze sin issues) |

## Deviations from Plan

**1. [Rule 3 - Blocking] containsSemantics deprecated**
- **Found during:** Task 1 verify (`flutter analyze` reported 2 `deprecated_member_use` infos).
- **Fix:** the semantics test uses `isSemantics` with the same arguments.
- **Commit:** d87fac7

**2. [Rule 1 - Test bug] Theme built at declaration time**
- **Found during:** Task 2 RED. Building `AppTheme.dark` in the group's `for` loop loaded google_fonts outside a test zone, and the whole file failed to load.
- **Fix:** the theme is built inside each test with `tema()`. The saved-hidden note needs `logoPath` on the clinic, so the admin case sets it, like the existing 'logo guardado' test.
- **Commit:** ef2dd57 (fixed before the RED commit)

**3. [Rule 1] Existing light-mode status test updated**
- The light loop in `contraste_oscuro_core_test.dart` expected the destructive label color for 'Cancelada'/'No aceptada'. This is the behavior W-10 changes. The loop now expects `onSurface` for those two and the spec color for the rest, as the plan's Test 3 requires.

09-VALIDATION.md, STATE.md and ROADMAP.md were not edited, per the orchestrator's instruction.

## Known Stubs

None.

## Threat Flags

None. The changes are presentation-only, and the admin-only switch logic (T-09-19) is untouched. Its tests still pass.

## Self-Check: PASSED
- Files exist: all 5 modified files are present.
- Commits found: 3114643, d87fac7, ef2dd57, 4627f37.
