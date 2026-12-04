---
phase: 09-directorio-de-veterinarias
plan: 13
subsystem: directory (client UI)
tags: [flutter, riverpod, go_router, reviews, directory, a11y]
requires: ["09-01", "09-02", "09-04", "09-09", "09-10"]
provides:
  - EstrellasCalificacion (read-only stars)
  - ResumenCalificacion
  - ResenaFila / MiResenaCard
  - ContactoFila
  - eliminarResenaConConfirmacion
  - ClinicaDetalleScreen (/cliente/clinica/:id)
  - ResenasScreen (/cliente/clinica/:id/resenas)
affects: ["09-15 (routes)"]
tech-stack:
  added: []
  patterns:
    - "Sticky bottom CTA as bottomNavigationBar (DecoratedBox top border + SafeArea + AppButton)"
    - "Paged list via NotificationListener<ScrollNotification> + extentAfter < 400"
key-files:
  created:
    - lib/features/directory/presentation/widgets/estrellas_calificacion.dart
    - lib/features/directory/presentation/widgets/resumen_calificacion.dart
    - lib/features/directory/presentation/widgets/resena_fila.dart
    - lib/features/directory/presentation/widgets/contacto_fila.dart
    - lib/features/directory/presentation/screens/clinica_detalle_screen.dart
    - lib/features/directory/presentation/screens/resenas_screen.dart
    - test/resena_widgets_test.dart
    - test/clinica_detalle_screen_test.dart
    - test/resenas_screen_test.dart
  modified: []
decisions:
  - "MiResenaCard ('Tu reseña' + Editar/Eliminar) lives in resena_fila.dart and is shared by the detail and the full list"
  - "ResenasScreen hides the summary block when the detail read fails (the reviews block fails alone); the list still renders"
  - "Section headings use Semantics(header, container: true) so the clinic name is not merged with the city line"
  - "Paging listens only to ScrollNotification (not ScrollMetricsNotification) so cargarMas never runs during layout"
metrics:
  duration: "~45 min"
  completed: "2026-12-03"
  tasks: 3
  files: 9
---

# Phase 9 Plan 13: Clinic detail and full reviews list Summary

The client can open a clinic's detail (header with 64px logo or initial, the server's rating, contact rows for call / WhatsApp / address / hours, my review first with Editar and Eliminar or an outline "Calificar", and up to 3 recent reviews with "Ver más"). A sticky "Agendar cita" bar goes to the request form when the client is linked and opens ContactarClinicaSheet when not. A separate screen lists all reviews, 20 per page, with recovery when a page fails.

## Tasks

| # | Task | Commits | Verify |
|---|------|---------|--------|
| 1 | EstrellasCalificacion, ResumenCalificacion, ResenaFila (+ delete dialog), ContactoFila | c152e6b (RED), cf21011 (GREEN) | ✅ RESENA_WIDGETS_OK (15 tests) |
| 2 | ClinicaDetalleScreen with sticky "Agendar cita" | 8ae9dae (RED), aa92c45 (GREEN) | ✅ DETALLE_OK (21 + 15 tests, analyze clean) |
| 3 | ResenasScreen (paged full list) | c3cb9e7 (RED), ad94e00 (GREEN) | ✅ RESENAS_LISTA_OK (9 + 21 tests, no "factur", no light-only AppColors, DASH04_GATES: PASS, full `flutter analyze` clean) |

Final gates:
- ✅ full `flutter test`: 2097 passed.
- ✅ full `flutter analyze`: no issues.
- ✅ `bash tool/dash04_gates.sh lib/features/directory`: PASS (0 exemptions).

## TDD Gate Compliance

Every task has a `test(09-13)` RED commit followed by a `feat(09-13)` GREEN commit. Each RED run failed at compile time because the widget or screen did not exist yet.

## Deviations from Plan

1. **[Rule 2 - a11y] Header semantics.** Without `container: true`, `Semantics(header: true)` merged the clinic name with the city line, giving the label "Clínica Sol\nBogotá". All three headings (name, Contacto, Reseñas) now use `container: true`.
2. **[Rule 3] Pull-to-refresh test.** The detail tests use an 800×2400 surface so every block is on screen. At that height the RefreshIndicator only arms after a drag longer than 25% of the viewport, so the test flings 1000px instead of 400px.
3. **Added `MiResenaCard`** (public, in resena_fila.dart). It is not in the plan's contract list. It avoids duplicating the "Tu reseña" card across the detail and the list.
4. **ResenasScreen when the detail fails:** the summary and my-review block are hidden and the paged list still renders. This follows "blocks fail alone" and avoids showing two identical error cards.

Otherwise the plan executed as written.

## Known Stubs

None. `/cliente/clinica/:id/solicitar` and `/cliente/clinica/:id/resenas` are registered as real routes in 09-15. The tests use stub routes.

## Threat Flags

None. The detail renders only whitelisted ClinicaDirectorio fields and the server's "Nombre I." author. Only my review (server `mi_resena`) gets Editar and Eliminar. Hidden and unknown ids show the same "ya no está en el directorio" state.

## Self-Check: PASSED

- All 9 created files exist.
- Commits c152e6b, cf21011, 8ae9dae, aa92c45, c3cb9e7 and ad94e00 are present in `git log`.
