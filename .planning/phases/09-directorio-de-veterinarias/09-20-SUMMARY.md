---
phase: 09-directorio-de-veterinarias
plan: 20
subsystem: client_portal
tags: [gap-closure, tdd, mis-mascotas, vinculacion, CR-02, WR-02, WR-05]
requires: ["09-16"]
provides:
  - "CitaCliente.rechazada from the server 'rechazada' key with legacy fallback"
  - "kVinculacionSaturada and the 'saturado' linking result as a limit"
  - "CitaClienteFila shows the confirmed hour once a request is accepted"
affects: ["09-23 (schema contract: citas[].rechazada, vincular_cliente motivo 'saturado')", "09-17"]
tech-stack:
  added: []
  patterns: ["optional server flag with legacy fallback (bool? + getter)"]
key-files:
  created:
    - test/cita_cliente_fila_test.dart
  modified:
    - lib/features/client_portal/domain/mis_mascotas.dart
    - lib/features/client_portal/data/repositories/supabase_portal_cliente_repository.dart
    - lib/features/client_portal/presentation/widgets/cita_cliente_fila.dart
    - test/mis_mascotas_test.dart
    - test/supabase_portal_cliente_repository_test.dart
decisions:
  - "CitaCliente.rechazada = server flag when present, else esSolicitud && estado == 'cancelada' (no regression before 09-23 is live)"
  - "'saturado' maps to TipoVinculacion.limite with its own copy; unknown motivos still map to kCodigoInvalido"
  - "Row shows the franja only for estado 'solicitada' or a real rejection; every other row shows dia · hora12"
metrics:
  completed: 2026-12-21
  tasks: 2
  files: 6
---

# Phase 9 Plan 20: Owner appointment hour, server rejection flag and saturado linking Summary

Accepted requests in "Mis mascotas" now show the clinic's confirmed day and hour instead of the requested franja (CR-02). "No aceptada" + "Motivo" comes from the server `rechazada` flag, with a fallback to the old rule when the key is missing (WR-02, client half). The new global linking lockout `motivo: 'saturado'` shows its own message and is treated as a limit (WR-05, client half).

## Tasks

| Task | Name | Commits | Gate |
|------|------|---------|------|
| 1 | CitaCliente.rechazada from the server + 'saturado' linking result | 94ad9bf (test, RED), bbd224c (feat, GREEN) | PORTAL_GAPS_DATA_OK |
| 2 | Accepted request shows the confirmed hour (CR-02) | 5c4e1e4 (test, RED), c58e0c4 (fix, GREEN) | CITA_FILA_HORA_OK |

## TDD Gate Compliance

- Task 1 RED: `test/supabase_portal_cliente_repository_test.dart` failed to compile (`Undefined name 'kVinculacionSaturada'`); the `rechazada:` constructor argument in `test/mis_mascotas_test.dart` was also undefined. GREEN after bbd224c (58 tests in the 4 verify files).
- Task 2 RED: 6 of 10 widget tests failed (accepted confirmada, accepted pendiente, accepted-then-cancelled, each in light and dark): `Found 0 widgets with text "Mañana, jue 03/12 · 10:30 a. m."`. The solicitada and rejected cases passed in RED by design: they guard behavior that must not change. GREEN after c58e0c4 (26 tests in the 2 verify files).

## Verification

- Task 1 verify: `flutter test test/mis_mascotas_test.dart test/supabase_portal_cliente_repository_test.dart test/mis_mascotas_screen_test.dart test/portal_cliente_providers_test.dart` (58 passed) + greps + scoped `flutter analyze` (No issues found) -> PORTAL_GAPS_DATA_OK.
- Task 2 verify: `flutter test test/cita_cliente_fila_test.dart test/mis_mascotas_screen_test.dart` (26 passed) + greps + `bash tool/dash04_gates.sh` (DASH04_GATES: PASS) + `flutter analyze` (No issues found) -> CITA_FILA_HORA_OK.
- Final gate: `flutter analyze` No issues found; full `flutter test`: 2162 passed, 0 failed (All tests passed!).
- The verify commands in the plan use `cd /c/Trabajo/VetApp`. They were run from the worktree root instead, so they checked this plan's changes.

## VALIDATION rows (paste into 09-VALIDATION.md, Per-Task Verification Map)

| Task ID | Plan | Wave | Requirement | Threat Ref | Secure Behavior | Test Type | Automated Command | File Exists | Status |
|---------|------|------|-------------|------------|-----------------|-----------|-------------------|-------------|--------|
| 9-20-01 | 20 | 7 | DIR-05, DIR-06 | T-09-47, T-09-02, T-09-15 | 'rechazada' del servidor con respaldo; 'saturado' como límite, motivos desconocidos siguen como inválido | unit (+ MockClient) | `flutter test test/mis_mascotas_test.dart test/supabase_portal_cliente_repository_test.dart test/mis_mascotas_screen_test.dart test/portal_cliente_providers_test.dart` -> PORTAL_GAPS_DATA_OK | ✅ | ✅ green (58 tests, 94ad9bf -> bbd224c) |
| 9-20-02 | 20 | 7 | DIR-05 | T-09-47 | Solicitud aceptada muestra la hora; franja solo en solicitada o rechazada | widget | `flutter test test/cita_cliente_fila_test.dart test/mis_mascotas_screen_test.dart` -> CITA_FILA_HORA_OK | ✅ (created) | ✅ green (26 tests, 5c4e1e4 -> c58e0c4) |

## Deviations from Plan

### Auto-fixed Issues

**1. [Rule 3 - Blocking] Theme built inside each widget test**
- **Found during:** Task 2 RED
- **Issue:** Building `AppTheme.light`/`AppTheme.dark` in the `for` list at `main()` load time failed with "Binding has not yet been initialized" (the theme loads fonts through the asset bundle).
- **Fix:** The loop iterates over a `bool oscuro` and `_pump` picks the theme inside the test.
- **Files modified:** test/cita_cliente_fila_test.dart (before the RED commit)

**2. [Rule 2 - Coverage] Extra assertions beyond the listed behaviors**
- `kVinculacionSaturada` is also pinned in the "constantes con el texto exacto" test. The 'saturado' case also asserts a single request (no retries, T-09-02).
- The accepted-then-cancelled widget test also checks that "No aceptada" is absent and that a stale `motivoRechazo` is not shown.

No other deviations. The 09-VALIDATION.md file was not edited, as the orchestrator instructed; the rows are above.

## Threat Model Coverage

- T-09-47: the hour comes from `fecha_hora` once accepted, and a rejection comes only from the server flag (with fallback). Covered by the Task 1 model tests and the Task 2 widget tests.
- T-09-02: 'saturado' is a limit, never "invalid code"; no retries. Covered by the repository test.
- T-09-15: unknown motivos still map to `kCodigoInvalido`. The existing 'vencido' test stays green.

## Known Stubs

None.

## Self-Check: PASSED

- Files exist: test/cita_cliente_fila_test.dart, mis_mascotas.dart, supabase_portal_cliente_repository.dart, cita_cliente_fila.dart.
- Commits exist: 94ad9bf, bbd224c, 5c4e1e4, c58e0c4.
