---
phase: 09-directorio-de-veterinarias
plan: 18
subsystem: directory
tags: [gap-closure, reviews, pagination, tdd, ui-spec]
requires: ["09-16"]
provides:
  - "Review pagination cursor on (actualizadaEn, id), the server's ORDER BY"
  - "Client pre-check of comment length by code points"
  - "resenasRecientesProvider: the detail's reviews block fails on its own"
  - "'Ver más' with text then a 20px chevron outside semantics"
affects:
  - lib/features/directory/presentation/providers/directorio_providers.dart
  - lib/features/directory/presentation/widgets/resena_sheet.dart
  - lib/features/directory/presentation/screens/clinica_detalle_screen.dart
tech-stack:
  added: []
  patterns:
    - "Separate FutureProvider per screen block so a block fails alone (UI-SPEC 3.4)"
    - "GrupoClinica chevron pattern: AppButton.contenido Row(Text, ExcludeSemantics(Icon 20))"
key-files:
  created:
    - .planning/phases/09-directorio-de-veterinarias/09-18-SUMMARY.md
  modified:
    - lib/features/directory/presentation/providers/directorio_providers.dart
    - lib/features/directory/presentation/widgets/resena_sheet.dart
    - lib/features/directory/presentation/screens/clinica_detalle_screen.dart
    - test/directorio_providers_test.dart
    - test/resena_sheet_test.dart
    - test/clinica_detalle_screen_test.dart
    - test/helpers/fake_directorio.dart
decisions:
  - "Cursor for 'Ver todas' is (actualizadaEn, id), the same columns as resenas_clinica ORDER BY (updated_at desc, id desc)"
  - "Over-long comments are stopped client-side by runes.length > 500; the server char_length check stays the authority"
  - "Recent reviews on the detail come from resenasRecientesProvider (resenas_clinica, limit 4, mine filtered, max 3), not from DetalleClinica.recientes"
  - "Reviews error block shows the offline text when sinConexion, otherwise the fixed 'No pudimos cargar las reseñas.'"
metrics:
  duration: "~35 min"
  completed: 2026-12-21
  tasks: 2
  files: 7
  tests_total: 2158
---

# Phase 9 Plan 18: Directory review gaps (CR-01, IN-02, W-03, W-04) Summary

"Ver todas" now pages on (updated_at, id) so an edited review at a page boundary no longer hides later reviews; comments over 500 code points stop in the sheet with an inline message; the clinic detail loads its recent reviews through its own provider so a failure there shows only a block error under the "Reseñas" header; and "Ver más" reads text then chevron.

## Tasks

| Task | Name | RED commit | GREEN commit |
|------|------|------------|--------------|
| 1 | Review cursor on actualizadaEn (CR-01) and comment length by code points (IN-02) | feca38c | 293ff39 |
| 2 | Detail reviews block fails on its own (W-03) and "Ver más" chevron after the text (W-04) | 5fae2d8 | 8d07014 |

### Task 1

- `ResenasClinicaNotifier.cargarMas` sends `antes: ultima?.actualizadaEn` (plus `antesId: ultima?.id`). The class doc now says the cursor is (updated_at, id), matching `resenas_clinica`.
- `_guardar()` in `resena_sheet.dart` checks `comentario.runes.length > _maxComentario` before calling the actions and shows "Tu comentario es muy largo. Acórtalo un poco." inline. The counter (`maxLength`, graphemes) is unchanged.
- The fake already recorded each page (`paginas`), so no new recording field was needed.
- New tests: the edited boundary review (creadaEn T0, actualizadaEn T0 + 3 days) sends actualizadaEn; the unedited boundary sends the same timestamp; 499 'a' plus the Colombian flag (500 graphemes, 501 runes) is stopped with no `guardar` call; 500 plain runes still save. The old cursor test now asserts `actualizadaEn`.

### Task 2

- `resenasRecientesProvider` (`FutureProvider.autoDispose.family<List<Resena>, String>`) calls `resenas(clinicaId, limite: 4)`, drops `esMia`, keeps at most 3, and rereads on resume. `ResenaActions._invalidar` invalidates it in the `finally` path.
- `ClinicaDetalleScreen` renders a private `_ResenasRecientes` block from that provider: data shows the existing `AppCard(ResenaFila)` rows; loading shows 2 skeleton review cards (`_EsqueletoResenas`, same primitives as `_Esqueleto`); error shows `AppBloqueError` with Reintentar that invalidates the provider. Header, "Tu reseña" / "Calificar" and "Ver más" stay driven by the detail. `_refrescar` invalidates both providers.
- "Ver más" uses `contenido: Row(Text('Ver más'), ExcludeSemantics(Icon(chevron_right, size: 20)))`.
- `FakeDirectorioRepository.errorResenas` (default `null`) fails only `resenas()`. The screen test helper `_repo` now seeds `resenasPorClinica` with mine plus the recent reviews, like the server.
- New tests: block error with the header, summary, contact, Calificar and Agendar cita visible and no full-screen error; offline text in the block; Reintentar re-requests and shows the 3 other reviews with mine only once; chevron after the text, 20px, inside `ExcludeSemantics`, tap pushes the list route; provider asks 4 and returns 3 without mine; provider error stays an error; guardar and borrar reread the provider.

## Verification

- `RESENAS_CURSOR_OK` printed (Task 1 verify, run from the worktree root instead of `/c/Trabajo/VetApp`).
- `DETALLE_GAPS_OK` printed (Task 2 verify, includes `DASH04_GATES: PASS` on `lib/features/directory` and full `flutter analyze`).
- `flutter analyze`: No issues found.
- Full `flutter test`: 2158 passed, 0 failed.

## VALIDATION rows (for 09-VALIDATION.md, Per-Task Verification Map)

| Task ID | Plan | Wave | Requirement | Threat Ref | Secure Behavior | Test Type | Automated Command | File Exists | Status |
|---------|------|------|-------------|------------|-----------------|-----------|-------------------|-------------|--------|
| 9-18-01 | 18 | 7 | REV-01, REV-03 | T-09-43, T-09-44 | Cursor (actualizadaEn, id) igual al ORDER BY del servidor; comentario > 500 runes se detiene en la hoja | unit (providers) + widget | `flutter test test/directorio_providers_test.dart test/resena_sheet_test.dart` -> RESENAS_CURSOR_OK | ✅ ampliado | ✅ green (RED feca38c, GREEN 293ff39; RESENAS_CURSOR_OK printed) |
| 9-18-02 | 18 | 7 | DIR-04, REV-03 | T-09-03 | Bloque de reseñas falla solo con encabezado visible; mi reseña nunca dos veces; "Ver más" texto + chevron | widget | `flutter test test/clinica_detalle_screen_test.dart test/directorio_providers_test.dart test/resenas_screen_test.dart` -> DETALLE_GAPS_OK | ✅ ampliado | ✅ green (RED 5fae2d8, GREEN 8d07014; DETALLE_GAPS_OK printed, 53 tests in the three files) |

## Deviations from Plan

### Auto-fixed Issues

**1. [Rule 1 - Bug] Offline text in the reviews block**
- **Found during:** Task 2
- **Issue:** The plan said `AppBloqueError` shows the offline text "by its own rule" when `offline: true`. It does not: `AppBloqueError` always renders `mensaje` and only switches the icon to `wifi_off`. Passing the fixed text would have hidden the offline message that the plan's Test 2 requires.
- **Fix:** `mensaje` is `e.message` when `e is DirectorioFailure && e.sinConexion`, otherwise the fixed 'No pudimos cargar las reseñas.' (same approach as the detail's own error block).
- **Files modified:** lib/features/directory/presentation/screens/clinica_detalle_screen.dart
- **Commit:** 8d07014

**2. [Rule 3 - Blocking] Verify commands run from the worktree**
- The plan's verify blocks start with `cd /c/Trabajo/VetApp` (main checkout). They were run with the same commands from the worktree root so they test this branch.

### Notes

- Extra provider tests for `resenasRecientesProvider` were added to `test/directorio_providers_test.dart` (listed in the plan's `files_modified`).
- The loading skeleton of the reviews block (`ValueKey('resenas-esqueleto')`) has no dedicated widget test: the fake's `bloqueo` blocks the detail too, so the state is not reachable without a second blocker. The skeleton uses only theme colors and `AppSpacing`.
- `DetalleClinica.recientes` is still returned by the RPC and the model (the plan says not to change them); the detail screen no longer reads it.

## Known Stubs

None.

## Threat Flags

None. The second call uses the same `resenas_clinica` RPC already used by the full list (T-09-03, accepted).

## Self-Check: PASSED

- FOUND: lib/features/directory/presentation/providers/directorio_providers.dart (contains `antes: ultima?.actualizadaEn`, `invalidate(resenasRecientesProvider`)
- FOUND: lib/features/directory/presentation/screens/clinica_detalle_screen.dart (contains `No pudimos cargar las reseñas.`)
- FOUND commits: feca38c, 293ff39, 5fae2d8, 8d07014
