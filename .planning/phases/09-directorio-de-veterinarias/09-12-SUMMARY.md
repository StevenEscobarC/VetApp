---
phase: 09-directorio-de-veterinarias
plan: 12
subsystem: appointments-requests-ui
tags: [appointments, agenda, read-only, whatsapp, tdd, DIR-05]
requires: [09-01, 09-02, 09-06]
provides:
  - showAceptarSolicitudSheet / showRechazarSolicitudSheet
  - SolicitudCard, SolicitudesAviso, SolicitudesScreen
  - /agenda/solicitudes route (after 'nueva', before ':id')
affects: [09-16 contrast exceptions (destructive red "Rechazar solicitud")]
tech-stack:
  added: []
  patterns: [anular_cobro_sheet shell, ControlEscritura + asegurarEscritura, four-way async branch]
key-files:
  created:
    - lib/features/appointments/presentation/widgets/aceptar_solicitud_sheet.dart
    - lib/features/appointments/presentation/widgets/rechazar_solicitud_sheet.dart
    - lib/features/appointments/presentation/widgets/solicitud_card.dart
    - lib/features/appointments/presentation/widgets/solicitudes_aviso.dart
    - lib/features/appointments/presentation/screens/solicitudes_screen.dart
    - test/aceptar_rechazar_solicitud_test.dart
    - test/solicitudes_screen_test.dart
  modified:
    - lib/features/appointments/presentation/agenda_routes.dart
    - lib/features/appointments/presentation/screens/agenda_screen.dart
    - test/agenda_screen_test.dart
decisions:
  - "The copy ending '{hora12}.' gets no second period: hora12 already ends in 'm.' (conPuntoFinal helper)"
  - "Requests are sorted by preferred Bogotá day, then by received time (the server's 09:00/14:00 marker never sorts or shows)"
  - "SolicitudesScreen watches esClinicaMultiVetProvider, so the team is loaded before the accept sheet opens"
metrics:
  completed: 2026-12-03
  tasks: 2
  files: 10
---

# Phase 9 Plan 12: Vet-side Solicitudes UI Summary

The vet now sees booking requests from Agenda. An aviso card ("{n} solicitudes de cita") opens `/agenda/solicitudes`, and that screen lists the requests by preferred day. From each card the vet can accept a request (date, time, estado and vet, then a cita is scheduled with an optional WhatsApp note addressed with usted) or reject it (optional reason the owner will see). Both actions show a padlock in read-only mode. LP004 and "ya fue atendida" are handled.

## Tasks and evidence

| # | Task | RED commit | GREEN commit | Verify | Result |
|---|------|-----------|--------------|--------|--------|
| 1 | Accept and reject sheets | d0f1922 | 95d1c0e | `flutter test test/aceptar_rechazar_solicitud_test.dart`: 13 passed. All plan greps OK. No light-only `AppColors` text constants. `flutter analyze` on the widgets dir and the test: No issues. Printed `SOLICITUD_SHEETS_OK` | ✅ |
| 2 | SolicitudCard, Solicitudes screen, Agenda aviso and route | ca4b51c | 4fa8db4 | `flutter test test/solicitudes_screen_test.dart test/agenda_screen_test.dart test/aceptar_rechazar_solicitud_test.dart`: 55 passed (all existing agenda tests unchanged). Route order: `nueva` < `solicitudes` < `:id`. `const SolicitudesAviso()` is present, and so is `ControlEscritura(`. `bash tool/dash04_gates.sh` on the 5 new files gave `DASH04_GATES: PASS` (0 exemptions). Full `flutter analyze`: No issues found | ✅ |

The RED runs failed at compile time, as expected: the show functions, `SolicitudesScreen` and `SolicitudCard` were missing.

I ran every verify from the worktree root with `set -o pipefail`. I dropped the plan's `cd /c/Trabajo/VetApp` prefix because of worktree isolation. The Task 2 verify chain was split into separate commands (tests, then greps + gates, then `flutter analyze`). All of them passed.

## What was built

- **Accept sheet:**
  - Defaults: the preferred Bogotá day (`AppTextField` readOnly + `showDatePicker` from today), and a `TimeStepper` at 9:00 a. m. for Mañana or 2:00 p. m. for Tarde. It shows "Termina a las …" and a "Se cruza con …" hint from `solapesCon` over `agendaSemanaProvider`.
  - Pendiente/Confirmada chips. The "Veterinario" selector appears only in multi-vet clinics and reuses `elegirVeterinario`.
  - On submit it calls `aceptarSolicitud(deBogota(...), duracionPorDefecto(motivo))`.
  - On success the snackbar says "Cita agendada: {fechaLarga}, {hora12}". When the client phone is WhatsApp-capable it adds "Avisar por WhatsApp", which opens `uriWhatsApp` with the usted message via `lanzadorExternoProvider.abrir`.
- **Reject sheet:**
  - "Motivo (opcional)" with a 0/200 counter, the hint, and "El dueño verá este motivo en su app."
  - A destructive "Rechazar solicitud" button and a "Volver" button. Success shows the "Solicitud rechazada" snackbar.
- **Errors in both sheets:**
  - LP004 goes through `manejarLimitePlan` and opens LimitePlanSheet.
  - `yaAtendida` closes the sheet and shows a snackbar. The list refreshes through the 09-06 `finally`.
  - Other `CitaFailure` messages appear inline with `error_outline` in `colorScheme.error`. Raw network errors show the offline copy.
- **Aviso:**
  - It is the first child of the Agenda body and is hidden on loading, error and 0.
  - It shows a 40 px primary circle with `inbox_outlined`, a semibold count and a chevron, and pushes `/agenda/solicitudes`.
  - Its semantics label is the merged spec label. It stays tappable in read-only.
- **Screen:**
  - `AppTopBar('Solicitudes de cita')` with a `RefreshIndicator` and `ListView`.
  - Four-way branch: `AppBloqueError` (with `wifi_off` when offline), 2 skeleton cards, the empty state (64 px circle + "No tienes solicitudes pendientes."), or the list with `encabezadoDia` header separators.
- **Card:**
  - Shows "{mascota} · {cliente}", "Prefiere: …", "Motivo: …" and "Recibida el …".
  - The 48dp call button with tooltip "Llamar a {cliente}" works in read-only too.
  - Rechazar (outline) and Aceptar (primary, `event_outlined`) are each wrapped in `ControlEscritura`. Read-only shows `lock_outline` and runs `asegurarEscritura`, which opens the plan sheet instead.
  - The buttons stack with Aceptar first when text scale is above 1.3.

## Deviations from Plan

- **[Rule 1 - Bug] No double period after `hora12`.** The literal copy "…, {hora12}." and "…a las {hora12}. {clínica}." would render "p. m..". `conPuntoFinal` adds the period only when it is missing. The snackbar is "Cita agendada: vie 02/10/2026, 2:00 p. m." and the message is "Hola, {cliente}. Su cita para {mascota} quedó para el {fechaLarga} a las {hora12} {clínica}." (Commit 95d1c0e)
- **[Rule 1 - Bug] Riverpod "markNeedsBuild during build".** The accept sheet opened from the list and watched the team providers for the first time inside its build, and that threw. `SolicitudesScreen` now watches `esClinicaMultiVetProvider`, so the team is already loaded. (Commit 4fa8db4)
- **[Rule 3] Test fix in the GREEN commit.** A 400 px pull did not arm the `RefreshIndicator` on the 2400 px test view, so the test now uses a 1000 px fling, as in `inicio_screen_test`. (Commit 4fa8db4)
- **Offline copy in the sheets.** The 09-06 `_actualizarSolicitud` maps every non-Postgrest error to the generic message, so today the sheets reach the offline text only if a raw network error escapes. The sheets catch that case with `esErrorDeRed`. Mapping network errors in the repository is a small follow-up for 09-06's owner, and I did not change it here because it is out of scope.
- `ErrorEnLinea` and `textoSinConexionSolicitud` are public in `aceptar_solicitud_sheet.dart` so the reject sheet and the screen can share them.
- `dart format` on the folder reformatted 3 unrelated files, and `flutter test` regenerated the desktop plugin registrants. I restored all of them with `git checkout -- <file>`, so nothing unrelated was committed.

## Notes for 09-16

- "Rechazar solicitud" uses `AppButtonVariant.destructive` (red text/fill). This is the recorded contrast exception (PATTERNS §D7) to file in Linear.

## Known Stubs

None.

## Threat Flags

None. T-09-05: padlock + `asegurarEscritura` + `manejarLimitePlan`. T-09-31: the `yaAtendida` close and refresh. T-09-32: the message is built from fixed copy and encoded by `uriWhatsApp`. All three are implemented and tested.

## Self-Check: PASSED

- FOUND: all 7 created files and 3 modified files
- FOUND commits: d0f1922, 95d1c0e, ca4b51c, 4fa8db4
