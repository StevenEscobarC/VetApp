---
phase: 08-dashboard-y-dise-o-visual
plan: 17
subsystem: auth
tags: [gap-closure, F6, offline, riverpod, go_router, tdd]
requires: []
provides:
  - "errorAlLeerPerfil(): network errors pass through, everything else becomes AuthFailure"
  - "AuthProfileNotifier invariant: only AuthFailure signs out; network errors keep the previous profile"
  - "Router: profile error without value -> /inicio (never /login)"
affects: [08-20 (F6 re-QA on emulator)]
tech-stack:
  added: []
  patterns:
    - "Error.throwWithStackTrace(errorAlLeerPerfil(e), s) in the profile read"
    - "WidgetsBindingObserver resume hook that ignores calls after removal (_AlReanudar)"
key-files:
  created:
    - test/helpers/fake_auth_repository.dart
    - test/auth_profile_offline_test.dart
    - test/router_auth_offline_test.dart
    - .planning/phases/08-dashboard-y-dise-o-visual/deferred-items.md
  modified:
    - lib/features/auth/data/repositories/supabase_auth_repository.dart
    - lib/features/auth/presentation/providers/auth_providers.dart
    - lib/core/router/app_router.dart
    - test/supabase_auth_repository_test.dart
    - test/helpers/fake_auth.dart
    - test/inicio_screen_test.dart
decisions:
  - "Network detection reuses esErrorDeRed (inventory repo, show import); moving it to core stays I-14"
  - "Riverpod 3 keeps the previous profile on a failed rebuild (AsyncError with previous value): no private cache field needed"
  - "AuthProfileNotifier resume hook is a WidgetsBindingObserver, not AppLifecycleListener, because Inicio invalidates the profile inside the same onResume dispatch"
  - "Inicio blocks keep their last figures after an offline refresh (existing design, home/** not owned here); offline message asserted for blocks without previous data"
metrics:
  completed: 2026-11-30
  tasks: 2
  commits: 4
---

# Phase 8 Plan 17: Offline profile read never signs out (F6) Summary

The profile read now passes a network error through untouched (`errorAlLeerPerfil` + `esErrorDeRed`), so `AuthProfileNotifier` keeps the session and the last profile on an offline pull or resume. The router sends an offline cold start to Inicio's profile error card ('Reintentar') instead of the login screen. Real profile problems still map to `AuthFailure` and sign out.

## Tasks

| # | Task | Result | Marker | Tests | Commits |
|---|------|--------|--------|-------|---------|
| 1 | Profile read never turns a network error into AuthFailure; notifier keeps session and last profile | ✅ | `PERFIL_SIN_RED_OK` | 36/36 passed (supabase_auth_repository, auth_profile_offline, register_screen, widget_test); `flutter analyze` on the scoped paths: No issues found | RED `13b26ac`, GREEN `08cad4e` |
| 2 | Router keeps an offline session on Inicio; Inicio pull/resume offline keep the user | ✅ | `F6_OFFLINE_OK` | 64/64 passed (router_auth_offline, inicio_screen, router_inicio_cross_shell, router_equipo, widget_test, auth_profile_offline); full `flutter analyze`: No issues found | RED `7447d73`, GREEN `ad77ba2` |

Both verifies were run from the worktree root on the final HEAD (`ad77ba2`). Task 1's verify was re-run after Task 2's notifier change and still prints `PERFIL_SIN_RED_OK`.

### Evidence by behaviour

- `errorAlLeerPerfil`: SocketException, http.ClientException and TimeoutException come back `identical`; PostgrestException(PGRST116), FormatException and TypeError become `AuthFailure('No encontramos tu perfil. Intenta de nuevo.')`. The message appears once in the repository file (grep count 1). ✅
- Notifier refresh with SocketException / http.ClientException: `hasError == true`, `value == vetProfile`, `signOutLlamadas == 0`, 2 profile reads. ✅
- Notifier resume (testWidgets, full lifecycle walk): profile re-read (count increased), still 'Ana Ramírez', `signOutLlamadas == 0`. ✅
- Control: `AuthFailure` on refresh: `signOutLlamadas == 1`, value null. No session: null, 0 reads. ✅
- Real router: `SocketException` build error -> `/inicio`, 'Sin conexión. Inténtalo de nuevo cuando tengas señal.' and 'Reintentar' shown, no `LoginScreen`. ✅
- Real router: `AuthFailure('x')` build error -> `/inicio` with 'No pudimos cargar tu perfil.'; null profile -> `/login` (unchanged). ✅
- Real router + real notifier: offline cold start -> `/inicio`, 0 sign-outs; 'Reintentar' with signal -> `/cliente` for a cliente, stays on `/inicio` with the greeting for a vet. ✅
- Inicio + real notifier, blocks without previous data: offline pull and offline resume -> greeting, AccesosRapidos, offline message x2 (metrics + próximas citas), 'Reintentar' x2, 0 sign-outs, profile re-read. ✅
- Inicio + real notifier, blocks with data: offline pull, offline resume, and pull-then-resume -> greeting, '42', the próxima cita row, AccesosRapidos, 0 sign-outs. ✅

### TDD gate compliance

- Task 1 RED (`13b26ac`): failed to compile (`errorAlLeerPerfil` missing). The notifier tests passed in RED. That's expected: the fake repo throws the raw network error, so they pin the notifier/Riverpod invariant (previous value kept), and the root cause was in `_profileFor`.
- Task 2 RED (`7447d73`): 4 router tests landed on `/login`; the 3 resume tests failed with "A AppLifecycleListener was used after being disposed."
- GREEN commits follow each RED. A mutation check (temporarily putting back the old `AppLifecycleListener` in the notifier) brings the 3 resume failures back, so the tests guard the fix.

## Deviations from Plan

### Auto-fixed Issues

**1. [Rule 1 - Bug] AuthProfileNotifier resume listener was disposed mid-dispatch**
- **Found during:** Task 2 (Inicio resume test with the real notifier)
- **Issue:** Inicio's `onResume` invalidates `authProfileProvider`. Riverpod runs `onDispose` synchronously, which disposes the notifier's `AppLifecycleListener` while the binding is still iterating its copy of the observers. Whenever the notifier's listener sits after Inicio's (it always does after any rebuild, for example right after a pull), the binding calls the disposed listener: an assertion in debug, and an `invalidateSelf` on a dead `Ref` in release. This sits on the F6 path (pull, then resume).
- **Fix:** a private `_AlReanudar with WidgetsBindingObserver` that re-reads on `resumed` and ignores calls after `quitar()`. The behaviour is the same (one re-read per resume; the duplicate invalidation still coalesces).
- **Files:** `lib/features/auth/presentation/providers/auth_providers.dart`
- **Commit:** `ad77ba2`

**2. [Plan expectation] Inicio blocks keep their last figures after an offline refresh**
- The plan expected `find.text(kMensajeSinConexionLectura)` after an offline pull with data loaded. `MetricasMes`/`ProximasCitas` only show `BloqueError` when there is no previous value (by design, "sin parpadeo"), so with data loaded they keep the last figures. Changing that would touch `lib/features/home/**` (owned by 08-18). Instead, the tests cover both cases: blocks without previous data show the offline message x2 with 'Reintentar'; blocks with data keep '42' and the cita row. In both, the session and greeting stay. Logged in `deferred-items.md` for the 08-20 re-QA.

**3. [Rule 3 - Blocking, test-only] F6 Inicio harness stubs `miPlanProvider`**
- `miPlanProvider` has the same `AppLifecycleListener` problem as item 1, and it blocked the resume test. Its file (`plan_providers.dart`) is outside this plan, so the F6 harness stubs it (`overrideWith((ref) async => null)`, with a comment). The production issue is logged in `deferred-items.md` with a suggested shared fix.

**4. [Test mechanics] Pull distance in a tall view.** With `_alto` (2400 px), `RefreshIndicator` needs about 25 % of the viewport height, so the F6 pull uses `Offset(0, 1000)` instead of 400.

### Other notes
- The plan's verify commands `cd /c/Trabajo/VetApp`; per the orchestrator, they ran from the worktree root instead.
- `flutter pub get` (triggered by `flutter test`) rewrote the line endings of the generated plugin registrant files (linux/macos/windows). They were not staged or committed.

## Deferred Issues

See `.planning/phases/08-dashboard-y-dise-o-visual/deferred-items.md`: the `miPlanProvider` resume listener, and the visible offline notice on refresh with data loaded.

## Threat Flags

None. T-08-60 is honoured: only `esErrorDeRed` errors keep the previous profile; PostgREST/shape errors still become `AuthFailure` -> signOut (tests: PGRST116, FormatException, TypeError, plus the notifier AuthFailure control).

## Known Stubs

None.

## Self-Check: PASSED

- Files: test/helpers/fake_auth_repository.dart, test/auth_profile_offline_test.dart, test/router_auth_offline_test.dart, deferred-items.md all exist.
- Commits: 13b26ac, 08cad4e, 7447d73, ad77ba2 present in `git log`.
