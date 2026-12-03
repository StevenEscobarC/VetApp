---
phase: 09-directorio-de-veterinarias
plan: 06
subsystem: appointments-requests
tags: [appointments, supabase, riverpod, tdd, DIR-05]
requires: [09-01, 09-02]
provides:
  - SolicitudCita + FranjaSolicitud (lib/features/appointments/domain/entities/solicitud_cita.dart)
  - CitaFailure.yaAtendida
  - SupabaseCitaRepository.entre() with estado=neq.solicitada
  - SupabaseCitaRepository.solicitudes() / aceptarSolicitud() / rechazarSolicitud()
  - solicitudesProvider, CitaActions.aceptarSolicitud / rechazarSolicitud
  - FakeCitaRepository parity (solicitudesData, errorSolicitudes/errorAceptar/errorRechazar, aceptadas, rechazadas, lecturasSolicitudes)
affects: [09-12 vet requests UI]
tech-stack:
  added: []
  patterns: [guarded direct update (.eq('estado','solicitada') + select('id')), refresh in finally]
key-files:
  created:
    - lib/features/appointments/domain/entities/solicitud_cita.dart
    - test/solicitud_cita_test.dart
    - test/solicitudes_providers_test.dart
  modified:
    - lib/features/appointments/domain/cita_failure.dart
    - lib/features/appointments/data/repositories/supabase_cita_repository.dart
    - lib/features/appointments/presentation/providers/citas_providers.dart
    - test/helpers/fake_citas.dart
    - test/supabase_cita_repository_test.dart
decisions:
  - "Requests are a separate SolicitudCita entity; EstadoCita.desdeValor('solicitada') still returns pendiente (test/cita_test.dart guard stays green)"
  - "Accept/reject use a guarded direct update; 0 rows -> CitaFailure('Esta solicitud ya fue atendida.', yaAtendida: true)"
  - "All CitaActions request refreshes (solicitudes, agenda, citasRevision, inicioRevision) run in finally so a yaAtendida failure still refreshes the list"
  - "Fake records a lecturasSolicitudes counter so provider tests can prove re-reads"
metrics:
  completed: 2026-12-02
  tasks: 3
  files: 8
---

# Phase 9 Plan 06: Vet-side request data Summary

Requests (`estado = 'solicitada'`) are now kept out of `entre()` in SQL, read via their own `solicitudes()` query into a `SolicitudCita` entity, accepted or rejected once through a guarded update (`.eq('estado','solicitada')`, 0 rows -> `yaAtendida`), and exposed to the vet UI through `solicitudesProvider` and `CitaActions` with Agenda, requests and Inicio refreshed.

## Tasks and evidence

| # | Task | RED commit | GREEN commit | Verify | Result |
|---|------|-----------|--------------|--------|--------|
| 1 | SolicitudCita entity and CitaFailure.yaAtendida | 15ff023 | c420905 | `flutter test test/solicitud_cita_test.dart test/cita_test.dart` -> 16 passed; grep `this.yaAtendida = false` ok; no `solicitada` in `enum EstadoCita`; `flutter analyze` (domain + test) No issues; printed `SOLICITUD_ENTIDAD_OK` | ✅ |
| 2 | entre() filter, solicitudes(), accept/reject in repository and fake (same commit) | e8c2ca1 | 4a43987 | `flutter test` supabase_cita_repository, agenda_screen, recordatorios_providers, inicio_providers, proximas_citas -> 89 passed; all greps ok; full `flutter analyze` No issues; printed `CITAS_SOLICITUD_REPO_OK` | ✅ |
| 3 | solicitudesProvider and CitaActions accept/reject with Inicio invalidation | 19cabfc | b2c910d | `flutter test` solicitudes_providers, supabase_cita_repository, solicitud_cita -> 46 passed; all greps ok; full `flutter analyze` No issues; printed `SOLICITUDES_PROVIDERS_OK` | ✅ |

The RED runs failed at compile time as expected: `yaAtendida` missing, `solicitudes`/`aceptarSolicitud`/`rechazarSolicitud` missing, and `solicitudesProvider` missing.

All verifies ran from the worktree root with `set -o pipefail`. The plan's `cd /c/Trabajo/VetApp` prefix was dropped because of worktree isolation.

## What was built

- `entre()` adds `.neq('estado', 'solicitada')` before the date bounds. The test checks `estado=neq.solicitada` plus both `fecha_hora` values through `queryParametersAll`. `proximas()` is pinned again at `in.(pendiente,confirmada)`.
- `solicitudes()` selects `id, fecha_hora, franja_preferida, motivo, created_at, veterinario_id`. It reuses the same FK embed hints as `_select` (`citas_cliente_misma_clinica_fkey`, `cita_mascotas_mascota_fkey`) and filters `.eq('estado','solicitada').order('created_at', ascending: true)`. Network errors are rethrown; anything else becomes `CitaFailure('No pudimos cargar las solicitudes.')`.
- `_actualizarSolicitud` mirrors `_actualizarFila` and adds the state guard. Its fallback messages depend on the caller: 'No pudimos aceptar/rechazar la solicitud. Inténtalo de nuevo.'
  - Accepting sends `{estado: pendiente|confirmada, fecha_hora: ISO UTC, veterinario_id, duracion_min}`.
  - Rejecting sends `{estado: cancelada, motivo_rechazo: blancoANull(motivo)}`.
  - LP004 still sets `limite` on the failure.
- `mensajeErrorCita` maps the two 09-03 trigger phrases. Both checks sit first in the '23514' branch.
- `FakeCitaRepository` implements the three new methods in the same commit as the repository. `entre()` stays range-only, with a comment explaining why.

## Deviations from Plan

None in behavior. Minor notes:
- **[Rule 3 - Blocking]** I removed `cd /c/Trabajo/VetApp` from the verify commands and ran them from the worktree root instead, as the orchestrator instructed.
- I added a `lecturasSolicitudes` counter to the fake, beyond the listed recorders, so the provider tests can prove the list is read again.
- `CitaActions` calls the four refresh steps through a private `_refrescarSolicitudes()`, and that call happens inside `finally`.
- Running `flutter test` regenerated the desktop plugin-registrant files and `dart format` reformatted two unrelated domain files. I restored those exact files with `git checkout -- <file>`, so none of it was committed.

## Known Stubs

None.

## Self-Check: PASSED

- FOUND: lib/features/appointments/domain/entities/solicitud_cita.dart, test/solicitud_cita_test.dart, test/solicitudes_providers_test.dart
- FOUND commits: 15ff023, c420905, e8c2ca1, 4a43987, 19cabfc, b2c910d
