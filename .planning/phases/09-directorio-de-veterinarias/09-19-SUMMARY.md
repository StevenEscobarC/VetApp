---
phase: 09-directorio-de-veterinarias
plan: 19
subsystem: appointments / team (vet side of requests)
tags: [flutter, supabase, postgrest, riverpod, gap-closure, brand, a11y]
requires: ["09-16"]
provides:
  - "SupabaseCitaRepository rethrows network errors from _actualizarSolicitud (accept/reject)"
  - "SupabaseCitaRepository(client, {reloj}) with solicitudes() filtered from the Bogotá start of today"
  - "citaRepositoryProvider wires reloj: ref.watch(clockProvider)"
  - "contarCitasAbiertas counts solicitada/pendiente/confirmada, mirroring retirar_miembro"
  - "ErrorEnLinea in textoSecundario; 'Aceptar solicitud' semantics header; Solicitudes empty icon in textoSecundario"
affects: ["09-23 (server half of WR-03)", "09-17 (QA)"]
tech-stack:
  added: []
  patterns:
    - "Injectable reloj on a repository (named optional constructor arg, default DateTime.now) instead of changing method signatures"
    - "Request mutations follow the same network-rethrow rule as reads: catch (e) { if (esErrorDeRed(e)) rethrow; throw generic; }"
key-files:
  created:
    - test/supabase_team_repository_test.dart
  modified:
    - lib/features/appointments/data/repositories/supabase_cita_repository.dart
    - lib/features/appointments/presentation/providers/citas_providers.dart
    - lib/features/team/data/repositories/supabase_team_repository.dart
    - lib/features/appointments/presentation/widgets/aceptar_solicitud_sheet.dart
    - lib/features/appointments/presentation/screens/solicitudes_screen.dart
    - test/supabase_cita_repository_test.dart
    - test/aceptar_rechazar_solicitud_test.dart
    - test/solicitudes_screen_test.dart
decisions:
  - "WR-03 client half: filter fecha_hora >= start of today in Bogotá (no server expiry job); a request's fecha_hora is the 09:00/14:00 Bogotá placeholder of its preferred day, so today's requests stay visible"
  - "The 'today' boundary is computed once per solicitudes() call from the injected reloj (clockProvider in the app)"
  - "Accept title uses Semantics(header: true, container: true) so it is its own semantics node"
  - "Solicitudes RefreshIndicator spinner keeps scheme.primary (out of W-08 scope, same as every other list screen)"
metrics:
  duration: "~40 min"
  completed: "2026-12-21"
  tasks: 2
  files: 9
---

# Phase 9 Plan 19: Vet request flow gap closure (WR-01, WR-03 client, WR-07, W-06..W-08) Summary

Accept/reject now rethrow network errors so the sheets show the offline copy, the vet's Solicitudes list only asks PostgREST for requests from the Bogotá start of today (injectable `reloj` wired to `clockProvider`), the team pre-count before removing a member includes `solicitada`, and the request sheets/empty state meet the brand contrast and header rules.

## Tasks

| Task | Name | RED commit | GREEN commit |
|------|------|------------|--------------|
| 1 | Repository fixes: network rethrow (WR-01), live requests only (WR-03 client), team pre-count with 'solicitada' (WR-07) | f474840 | 8a45e15 |
| 2 | Sheet and Solicitudes brand fixes (W-06, W-07, W-08) and the offline sheet test (WR-01) | b383c71 | c409a34 |

### Task 1
- `_actualizarSolicitud` final catch is now `catch (e) { if (esErrorDeRed(e)) rethrow; throw CitaFailure(generico); }`; doc comment says network errors are rethrown for the sheet.
- `SupabaseCitaRepository(this._client, {DateTime Function()? reloj})`; `solicitudes()` adds `.gte('fecha_hora', deBogota(hoy...).toIso8601String())` with `hoy = diaBogota(_reloj())`. Doc comment explains expired requests are hidden and the server cap ignores them after 09-23.
- `citaRepositoryProvider` passes `reloj: ref.watch(clockProvider)`.
- `contarCitasAbiertas` filters `['solicitada', 'pendiente', 'confirmada']`; doc comment ties it to `retirar_miembro`.
- Tests: SocketException rethrown untouched on accept and reject (and `esErrorDeRed` is true); 400 JSON still CitaFailure; unexpected non-network error still the generic CitaFailure for both; `reloj = 2026-12-03T03:00Z` sends `fecha_hora=gte.2026-12-02T05:00:00.000Z` with `estado=eq.solicitada`; new `test/supabase_team_repository_test.dart` checks `estado=in.(solicitada,pendiente,confirmada)`, the `fecha_hora=gte.` filter and the returned count.

### Task 2
- `ErrorEnLinea` icon and text use `ColoresTema.textoSecundario(context)`; doc comment notes red is reserved for `AppButton.destructive` (E-4/I-01). The reject sheet reuses it, so it is fixed without being edited.
- 'Aceptar solicitud' wrapped in `Semantics(header: true, container: true)`.
- Solicitudes empty-state `Icons.inbox_outlined` uses `ColoresTema.textoSecundario(context)`; the now unused `scheme` local in `_SinSolicitudes` was removed.
- Tests: offline accept/reject sheets show `textoSinConexionSolicitud` and not the generic copy; inline error colors equal textoSecundario (accept light + dark, reject dark) and differ from `colorScheme.error`; accept title `isSemantics(isHeader: true, label: 'Aceptar solicitud')`; empty-state icon color equals textoSecundario in light and dark.

## Verification

- Task 1 gate (run from the worktree root, not the main repo path in the plan): plan tests 56/56 passed, awk/grep checks passed, scoped `flutter analyze` "No issues found!", `CITAS_TEAM_GAPS_OK` printed.
- Task 2 gate: `flutter test test/aceptar_rechazar_solicitud_test.dart test/solicitudes_screen_test.dart test/agenda_screen_test.dart` 63/63 passed; `colorScheme.error` absent from the accept sheet; `Semantics(` present; `tool/dash04_gates.sh` on the three files -> `DASH04_GATES: PASS`; full `flutter analyze` "No issues found!". The literal `! grep -nE "color: scheme\.primary"` check does not pass (see Deviations), so `SOLICITUDES_BRAND_OK` was not printed by the literal command.
- Full suite: `flutter test` -> 2162 tests, "All tests passed!" (exit 0).
- `git checkout -- linux macos windows` run after each flutter invocation; no generated files left.

## VALIDATION rows (for 09-VALIDATION.md, Per-Task Verification Map)

| Task ID | Plan | Wave | Requirement | Threat Ref | Secure Behavior | Test Type | Automated Command | File Exists | Status |
|---------|------|------|-------------|------------|-----------------|-----------|-------------------|-------------|--------|
| 9-19-01 | 19 | 7 | DIR-05 | T-09-45, T-09-46 | Red relanzada en aceptar/rechazar; solicitudes desde el inicio de hoy en Bogotá; conteo de equipo con 'solicitada' | unit (MockClient) | `flutter test test/supabase_cita_repository_test.dart test/supabase_team_repository_test.dart test/solicitudes_providers_test.dart test/team_actions_test.dart` -> CITAS_TEAM_GAPS_OK | ✅ ampliado / ✅ creado (team) | ✅ green (56/56, CITAS_TEAM_GAPS_OK) |
| 9-19-02 | 19 | 7 | DIR-05 | T-09-05 | Texto sin conexión en las hojas; error en línea y vacío con textoSecundario; título como encabezado | widget | `flutter test test/aceptar_rechazar_solicitud_test.dart test/solicitudes_screen_test.dart test/agenda_screen_test.dart` -> SOLICITUDES_BRAND_OK | ✅ ampliado | ✅ green (63/63, DASH04 PASS, analyze limpio); ❌ grep literal `color: scheme\.primary` por el spinner del RefreshIndicator (fuera de W-08) |

## Deviations from Plan

### Gate wording

**1. [Gate scope] `! grep -nE "color: scheme\.primary"` on solicitudes_screen.dart is broader than W-08**
- **Found during:** Task 2 verify.
- **Issue:** besides the empty-state icon (W-08, fixed), the screen's `RefreshIndicator` uses `color: scheme.primary` (line ~71) for the pull-to-refresh spinner. The brand audit W-08 names only the empty icon (lines 146-150), and every other list screen uses `colorScheme.primary` for the spinner, so changing it would be out of scope.
- **Action:** left the spinner unchanged; verified W-08 with the new widget tests (icon color equals textoSecundario in light and dark). The literal grep fails on that one line; every other check in the gate passes.

**2. [Test note] Offline sheet tests were green before the fix**
- **Found during:** Task 2 RED.
- **Issue:** `FakeCitaRepository` already had `errorAceptar`/`errorRechazar` (`Object?`) and the sheets already mapped `esErrorDeRed(e)` to `textoSinConexionSolicitud`, so the two sheet-level offline tests passed in RED. The real WR-01 bug was in the repository and is covered by the failing-then-passing MockClient tests of Task 1. `test/helpers/fake_citas.dart` needed no change and was not edited.

**3. [Path] Plan verify commands `cd /c/Trabajo/VetApp`**
- All gates were run from the worktree root instead, so they test this branch's code.

Otherwise the plan executed as written. No live DB, no secrets, no STATE/ROADMAP/09-VALIDATION edits.

## Known Stubs

None.

## Threat Flags

None. T-09-45 and T-09-46 mitigations are in place and tested; T-09-05 is unchanged (RLS and triggers untouched).

## TDD Gate Compliance

- Task 1: `test(09-19)` f474840 (compile failure on `reloj` + team filter assertion) -> `fix(09-19)` 8a45e15.
- Task 2: `test(09-19)` b383c71 (6 failing: W-06 x3, W-07, W-08 x2) -> `fix(09-19)` c409a34.
- GREEN commits use `fix` (gap closure of review findings), not `feat`.

## Self-Check: PASSED

- Files exist: test/supabase_team_repository_test.dart, all modified files listed above.
- Commits exist: f474840, 8a45e15, b383c71, c409a34.
