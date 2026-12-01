---
phase: 08-dashboard-y-dise-o-visual
plan: 21
subsystem: home
tags: [gap-closure, F6, offline, lifecycle, riverpod, tdd]
requires: [08-17, 08-18, 08-19]
provides:
  - "AlReanudar (lib/core/data/al_reanudar.dart): resume observer that ignores calls after quitar(); AlReanudar.enRef(ref, cb) for providers"
  - "Inicio onRefresh: one SnackBar when a block that still shows figures failed to refresh (D-14)"
affects: [08-20 (F6 re-QA on emulator)]
tech-stack:
  added: []
  patterns:
    - "AlReanudar.enRef(ref, ref.invalidateSelf) instead of AppLifecycleListener in providers"
    - "onRefresh collects each block's failure (_falloDe) and shows one fixed-text SnackBar"
key-files:
  created:
    - lib/core/data/al_reanudar.dart
    - test/al_reanudar_test.dart
  modified:
    - lib/features/auth/presentation/providers/auth_providers.dart
    - lib/features/plan/presentation/providers/plan_providers.dart
    - lib/features/home/presentation/providers/inicio_providers.dart
    - lib/features/home/presentation/screens/inicio_screen.dart
    - lib/features/appointments/presentation/providers/recordatorios_providers.dart
    - test/plan_refresco_test.dart
    - test/inicio_screen_test.dart
    - .planning/phases/08-dashboard-y-dise-o-visual/deferred-items.md
decisions:
  - "AlReanudar registers itself on construction; quitar() is idempotent. Fires on every transition to resumed (same as AppLifecycleListener.onResume in practice)"
  - "If both blocks fail on a pull, one SnackBar: the offline text wins over a generic one; otherwise the summary's generic text"
  - "Offline detection: InicioFailure.sinConexion OR esErrorDeRed(error) (raw network errors that reach the provider)"
  - "Blocks without previous data show BloqueError only (no SnackBar), unchanged"
metrics:
  completed: 2026-11-30
  tasks: 2
  commits: 4
---

# Phase 8 Plan 21: Shared resume observer and offline notice on Inicio refresh Summary

Every resume hook in `lib/features` now uses `AlReanudar` from `core/`, which ignores calls once it has been removed, so a provider invalidated during the same resume dispatch no longer crashes (assert in debug, dead `Ref` in release). On Inicio, a pull that fails while blocks still show their figures keeps the figures and shows one SnackBar: `Sin conexión. Inténtalo de nuevo cuando tengas señal.` for network errors, or the block's generic text otherwise.

## Tasks

| # | Task | Result | Marker | Tests | Commits |
|---|------|--------|--------|-------|---------|
| 1 | Shared resume observer that ignores calls after removal | ✅ | `AL_REANUDAR_OK` | 60/60 passed (al_reanudar, plan_refresco, auth_profile_offline, inicio_screen); no `AppLifecycleListener(` in lib/features; `flutter analyze`: No issues found | RED `7be316d`, GREEN `c87e24a` |
| 2 | Offline feedback on a failed Inicio refresh with data on screen | ✅ | `F6_AVISO_OK` | 57/57 passed (inicio_screen, router_inicio_cross_shell, widget_test); `dash04_gates.sh lib/features/home`: PASS; `flutter analyze`: No issues found | RED `9b1121c`, GREEN `efb4920` |

Both verifies were run from the worktree root on the final HEAD (`efb4920`). Full suite: `flutter test` gave 1760/1760 passed.

### Evidence by behaviour

- `AlReanudar`: calls on resume, never after `quitar()`; ignores inactive/hidden/paused. ✅
- Provider that owns an `AlReanudar`, rebuilt after another observer that invalidates it on resume: no exception, callback called at most once, provider re-read. ✅
- `enRef` removes the observer when the provider is disposed (0 calls after container dispose). ✅
- `miPlanProvider` rebuilt after mount, with an Inicio-like observer that invalidates it on resume: no exception, plan re-read, 'Plan Pro' shown. ✅ (RED: "A AppLifecycleListener was used after being disposed.")
- `inicio_screen_test` F6 harness no longer stubs `miPlanProvider`; all F6 resume/pull tests pass with the real plan provider. ✅
- Pull with data on screen, both blocks offline (`InicioFailure.sinConexion` + SocketException in citas): exactly one SnackBar with the D-14 text; '42' and the cita row stay; no `BloqueError`. ✅
- Raw `SocketException` in the summary: D-14 text; 'secreto' (exception text) not on screen. ✅
- `StateError` in the summary: `kErrorResumenInicio` in the SnackBar; exception text not shown. ✅
- `StateError` in próximas citas: `kErrorProximasCitas`; exception text not shown. ✅
- Successful pull: no SnackBar, summary re-read. ✅
- Blocks without previous data: `BloqueError` x2 before and after the pull, offline text x2, no SnackBar. ✅

### TDD gate compliance

- Task 1 RED (`7be316d`): `al_reanudar_test` failed to compile (no `lib/core/data/al_reanudar.dart`); the new `plan_refresco_test` case failed with "A AppLifecycleListener was used after being disposed."
- Task 2 RED (`9b1121c`): the 4 failing-refresh tests failed (no SnackBar). The success and no-previous-data tests passed in RED on purpose: they are controls that pin the unchanged behaviour.
- GREEN commits follow each RED.

## Deviations from Plan

### Auto-fixed Issues

**1. [Rule 3 - Blocking] Two more raw `AppLifecycleListener`s in lib/features**
- **Found during:** Task 1. The verify requires no `AppLifecycleListener(` anywhere in `lib/features`, and two were outside the plan's file list: `InicioScreen` itself (the observer that invalidates the others) and `RecordatoriosSync` in `lib/features/appointments/presentation/providers/recordatorios_providers.dart`.
- **Fix:** both use `AlReanudar` now (`quitar()` in the screen's `dispose`; `AlReanudar.enRef` for the recordatorios `Ref`). Same behaviour: they still run on resume.
- **Commit:** `c87e24a`

**2. [Cleanup] Removed the 08-17 `miPlanProvider` stub in `test/inicio_screen_test.dart`.** The comment pointed at this deferred bug; with the fix the F6 tests run against the real plan provider (via `planOverrides`).

**3. [Test mechanics] `ProviderContainer` disposed inside the test body** in `al_reanudar_test`, because Riverpod schedules its autoDispose cleanup with a timer and `testWidgets` rejects pending timers.

### Other notes
- `deferred-items.md`: both 08-17 items marked resolved in 08-21.
- `flutter pub get` rewrote the line endings of the generated plugin registrant files (linux/macos/windows). An over-broad `dart format` also touched 17 unrelated files. Those were reverted file by file and not committed. The generated files were left uncommitted.
- STATE.md and ROADMAP.md were not touched, as instructed.

## Threat Flags

None. T-08-73 is mitigated by `AlReanudar` (Task 1). T-08-74 is mitigated because the SnackBar only uses `kMensajeSinConexionLectura`, `kErrorResumenInicio` or `kErrorProximasCitas`, and the tests assert the exception text is never shown.

## Known Stubs

None.

## Self-Check: PASSED

- Files: lib/core/data/al_reanudar.dart, test/al_reanudar_test.dart exist.
- Commits: 7be316d, c87e24a, 9b1121c, efb4920 present in `git log`.
