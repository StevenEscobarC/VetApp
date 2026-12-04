---
phase: 09-directorio-de-veterinarias
plan: 15
subsystem: client-portal / router
tags: [flutter, go_router, riverpod, shell, redirect]
requires: ["09-04", "09-05", "09-09", "09-11", "09-13", "09-14"]
provides:
  - "ClienteShell (3-tab NavigationBar: Veterinarias, Mis mascotas, Cuenta)"
  - "CuentaScreen (/cliente/cuenta)"
  - "clienteShellRoute + vincularRoute (cliente_routes.dart)"
  - "Client prefix redirect in both directions"
  - "clienteShellOverrides() spread into appUnderTest"
affects: ["09-16 (phase gate)", "09-17 (QA)"]
tech-stack:
  added: []
  patterns:
    - "Client composition root (cliente_routes.dart) may import directory and vaccination screens"
    - "Prefix rule `location == '/cliente' || location.startsWith('/cliente/')`, never a bare startsWith('/cliente')"
key-files:
  created:
    - lib/features/client_portal/presentation/cliente_shell.dart
    - lib/features/client_portal/presentation/cliente_routes.dart
    - lib/features/client_portal/presentation/screens/cuenta_screen.dart
    - test/cuenta_screen_test.dart
    - test/router_cliente_shell_test.dart
  modified:
    - lib/core/router/app_router.dart
    - test/helpers/fake_auth.dart
    - test/router_auth_offline_test.dart
    - test/barrido_auth_test.dart
    - test/widget_test.dart
  deleted:
    - lib/features/auth/presentation/screens/client_home_screen.dart
decisions:
  - "ClienteShell is a plain StatelessWidget (no AppShell reuse, no didUpdateWidget) so a CLIENTE never triggers miPlanProvider or inicioRevisionProvider"
  - "vincularRoute is registered before clienteShellRoute (top-level, full screen)"
  - "appUnderTest gains optional directorio/portal params so tests can swap the client fakes without duplicate overrides"
  - "Cuenta: hidden clinics (enDirectorio false) render as inert rows without chevron; loading shows an empty card; read error shows AppBloqueError with retry on misMascotasProvider"
metrics:
  duration: "~35 min"
  completed: 2026-12-03
  tasks: 2
  files: 11
---

# Phase 9 Plan 15: Client shell, Cuenta and client routes Summary

The CLIENTE account now lives in its own 3-tab app under `/cliente` (Veterinarias directory, Mis mascotas, Cuenta), with the redirect enforcing the exact `/cliente` prefix in both directions and the old `ClientHomeScreen` placeholder deleted.

## Tasks

| # | Task | RED | GREEN | Evidence |
|---|------|-----|-------|----------|
| 1 | CuentaScreen and ClienteShell | 71c1a56 | 7fb350a | `test/cuenta_screen_test.dart` 8/8; CUENTA_SHELL_OK (vet-provider grep, AppColors grep, DASH04_GATES: PASS, analyze clean) |
| 2 | Client routes, redirect, delete ClientHomeScreen | b6e09b6 | 8da6fa1 | 86/86 across the plan's test set (router_cliente_shell 16, auth_offline, equipo, barrido_auth, widget_test, 4 cross-shell, cuenta); grep for ClientHomeScreen empty; CLIENTE_ROUTER_OK |

Phase gates: `flutter analyze` No issues found; full `flutter test` 2147 tests, All tests passed.

## What was built

- `cliente_shell.dart`: NavigationBar with storefront/pets/person (outline/filled), `goBranch(i, initialLocation: i == current)` so re-tapping pops the branch to root.
- `cuenta_screen.dart`: profile card (AppInicial 56, name Body 600, email Label textoSecundario), "Veterinarias vinculadas" header, linked clinics A-Z from `clinicasVinculadasProvider` with dividers and 56 dp rows, empty text "Aún no tienes veterinarias vinculadas.", outline "Vincular con mi veterinario" (push `/cliente/vincular`), text "Cerrar sesión" (signOut, no dialog).
- `cliente_routes.dart`: `/cliente` (DirectorioScreen) -> `clinica/:id` -> `resenas`, `solicitar`; `/cliente/mascotas` -> `:id/carne` (`CarneScreen(soloLectura: true)`); `/cliente/cuenta`; top-level `/cliente/vincular`.
- `app_router.dart`: `rutaDeCliente = location == '/cliente' || location.startsWith('/cliente/')`; CLIENTE outside it -> `/cliente`; vet on it -> `/inicio`; `'/cliente'` removed from vetExitPaths; ClientHomeScreen route/import replaced.

## Deviations from Plan

1. **[Rule 3 - Blocking] router_auth_offline_test builds its own ProviderScope** (not appUnderTest), so it now spreads `clienteShellOverrides()`; otherwise landing on `/cliente` would hit `Supabase.instance` via the directory. Commit b6e09b6.
2. **[Rule 1 - Test bug] push does not change the reported URL** (`optionURLReflectsImperativeAPIs` is false), so the tab test asserts the pushed ClinicaDetalleScreen is visible instead of `/cliente/clinica/c1` as location. Fixed in the GREEN commit 8da6fa1 together with removing an unused import in barrido_auth_test.
3. **appUnderTest gains optional `directorio`/`portal` params** (passed to `clienteShellOverrides`) so tests can use custom fakes without duplicate provider overrides.
4. `test/router_equipo_test.dart` needed no change: it already uses appUnderTest and stays green.
5. The plan's verify commands `cd /c/Trabajo/VetApp`; they were run from the worktree root instead.

## Known Stubs

None.

## Threat Flags

None. T-09-36 (exact prefix + `/clientes` bounce test) and T-09-37 (carné route `soloLectura: true`, tested) mitigated; T-09-05 covered by `/agenda/solicitudes` and `/clientes` bounce tests for a CLIENTE.

## Follow-ups

- Branch pages (Cuenta, Mis mascotas) push `/cliente/clinica/:id`, which belongs to the Veterinarias branch; QA (09-17) should confirm the back behaviour on device.

## Self-Check: PASSED

- Files exist: cliente_shell.dart, cliente_routes.dart, cuenta_screen.dart, cuenta_screen_test.dart, router_cliente_shell_test.dart; client_home_screen.dart absent.
- Commits present: 71c1a56, 7fb350a, b6e09b6, 8da6fa1.
