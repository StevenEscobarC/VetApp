---
phase: 09-directorio-de-veterinarias
plan: 25
status: complete
subsystem: app-ui
tags: [gap-closure, qa, offline, dark-mode, dir-04, dir-06]
requires: ["09-24"]
provides:
  - "Form errors and helpers show up to 5 lines (theme-wide)"
  - "/sin-perfil: neutral start screen when the profile cannot be read, for owners and vets"
  - "ErrorPerfil keeps 'Reintentar' visible while Riverpod retries on its own"
affects: [09-17]
key-files:
  created:
    - lib/features/home/presentation/widgets/error_perfil.dart
    - lib/features/home/presentation/screens/sin_perfil_screen.dart
  modified:
    - lib/core/theme/app_theme.dart
    - lib/core/router/app_router.dart
    - lib/features/home/presentation/screens/inicio_screen.dart
    - lib/features/directory/presentation/widgets/contacto_fila.dart
    - lib/features/appointments/presentation/widgets/time_stepper.dart
    - test/vincular_screen_test.dart
    - test/resena_widgets_test.dart
    - test/router_auth_offline_test.dart
    - test/contraste_oscuro_features_test.dart
metrics:
  completed: 2026-12-22
  tasks_done: 4
  tasks_total: 4
---

# Phase 9 Plan 25: Emulator QA fixes Summary

This plan closes the two failures of the 09-17 emulator QA and two visual defects. It changes only the app, not the database.

| Task | Result | Commits (test, fix) |
|------|--------|---------------------|
| 1. SC6: linking errors were cut off with "..." | The full message shows on two lines | 478411a, 857db0a |
| 2. F-OFF: an owner starting offline saw the vet navigation bar | A screen with no bar shows the offline message and "Reintentar" | 478411a, 857db0a, then 68ce80d and 6c883de, b62f9c2 |
| 3. SC3: blank lines in the contact card | One-line rows are one line high | 478411a, 857db0a |
| 4. "Termina a las ..." was unreadable in dark mode | Contrast is at least 4.5:1 | cecade4, 90c7bb0 |

## Checks

- `flutter analyze`: no issues.
- Full `flutter test` on b62f9c2: 2232 passed (two shards, 1152 + 1080).
- `DASH04_GATES: PASS` on home, directory and core. The time stepper file passed the same gate at 90c7bb0.
- Emulator re-check of the four cases: PASS. See "Segunda comprobación" in 09-QA-REPORT.md.

## Found during the emulator re-check

The first version of task 2 removed the vet bar, but "Reintentar" did not appear within 65 seconds. Riverpod 3 retries a failed provider up to 10 times and reports `isLoading` meanwhile, so the button stayed replaced by the spinner. The existing tests turn that retry off, so they did not catch it. The new test leaves it on. The fix ignores `isLoading` while `retrying` is true.

Other screens share this pattern (`cargando: async.isLoading`). That is existing debt, recorded in Linear VET-98 with the cause.

## Not covered

- The 5-attempt limit message was not repeated on the emulator. A widget test at 360 dp covers it.
- Other low-contrast text in the dark Agenda is older debt, recorded in Linear VET-95.
