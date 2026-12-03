---
phase: 09-directorio-de-veterinarias
plan: 07
subsystem: clinic
tags: [clinic, directory, tdd, riverpod, supabase-rpc]
requires: [09-01]
provides:
  - Clinica.visibleEnDirectorio (default true) and Clinica.horario (blank -> null)
  - columnasClinica selects visible_en_directorio and horario
  - paramsActualizarClinica sends p_visible_en_directorio and p_horario (8-parameter actualizar_clinica of 09-03)
  - GuardarDatosClinica.call(visibleEnDirectorio:, horario:)
  - Datos de la clínica: Horario field, Directorio switch, read-only rendering for non-admins
affects: [09-03 SQL contract (8-parameter actualizar_clinica), directory detail (horario hidden when null)]
tech-stack:
  added: []
  patterns: [MergeSemantics switch row (cita_form_screen precedent), form-state switch saved with the form]
key-files:
  created: []
  modified:
    - lib/features/clinic/domain/clinica.dart
    - lib/features/clinic/data/repositories/supabase_clinica_repository.dart
    - lib/features/clinic/presentation/providers/datos_clinica_providers.dart
    - lib/features/clinic/presentation/screens/datos_clinica_screen.dart
    - test/helpers/fake_clinica.dart
    - test/clinica_contrato_test.dart
    - test/guardar_datos_clinica_test.dart
    - test/datos_clinica_screen_test.dart
decisions:
  - "copyWith adds horario with the same `horario ?? this.horario` pattern nit uses (no sentinel), as the contract says"
  - "The form sends the raw horario text; paramsActualizarClinica trims it and turns blank into null (blancoANull)"
  - "The switch row and the heading are shared private widgets (_FilaDirectorio, _TituloDirectorio) used by both _Formulario and _SoloLectura; the read-only view passes onChanged null"
  - "Read-only horario row label is 'Horario de atención' and appears only when horario is not null"
metrics:
  completed: 2026-12-02
  tasks: 2
  files: 8
---

# Phase 9 Plan 07: Directory visibility and schedule in Datos de la clínica Summary

The admin now controls two things in "Datos de la clínica" (D-05): whether the clinic appears in the directory, and an optional free-text schedule of up to 200 characters. Both are saved with "Guardar cambios" through the 8-parameter `actualizar_clinica`, which always receives `p_visible_en_directorio` and `p_horario`. Non-admin vets see the schedule and a disabled switch in `_SoloLectura`.

## Task evidence

| Task | Result | Marker | Tests | Commits (RED -> GREEN) |
|------|--------|--------|-------|------------------------|
| 1. Clinica fields, repository params, fake and provider pass-through | ✅ | `CLINICA_DIR_DATA_OK` | `clinica_contrato_test` + `guardar_datos_clinica_test` + `datos_clinica_screen_test`: 50 passed. Greps found `visible_en_directorio` and `'p_horario'` in the repository and `visibleEnDirectorio` in the fake. Full `flutter analyze`: No issues found | 3083190 -> 3362987 |
| 2. Horario field, Directorio switch and read-only rendering | ✅ | `DATOS_CLINICA_DIR_OK` | `datos_clinica_screen_test`: 30 passed (20 existing + 10 new). Greps found the copy strings, `mostrarContador: true` and `MergeSemantics`, and no `factur` text. Full `flutter analyze`: No issues found | 80c467d -> 0166660 |

The final combined run of the plan's 3 test files passed 60 tests. All verifies ran from the worktree root with `set -o pipefail`, not from `/c/Trabajo/VetApp`.

**DASH-04 gates** (`bash tool/dash04_gates.sh lib/features/clinic/presentation/screens/datos_clinica_screen.dart`): `DASH04_GATES: PASS`, with `EXENTOS: 1` from `SW-01: tematizado en app_theme.dart (08-02)`. That single hit is the new `Switch(value: valor, onChanged: onChanged)` at line 503. It is the justified exemption already recorded in 09-VALIDATION.md, with the same precedent as "A domicilio" in `cita_form_screen.dart`. The diff adds no `AppColors` lines. All new tones use `ColoresTema.textoTenue`.

**RED gates:**
- Task 1 failed to compile with `No named parameter with the name 'visibleEnDirectorio'`.
- Task 2 had 10 new failing cases while the 20 existing cases still passed.

## Behavior covered by the tests

- `desdeJson` without the keys gives `visibleEnDirectorio` true and `horario` null. `{'visible_en_directorio': false, 'horario': '  '}` gives false and null. `'Lun a vie'` is kept.
- `paramsActualizarClinica`:
  - always has 8 keys;
  - `p_horario` is trimmed (`'  '` and `''` become null, `' Lun a vie '` becomes `'Lun a vie'`);
  - the existing keys and values are unchanged.
- In the form:
  - the schedule field sits between Teléfono and NIT, with its helper, hint and `0/200` counter;
  - typing 230 characters stops at 200 and shows `200/200`;
  - the Directorio heading (a semantics header) comes after NIT and before "Guardar cambios".
- Toggling the switch does not call the repository. Saving records `visibleEnDirectorio: false` and the typed schedule. The off helper shows only when the switch is off.
- The switch row is a `MergeSemantics` node at least 48 high. Its label includes the switch text, and the node has a toggled state.
- A non-admin sees the schedule (or no row when it is null) and a disabled switch (`onChanged == null`) showing its value. They see no `AppTextField` and no "Guardar cambios".
- In `AppTheme.dark` the screen throws no exception, and the sub copy and off helper are drawn in `ColoresTema.textoTenue`, not `AppColors.textMuted`.

## TDD Gate Compliance

Each `test(09-07)` commit comes before its `feat(09-07)` commit: 3083190 < 3362987 and 80c467d < 0166660. No refactor commit was needed.

## Deviations from Plan

### Auto-fixed Issues

**1. [Rule 3 - Blocking] Existing test calls needed the new required parameter**
- **Found during:** Task 1 RED
- **Issue:** The contract makes `visibleEnDirectorio` required on `paramsActualizarClinica` and `GuardarDatosClinica.call`, so the existing calls in the two test files would no longer compile.
- **Fix:** Added `visibleEnDirectorio: true` to the 10 existing `call` sites and the 2 existing params helpers. The expected key set of the existing params test now includes the 2 new keys. No existing assertion was weakened.
- **Files modified:** test/guardar_datos_clinica_test.dart, test/clinica_contrato_test.dart
- **Commit:** 3083190

**2. [Rule 1 - Bug] Deprecated matcher in the new test**
- **Found during:** Task 2 verify
- **Issue:** `flutter analyze` reported `containsSemantics` as deprecated after v3.40, and `SemanticsFlag` is not reachable without `dart:ui`.
- **Fix:** The test now uses `isSemantics(hasToggledState: true, isToggled: true)`.
- **Files modified:** test/datos_clinica_screen_test.dart
- **Commit:** 0166660

## Known Stubs

None.

## Threat Flags

None. No new surface: T-09-19 is handled by the disabled switch in `_SoloLectura` plus the server's 42501, and T-09-20 by `maxLength: 200` with an enforced counter.

## Self-Check: PASSED

- Files exist: all 8 files in key-files.modified.
- Commits exist: 3083190, 3362987, 80c467d, 0166660.
- STATE.md and ROADMAP.md were not touched, as the orchestrator asked.
