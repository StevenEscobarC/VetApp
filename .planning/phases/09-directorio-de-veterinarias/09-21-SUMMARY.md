---
phase: 09-directorio-de-veterinarias
plan: 21
subsystem: client_portal
tags: [gap-closure, router, go_router, accessibility, brand-audit]
requires: ["09-16"]
provides:
  - clienteRutasPantallaCompleta (top-level full-screen client routes)
  - Cuenta linked-clinic row as a single semantic button
affects:
  - lib/core/router/app_router.dart
  - lib/features/client_portal/presentation/cliente_routes.dart
  - lib/features/client_portal/presentation/screens/cuenta_screen.dart
tech-stack:
  added: []
  patterns:
    - Full-screen sub-routes as top-level GoRoutes listed before the shell route (same as vincularRoute and vacunacionRoutes)
    - Semantics(button, container) around InkWell rows; decorative icons under ExcludeSemantics
key-files:
  created: []
  modified:
    - lib/features/client_portal/presentation/cliente_routes.dart
    - lib/core/router/app_router.dart
    - lib/features/client_portal/presentation/screens/cuenta_screen.dart
    - test/router_cliente_shell_test.dart
    - test/cuenta_screen_test.dart
decisions:
  - Client sub-screens (detail, reviews, request form, carné) moved to top-level routes instead of a root navigator key with parentNavigatorKey
  - Redirect left unchanged; it matches the '/cliente/' prefix, so the moved routes stay CLIENTE-only
metrics:
  duration: ~35 min
  completed: 2026-12-21
  tasks: 2
  files: 5
---

# Phase 9 Plan 21: Full-screen client sub-routes and Cuenta row semantics Summary

The clinic detail, its reviews, the request form and the owner's carné now open as top-level routes over the client NavigationBar (brand W-01). The linked-clinic row in Cuenta is announced as one button, and its chevron is decorative and uses `ColoresTema.textoTenue` (brand W-05).

## Tasks

| Task | Name | Commits | Files |
|------|------|---------|-------|
| 1 | Full-screen client sub-routes outside the shell (W-01) | cf73488 (RED), 4354d6a (GREEN) | test/router_cliente_shell_test.dart, cliente_routes.dart, app_router.dart |
| 2 | Cuenta linked-clinic row as one button with a quiet chevron (W-05) | a42cd51 (RED), a259b9b (GREEN) | test/cuenta_screen_test.dart, cuenta_screen.dart |

### Task 1
- `clienteShellRoute` now holds only the three tab roots: `/cliente`, `/cliente/mascotas` and `/cliente/cuenta`.
- The new `final List<GoRoute> clienteRutasPantallaCompleta` holds `/cliente/clinica/:id` (with child routes `resenas` and `solicitar`) and `/cliente/mascotas/:id/carne` with `soloLectura: true`. That flag appears exactly once in the file.
- `app_router.dart` lists `...clienteRutasPantallaCompleta,` after `vincularRoute,` and before `clienteShellRoute,`, because the first matching route wins. The redirect is unchanged.
- No call sites changed. Every push from a tab root or from one of these routes targets another top-level route, so no shell page is duplicated (G5). The detail's `go('/cliente')` still works.
- Tests:
  - All four sub-screens render without `ClienteShell` or `NavigationBar`.
  - Back from a pushed sub-screen returns to the tab that pushed it, with the bar visible. This is checked from Veterinarias, Mis mascotas and Cuenta.
  - The vet redirect test now covers `/cliente/clinica/c1` and `/cliente/mascotas/m1/carne`.
  - The existing tab test was updated: after the clinic opens, the bar is hidden, and back brings it back.

### Task 2
- In `_FilaClinica`, when `enDirectorio` is true, the row is `Semantics(button: true, container: true, child: InkWell(...))`. The chevron is `ExcludeSemantics(child: Icon(Icons.chevron_right, color: ColoresTema.textoTenue(context)))`.
- The row for a clinic that is not in the directory is unchanged: a plain row with no chevron and no tap.

## VALIDATION rows (for 09-VALIDATION.md, Per-Task Verification Map)

| Task ID | Plan | Wave | Requirement | Threat Ref | Secure Behavior | Test Type | Automated Command | File Exists | Status |
|---------|------|------|-------------|------------|-----------------|-----------|-------------------|-------------|--------|
| 9-21-01 | 21 | 7 | DIR-04, DIR-05, DIR-06 | T-09-48, T-09-37 | Detalle, reseñas, solicitud y carné a pantalla completa; redirect intacto; carné solo lectura | widget (router) | `flutter test test/router_cliente_shell_test.dart ...` -> CLIENTE_PANTALLA_COMPLETA_OK | ✅ ampliado | ✅ green (47 tests in the 5 router files; CLIENTE_PANTALLA_COMPLETA_OK printed; analyze clean) |
| 9-21-02 | 21 | 7 | DIR-06 | — | Fila de clínica en Cuenta como un botón; chevron excluido y textoTenue | widget | `flutter test test/cuenta_screen_test.dart` -> CUENTA_FILA_OK | ✅ ampliado | ✅ green (12 tests; DASH04_GATES: PASS; CUENTA_FILA_OK printed) |

## Verification

- Task 1 verify: 47 of 47 tests passed across `router_cliente_shell_test`, `widget_test`, `router_auth_offline_test`, `router_vacunas_cross_shell_test` and `router_equipo_test`. The grep and route-order checks passed, scoped analyze was clean, and the run printed `CLIENTE_PANTALLA_COMPLETA_OK`. ✅
- Task 2 verify: 12 of 12 tests passed in `cuenta_screen_test`. The grep checks passed, `tool/dash04_gates.sh lib/features/client_portal` returned `DASH04_GATES: PASS`, `flutter analyze` reported no issues, and the run printed `CUENTA_FILA_OK`. ✅
- Plan gate: `flutter analyze` found no issues, and the full `flutter test` run passed with **2160 tests**. ✅
- RED gates: 8 router tests failed before the routes moved. 3 Cuenta tests failed before the semantics fix: the button flag and the light and dark chevron color. ✅

## Threat mitigations

- T-09-48: the redirect matches on the location prefix, and the vet tests on `/cliente/clinica/c1` and `/cliente/mascotas/m1/carne` confirm a redirect to `/inicio`.
- T-09-37: the moved carné route keeps `soloLectura: true`, which occurs exactly once (checked by grep), and the existing read-only test still passes.

## Deviations from Plan

**1. [Rule 1 - Bug] Updated the existing tab test that tapped the bar under the detail screen**
- **Found during:** Task 1 (RED)
- **Issue:** `las pestañas cambian de rama y re-tocar vuelve a la raíz` opened the detail screen and then tapped the bar's Veterinarias tab under it. Once the bar is covered, that tap cannot work.
- **Fix:** the test is now `... y el detalle tapa la barra`. It asserts the bar is absent under the detail screen and comes back after back navigation. Re-tapping an active tab to return to its root is still covered by the `ClienteShell` group in `cuenta_screen_test.dart`.
- **Commit:** cf73488

**2. [Rule 3 - Blocking] Replaced deprecated `containsSemantics` with `isSemantics`**
- **Found during:** Task 2 (GREEN). `flutter analyze` reported three `deprecated_member_use` infos, and the gate requires no issues.
- **Fix:** switched to `isSemantics`, which does partial matching in this Flutter version and is already used in `clinica_directorio_card_test.dart`. Included in a259b9b.

## Known Stubs

None.

## Self-Check: PASSED

- Files modified exist and are committed: cliente_routes.dart, app_router.dart, cuenta_screen.dart, router_cliente_shell_test.dart, cuenta_screen_test.dart.
- Commits present: cf73488, 4354d6a, a42cd51, a259b9b.
