---
phase: 09-directorio-de-veterinarias
plan: 11
subsystem: client-portal-ui
tags: [client_portal, vaccination, carne, riverpod, tdd]
requires: ["09-01", "09-02", "09-05 (misMascotasProvider, PortalFailure, FakePortalClienteRepository)"]
provides:
  - "CarneScreen(soloLectura:) and DosisCard(soloLectura:)"
  - "compartirCarnePdf(WidgetRef, Carne) shared helper"
  - "MisMascotasScreen, GrupoClinica, MascotaClienteCard, CitaClienteFila, estadoClienteUi"
affects: [09-15 (wires /cliente/mascotas and /cliente/mascotas/:id/carne)]
tech-stack:
  added: []
  patterns: [explicit read-only flag instead of plan providers on client screens, four-way async branch (error-without-data, skeleton, empty, rows)]
key-files:
  created:
    - lib/features/client_portal/presentation/screens/mis_mascotas_screen.dart
    - lib/features/client_portal/presentation/widgets/grupo_clinica.dart
    - lib/features/client_portal/presentation/widgets/mascota_cliente_card.dart
    - lib/features/client_portal/presentation/widgets/cita_cliente_fila.dart
    - test/mis_mascotas_screen_test.dart
  modified:
    - lib/features/vaccination/presentation/screens/carne_screen.dart
    - lib/features/vaccination/presentation/widgets/dosis_card.dart
    - lib/features/vaccination/presentation/widgets/compartir_carne_sheet.dart
    - lib/features/vaccination/presentation/providers/carne_pdf_providers.dart
    - test/carne_screen_test.dart
decisions:
  - "compartirCarnePdf propagates VacunaFailure/ConsultaFailure; each caller (sheet, read-only carné) shows its own snackbar"
  - "In soloLectura, CarneScreen never watches puedeEscribirProvider (owner never reads plan providers)"
  - "A solicitud with no franja shows the day alone; a non-request row always shows hora12"
  - "'Ver carné' link color comes from the theme's textButtonTheme foreground (primaryText light / primaryHover dark) so no AppColors constant is used"
metrics:
  completed: 2026-12-02
  tasks: 2
  files: 10
---

# Phase 9 Plan 11: Mis mascotas and read-only carné Summary

This plan adds the owner's "Mis mascotas" tab and a read-only mode for the carné:
- Mis mascotas groups the linked pets by clinic (A-Z), with upcoming citas and the status of each request.
- `CarneScreen(soloLectura: true)` removes every write action. Its "Compartir carné" button generates and shares the PDF directly through the new shared `compartirCarnePdf` helper. It never opens the share sheet, which would create or rotate the public link.

## Task evidence

| Task | Result | Marker | Evidence | Commits (RED -> GREEN) |
|------|--------|--------|----------|------------------------|
| 1. CarneScreen soloLectura with direct PDF sharing | ✅ | `CARNE_SOLO_LECTURA_OK` | RED: `carne_screen_test.dart` failed to compile (no named parameter `soloLectura`). GREEN: `carne_screen_test.dart` + `compartir_carne_sheet_test.dart` + `carne_pdf_service_test.dart`, 47 passed, including the 3 new cases. The 4 greps pass. `flutter analyze lib/features/vaccination test/carne_screen_test.dart`: No issues found | c9bb2e5 -> 6913724 |
| 2. Mis mascotas screen, groups, pet cards and cita rows | ✅ | `MIS_MASCOTAS_OK` | RED: `mis_mascotas_screen_test.dart` failed to compile (no `MisMascotasScreen`). GREEN: 16 passed. All greps pass: copy, `AppStatus.rejected`/`requested`, no plan providers, no light-only `AppColors` text constants, no "factur". `tool/dash04_gates.sh`: `DASH04_GATES: PASS` (EXENTOS: 0). Full `flutter analyze`: No issues found | 5326e9f -> d8adb8e |

Every verify ran from the worktree root with `set -o pipefail`. Only the plan's own tests and `flutter analyze` were run, as instructed.

### Behaviours covered by tests

**Read-only carné (`group('soloLectura (dueño)')`):**
- There is no "Registrar dosis", no lock icon, no `PopupMenuButton` and no "Más acciones" button. Vaccine cards, dosis chips and "Venció hace 12 días" still render.
- "Compartir carné" calls the fake `CarnePdfService.generar` once and the fake `compartirPdf` once, with `Carne_Luna_2026-10-02.pdf`. No `BottomSheet` opens.
- `enlaceCarneProvider('m-1')` is overridden to flag any read and throw. It is never read, and the repository logs no `enlaceCarne` call.
- With `abrirCompartir: true`, no sheet opens.
- The harness has no plan overrides, which proves the owner mode never reads the plan.
- All existing vet-side cases stay green: share sheet, padlock, Registrar dosis and anular.

**Mis mascotas:**
- Groups sort A-Z ignoring accents: 'Clínica Árbol' comes before 'Veterinaria Zeta'.
- Pet cards:
  - show "Perro · 3 años";
  - "Ver carné" navigates to `/cliente/mascotas/m-luna/carne`;
  - there is no edit icon or menu;
  - a pet with an unknown age shows the species only.
- "Ver veterinaria" appears only when `enDirectorio` is true, goes to `/cliente/clinica/k-1`, and the city line shows.
- Cita rows:
  - **Solicitada:** `encabezadoDia + ' · Tarde'` and the "Solicitada" chip, with no "a. m."/"p. m.".
  - **Confirmada:** `encabezadoDia + ' · ' + hora12` and the "Confirmada" chip. Tapping the row does nothing.
  - **Rejected:** the "No aceptada" chip. "Motivo: Sin agenda ese día" shows only when a reason was given.
- A group without citas shows the empty line. "Agendar cita" appears only for directory clinics and goes to `/cliente/clinica/k-1/solicitar`.
- A group without pets shows "Tu veterinario aún no ha registrado mascotas a tu nombre."
- Empty state:
  - the exact copy;
  - "Vincular con mi veterinario" pushes `/cliente/vincular`;
  - "Buscar veterinarias" goes to `/cliente`;
  - there is no "Vincular otra veterinaria" button.
- With groups, "Vincular otra veterinaria" pushes `/cliente/vincular`.
- Loading shows a 160x20 bar (`Key('esqueleto-grupo')`) and 2 pet skeletons.
- Errors:
  - `PortalFailure(kErrorMisMascotas)` shows an `AppBloqueError` with `error_outline`, and "Reintentar" reads the data again;
  - an offline failure shows `wifi_off` and the offline text.
- Pull-to-refresh reads the data again.
- `AppTheme.dark` renders with no exception.

## TDD Gate Compliance

Each `test(09-11)` commit comes before its `feat(09-11)` commit: c9bb2e5 < 6913724 and 5326e9f < d8adb8e. No refactor commit was needed.

## Deviations from Plan

**1. [Rule 1 - Test bug] Two Mis mascotas test cases were fixed during GREEN**
- **Found during:** Task 2, GREEN.
- **Issue:**
  - The empty-state case used `pageBack()` on a stub route that has no AppBar.
  - The pull-to-refresh drag (400 px) did not arm the `RefreshIndicator` in the 3000 px-tall test view, because arming needs a quarter of the viewport.
- **Fix:**
  - The empty-state navigation is split into two cases ("Vincular" push and "Buscar" go).
  - The drag is now 1500 px, with a comment.
- **Files modified:** `test/mis_mascotas_screen_test.dart`, committed with d8adb8e.

Other notes:
- `dart format` touched 4 unrelated vaccination files and `flutter test` regenerated the desktop plugin registrants. All of these were restored one by one and not committed.
- STATE.md and ROADMAP.md were not touched, as instructed.
- The routes `/cliente/mascotas` and `/cliente/mascotas/:id/carne` are not wired yet. That is 09-15's job; the tests use their own GoRouter.

## Known Stubs

None. In read-only mode, the carné's empty state ("Sin vacunas registradas") keeps its existing Phase 5 copy, which invites the user to register a dose. UI-SPEC §8.4 says the carné keeps its existing copy, so it was left unchanged. It could be reworded for the owner in a later polish pass.

## Threat Flags

None. No new surface beyond the plan's threat model:
- **T-09-28 and T-09-29:** tested with `enlaceCarneProvider` overridden to throw. `obtener_o_crear_enlace_carne` is never reached in read-only mode.
- **T-09-01:** the screens render only fields of the read model.

## Self-Check: PASSED

- All 4 created source files and the new test file exist.
- The 4 commits (c9bb2e5, 6913724, 5326e9f, d8adb8e) are in `git log`.
