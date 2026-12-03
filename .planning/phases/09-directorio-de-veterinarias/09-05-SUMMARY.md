---
phase: 09-directorio-de-veterinarias
plan: 05
subsystem: client-portal-data
tags: [client_portal, riverpod, supabase, rpc, tdd]
requires: ["09-01 (vinculacionRevisionProvider)", "09-02 (core helpers)"]
provides:
  - GrupoMisMascotas / ClinicaVinculada / MascotaCliente / CitaCliente
  - ResultadoVinculacion, VinculacionFailure (TipoVinculacion), PortalFailure
  - SupabasePortalClienteRepository (mis_mascotas, vincular_cliente, solicitar_cita)
  - portalClienteRepositoryProvider, misMascotasProvider, clinicasVinculadasProvider, portalActionsProvider
  - test/helpers/fake_portal_cliente.dart (FakePortalClienteRepository + portalOverrides)
affects: [09-11, 09-14, 09-15]
tech-stack:
  added: []
  patterns: [jsonb RPC mapped with Map.from, server result {ok:false} -> typed failure, finally-refresh actions]
key-files:
  created:
    - lib/features/client_portal/domain/mis_mascotas.dart
    - lib/features/client_portal/domain/resultado_vinculacion.dart
    - lib/features/client_portal/domain/vinculacion_failure.dart
    - lib/features/client_portal/domain/portal_failure.dart
    - lib/features/client_portal/data/repositories/supabase_portal_cliente_repository.dart
    - lib/features/client_portal/presentation/providers/portal_cliente_providers.dart
    - test/mis_mascotas_test.dart
    - test/supabase_portal_cliente_repository_test.dart
    - test/portal_cliente_providers_test.dart
    - test/helpers/fake_portal_cliente.dart
  modified: []
decisions:
  - "vincular: an unknown server motivo maps to the generic invalid copy; only 'bloqueado' maps to limite (T-09-02)"
  - "kMensajeSinConexionLectura is redeclared in the portal repository (same text as home) so client_portal never imports home/"
  - "solicitarCita error mapping: phrase list checked in order (most specific first) inside on PostgrestException; any other phrase -> kErrorSolicitar"
  - "Text fields from the RPC that are '' or blank become null (logo_path, raza, franja_preferida, motivo_rechazo)"
metrics:
  completed: 2026-12-02
  tasks: 3
  files: 10
---

# Phase 9 Plan 05: Client-portal data slice Summary

This plan adds the data layer of the owner's portal, tested on fakes:
- the Mis mascotas read model (clinic, pets, citas), with no clinical history, cobros, notes or photo (D-11);
- the linking result and its failures;
- the repository over the `mis_mascotas`, `vincular_cliente` and `solicitar_cita` RPCs, using the exact UI-SPEC copy;
- the providers and `PortalActions`;
- the fake that the later client screen tests use (09-11, 09-14, 09-15).

## Task evidence

| Task | Result | Marker | Tests | Commits (RED -> GREEN) |
|------|--------|--------|-------|------------------------|
| 1. Mis mascotas model, linking result and failures | ✅ | `PORTAL_DOMAIN_OK` | `test/mis_mascotas_test.dart`: 9 passed. No Flutter/Supabase import in `domain/`. The `TipoVinculacion` enum line matches. `flutter analyze lib/features/client_portal test/mis_mascotas_test.dart`: No issues found | aa7d591 -> a442bff |
| 2. SupabasePortalClienteRepository and fake | ✅ | `PORTAL_REPO_OK` | `test/supabase_portal_cliente_repository_test.dart`: 19 passed (MockClient). All 5 greps pass, and there is no `Supabase.instance`. Analyze: No issues found | d66bd48 -> d29d8ce |
| 3. Portal providers and PortalActions | ✅ | `PORTAL_PROVIDERS_OK` | The 3 plan test files together: 37 passed. All 3 provider greps pass, and nothing imports directory/home/appointments. Full `flutter analyze`: No issues found | 2c0eb3d -> 7178f1e |

Every verify ran from the worktree root with `set -o pipefail`. Each RED commit failed to compile because the files under test did not exist yet.

Behaviours covered by tests:
- `vincular` sends `{"p_codigo":"123456"}` and makes a single request, with no retries.
- A `{ok:false}` answer maps as follows:
  - `invalido` -> `kCodigoInvalido` / `invalido`;
  - `bloqueado` -> `kLimiteIntentos` / `limite`;
  - unknown motivo -> `kCodigoInvalido`.
- Other `vincular` failures: `SocketException` -> offline text / `sinConexion`; HTTP 400 -> `kErrorVincular` / `otro`.
- `solicitarCita` with `DateTime.utc(2026,12,11,2)` sends `p_fecha: '2026-12-10'`, the Bogotá day. A blank motivo is sent as `null`. Month and day are zero-padded.
- `solicitarCita` errors: the 3 server phrases map to their constants, any other phrase maps to `kErrorSolicitar`, and a network error gives the offline text.
- `misMascotasProvider` reloads when `vinculacionRevisionProvider` goes up.
- `clinicasVinculadasProvider` sorts 'Árbol' < 'Bosque' < 'zoo', and loading and error pass through.
- `PortalActions.vincular` increments the revision both on success and on failure, and rethrows the failure.
- `PortalActions.solicitar` invalidates `misMascotasProvider` both on success and on failure, and rethrows the failure.

## TDD Gate Compliance

Each `test(09-05)` commit comes before its `feat(09-05)` commit: aa7d591 < a442bff, d66bd48 < d29d8ce, 2c0eb3d < 7178f1e. No refactor commit was needed.

## Deviations from Plan

None. The plan was executed as written.

Notes:
- `edadEnAnios` copies the exact signature of `Mascota.edadEnAnios`, a getter on `DateTime.now()`. Mascota has no injectable `hoy`, so per the plan's fallback none was added.
- `flutter test` regenerated the desktop plugin registrants (linux/macos/windows). Those files were restored one by one and not committed.
- STATE.md and ROADMAP.md were not touched, as instructed.
- For consumers (09-14): `solicitarCita` applies `diaBogota(fecha)` as the plan says. The form must therefore pass a real instant inside the chosen Bogotá day, such as `deBogota(y,m,d,12)`. It must not pass a bare `DateTime.utc(y,m,d)` day value, because `diaBogota` would shift that to the previous day.

## Threat Flags

None. No new surface beyond the plan's threat model:
- T-09-01: the model has no PII fields.
- T-09-02: one call per submit, and an unknown motivo gives the generic copy.
- T-09-15 and T-09-16: only the pet id is sent, and errors map to fixed constants.

## Known Stubs

None.

## Self-Check: PASSED

All 10 created files exist, and the 6 task commits (aa7d591, a442bff, d66bd48, d29d8ce, 2c0eb3d, 7178f1e) are in `git log`.
