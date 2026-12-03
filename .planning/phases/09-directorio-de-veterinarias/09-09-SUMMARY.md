---
phase: 09-directorio-de-veterinarias
plan: 09
subsystem: directory
tags: [directory, client-portal, tdd, riverpod, accessibility]
requires: [09-01, 09-02, 09-04]
provides:
  - LogoClinicaDirectorio (signed-URL logo, AppInicial when there is no path, while loading and on any error)
  - ClinicaDirectorioCard (one merged button node, server rating, star in ColoresTema.acentoFuerte)
  - DirectorioScreen (tab root /cliente, search + city chips + every D-07 state)
affects: [09-13 clinic detail (reuses LogoClinicaDirectorio), 09-15 client shell routes (mounts DirectorioScreen at /cliente)]
tech-stack:
  added: []
  patterns: [directory-local logo fallback instead of editing clinic/ClinicaLogo, CustomScrollView + RefreshIndicator with AlwaysScrollableScrollPhysics, Semantics(container, button, excludeSemantics) card node]
key-files:
  created:
    - lib/features/directory/presentation/widgets/logo_clinica_directorio.dart
    - lib/features/directory/presentation/widgets/clinica_directorio_card.dart
    - lib/features/directory/presentation/screens/directorio_screen.dart
    - test/clinica_directorio_card_test.dart
    - test/directorio_screen_test.dart
  modified: []
decisions:
  - "LogoClinicaDirectorio shows AppInicial in four cases: no path, URL loading, URL error, and image placeholder/error. The logo is a radiusSm rounded square and the initial is a circle (PATTERNS §E4)"
  - "The card label is built from formatearCalificacion + conteoResenas: '{nombre}, {ciudad}, calificación 4,6 de 5, 12 reseñas. Abre el detalle', or '..., sin reseñas. Abre el detalle'"
  - "The rating block moves into the text column when MediaQuery.textScalerOf(context).scale(1) > 1.3"
  - "A chip key that disappears after a refresh is treated as 'Todas', so the list never gets stuck empty"
  - "Pull-to-refresh uses ref.invalidate + ref.read(directorioProvider.future), and errors are swallowed because the block shows them. AsyncValue.when keeps the old list visible while refreshing"
  - "The search field is disabled only during the first load (isLoading && !hasValue && !hasError)"
metrics:
  completed: 2026-12-02
  tasks: 2
  files: 5
---

# Phase 9 Plan 09: Directory list (Veterinarias tab) Summary

The client's landing tab now lists the clinics from `directorioProvider` in the server's order. Each card shows a logo or initial, the name, the city and the server's rating. A search field filters by name or city on every keystroke, ignoring accents and case. City chips combine with the search (AND). The screen covers loading, error, offline, no-results and empty-directory states. Tapping a card pushes `/cliente/clinica/{id}`. The route is wired by 09-15.

## Task evidence

| Task | Result | Marker | Tests | Commits (RED -> GREEN) |
|------|--------|--------|-------|------------------------|
| 1. LogoClinicaDirectorio and ClinicaDirectorioCard | ✅ | `DIR_CARD_OK` | `clinica_directorio_card_test`: 10 passed. Greps found `AppInicial(` and `ColoresTema.acentoFuerte` and no `AppColors.(textMuted\|textSecondary\|primaryText\|success)`. `dash04_gates.sh` on both widgets: `DASH04_GATES: PASS`. `flutter analyze lib/features/directory test/clinica_directorio_card_test.dart`: No issues found | ed51c87 -> cfe48ce |
| 2. DirectorioScreen with search, city chips and every state | ✅ | `DIR_SCREEN_OK` | `directorio_screen_test` + `clinica_directorio_card_test`: 23 passed. Greps found the no-results copy, `filtrarDirectorio(` and `AppBloqueError(`. No `AppColors` text constants. `grep -rni factur lib/features/directory`: none. `dash04_gates.sh lib/features/directory`: `DASH04_GATES: PASS`. Full `flutter analyze`: No issues found | 5625dec -> 215c720 |

Both verify blocks ran from the worktree root with `set -o pipefail`, not from `/c/Trabajo/VetApp`. Only the plan's own two test files and `flutter analyze` were run, as instructed.

**RED gates:**
- Task 1 failed to compile with `Method not found: 'ClinicaDirectorioCard'`.
- Task 2 failed to compile with `DirectorioScreen` undefined.

## Behavior covered by the tests

**Card and logo (10):**
- Without `logoPath` the logo shows `AppInicial` ('C') and no `CachedNetworkImage`.
- When the signed URL fails it shows `AppInicial`, with no broken-image or error icon and no exception.
- With a URL it shows a 48×48 `CachedNetworkImage`.
- A rated card shows '4,6', '(12)', the location icon and a chevron. Its single `star_rounded` is `primaryStrong` in light and `primaryHover` in dark. A card without a rating shows 'Sin reseñas' and no star.
- Each card has exactly one semantics node with the full label, plus `isButton` and a tap action. Both label variants are checked.
- A tap calls `onTap` once, and the card is at least 80 high.
- At 1.5× text the rating sits below the city line with no overflow. At 1.0× it sits to the right of the city.
- In dark mode the name and city reach AA over `surfaceDark`.

**Screen (13):**
- The cards keep the server order (4,8 / 4,1 / sin reseñas), and the count line reads '3 veterinarias' or '1 veterinaria'.
- Searching 'bogota' returns only the Bogotá clinic, and 'SOL' matches 'Clínica El Sol'.
- The chips read Todas < Bogotá < Medellín. Medellín plus the 'clinica' query gives one result, and tapping the selected chip goes back to Todas.
- With a single city there is no chip row.
- When nothing matches, the screen shows the `search_off` circle, the exact copy and 'Limpiar búsqueda'. The chips stay and the count line goes away. 'Limpiar búsqueda' empties the controller and selects Todas.
- An empty directory shows `storefront_outlined` and the exact copy, with no button, chips or count.
- While the fake `bloqueo` is pending, the field is disabled and 5 `directorio-esqueleto` cards show, with no chips, count or cards. Once it completes, the list appears and the field is enabled.
- On error, the screen shows `AppBloqueError` with `error_outline` and the exact copy. 'Reintentar' calls the repository a second time and the list then shows.
- Offline shows `wifi_off` and the exact offline copy.
- Pull-to-refresh calls the repository again while the 3 old cards stay visible with no skeletons.
- Tapping a card opens the stub route 'detalle c2'.
- `AppTheme.dark` throws no exception, and no `Text` contains 'factur'.

## TDD Gate Compliance

Each `test(09-09)` commit comes before its `feat(09-09)` commit: ed51c87 < cfe48ce and 5625dec < 215c720. No refactor commit was needed.

## Deviations from Plan

### Auto-fixed Issues

**1. [Rule 1 - Bug] Test-only fixes in the GREEN commits**
- **Found during:** Tasks 1 and 2 (GREEN)
- **Issue:**
  - The logo-size assertion measured the logo inside a `ListView`, which stretches it to 800 wide.
  - `containsSemantics` is deprecated after Flutter 3.40, and `flutter analyze` reported it.
  - `find.textContaining('veterinaria')` also matched the empty-state and no-results copy.
- **Fix:**
  - The logo now sits in an `Align` for that test.
  - The matcher is now `isSemantics(isButton: true, hasTapAction: true)`, the project precedent.
  - A `_conteo` finder now matches only `^[0-9.]+ veterinarias?$`.

  No assertion was weakened.
- **Files modified:** test/clinica_directorio_card_test.dart, test/directorio_screen_test.dart
- **Commits:** cfe48ce, 215c720

**2. [Rule 3 - Blocking] `unused_result` on `await ref.refresh(...)`**
- **Found during:** Task 2 verify (full `flutter analyze`)
- **Fix:** Pull-to-refresh now uses `ref.invalidate(directorioProvider)` followed by `await ref.read(directorioProvider.future)`. The behavior is the same: the old list stays visible and the repository is re-read.
- **Files modified:** lib/features/directory/presentation/screens/directorio_screen.dart
- **Commit:** 215c720

### Housekeeping

`flutter test` regenerated the linux, macos and windows plugin registrants. Those changes were tooling churn outside this plan, so they were reverted file by file with `git checkout -- <file>` and are not committed.

## Known Stubs

None. The screen reads the real `directorioProvider`, which uses the Supabase RPC through 09-04's repository. The `/cliente/clinica/:id` target is a stub route only in the tests. 09-13 builds the real detail screen and 09-15 wires the route.

## Threat model

- **T-09-01 / T-09-03:** the card renders only the name, city, logo and the server's aggregate ('4,6', '(12)'). It shows no review text or authors and does no averaging on the client.
- **T-09-04:** a signed URL is requested only for the `logoPath` the RPC returned. A denied or failed fetch falls back to `AppInicial` and shows no error.

No new threat surface.

## Self-Check: PASSED

- FOUND: lib/features/directory/presentation/widgets/logo_clinica_directorio.dart
- FOUND: lib/features/directory/presentation/widgets/clinica_directorio_card.dart
- FOUND: lib/features/directory/presentation/screens/directorio_screen.dart
- FOUND: test/clinica_directorio_card_test.dart, test/directorio_screen_test.dart
- FOUND commits: ed51c87, cfe48ce, 5625dec, 215c720
