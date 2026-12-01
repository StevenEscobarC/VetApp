---
phase: 08-dashboard-y-dise-o-visual
plan: 20
subsystem: qa
tags: [gap-closure, re-qa, F6, F9, emulator]
requires: [08-17, 08-18, 08-19, 08-21]
provides:
  - "Re-QA of F6 (offline) and F9 (dark/light contrast) on the emulator against the live project, with screenshots"
  - "D-gap-03 (Atrás from a cita opened from Inicio lands on Agenda) recorded as kept"
affects: [08-16 Task 2 (F8), 08-16 Task 3 (sign-off)]
decisions:
  - "D-gap-03 kept: the detail route lives in the Agenda branch and Inicio opens it with go (08-12, T-08-42)"
metrics:
  completed: 2026-11-30
  tasks: 2
---

# Phase 8 Plan 20: Re-QA of F6 and F9 Summary

Both previously failed flows pass on the emulator with master at `a9225e1` (08-17, 08-18, 08-19, 08-21). No app code was touched and nothing was committed.

## Results

| Check | Result | Evidence |
|-------|--------|----------|
| R6a pull offline with data | PASS: session and figures kept, SnackBar `Sin conexión. Inténtalo de nuevo cuando tengas señal.` (after ~2 min, the request has no short timeout) | `qa/08-R6a-pull-sin-conexion-claro.png`, `-oscuro.png`; logcat `signing out` = 0 |
| R6b resume offline | PASS: still signed in, figures kept | `qa/08-R6b-reanudar-sin-conexion-claro.png` |
| R6c cold start offline | PASS: profile card with offline message, `Reintentar` (no login) | `qa/08-R6c-arranque-en-frio-claro.png`, `-oscuro.png` |
| R6d recovery | PASS: airplane off + `Reintentar` restores Inicio, no login | `qa/08-R6d-recuperacion-claro.png`, `-oscuro.png` |
| R9 contrast | PASS in dark and light: cita form chips, Marcar como pagada, Pacientes filters, Equipo invitation card, carné dose card, Confirmada chip | `qa/08-R9-*-oscuro.png` / `-claro.png` |
| R3 Atrás from Inicio | Kept decision D-gap-03 (lands on Agenda) | `qa/08-R3-*.png` |

`08-QA-REPORT.md` has the section `## Re-QA gaps`, the F6 and F9 rows now PASS, and ends with `QA: F8 pendiente (08-16 Task 2); F1-F7, F9, F10 PASS tras re-QA`. `08-VALIDATION.md` records D-gap-03 as kept and the 08-20-01/02 rows as ✅; the `**Approval:**` line and the frontmatter `status` were not touched.

## Observations (no blocking gap)

- Offline refresh takes about 2 minutes to give up (no short timeout on the request); the user sees the spinner the whole time.
- The `Vacunas pendientes` block shows the generic `No pudimos cargar las vacunas.` instead of the D-14 offline text (outside the two blocks the plan required; candidate minor gap).
- Blocks without previous data could not be seen offline on the device (the cold start stops at the profile error); that case is covered only by the 08-21 unit tests.
- Low-contrast but legible secondary text in dark (I-12): Agenda card subtitle and time, `CC-0002 · $ 30.000` in the payment sheet.

## Device changes

Airplane mode off, `night auto`, timezone untouched, no `pm clear`. The emulator was rebooted (cold boot) after it hung; the app session was preserved. Data created: 1 confirmed cita (02/12/2026, 8:00 a. m.) and 1 Equipo invitation code in QA Clinica 80.

## Next

08-16 Task 2 (F8) and Task 3 (sign-off).
