---
phase: 09-directorio-de-veterinarias
plan: 02
subsystem: core/utils
tags: [helpers, formato, telefono, whatsapp, refactor, tdd]
requires: []
provides:
  - formatearCalificacion (lib/core/utils/formato.dart)
  - conteoResenas (lib/core/utils/formato.dart)
  - normalizarBusqueda (lib/core/utils/formato.dart)
  - enlaceLlamada (lib/core/utils/telefono_co.dart)
  - uriWhatsApp (lib/core/utils/whatsapp_uri.dart)
affects: [09-04, 09-09, 09-10, 09-12, 09-13]
tech-stack:
  added: []
  patterns: ["switch on normalizarTelefono(raw).clase", "Uri.encodeComponent for wa.me text"]
key-files:
  created:
    - lib/core/utils/whatsapp_uri.dart
    - test/whatsapp_uri_test.dart
  modified:
    - lib/core/utils/formato.dart
    - lib/core/utils/telefono_co.dart
    - lib/features/appointments/domain/whatsapp_recordatorio.dart
    - lib/features/appointments/presentation/widgets/cita_acciones.dart
    - lib/features/appointments/presentation/widgets/recordar_manana_sheet.dart
    - lib/features/billing/presentation/widgets/enviar_cobro_sheet.dart
    - lib/features/vaccination/presentation/providers/alertas_providers.dart
    - lib/features/vaccination/presentation/widgets/compartir_carne_sheet.dart
    - test/formato_test.dart
    - test/telefono_co_test.dart
    - test/whatsapp_recordatorio_test.dart
    - test/compartir_cobro_test.dart
decisions:
  - "normalizarBusqueda lives in formato.dart with its own accent table (same mapping as _sinAcentos); the 3 private _sinAcentos copies stay untouched (optional cleanup per PATTERNS §C5)"
  - "uriWhatsApp is a pure rename of whatsappUri with an identical body; enlaceSoporte and invitacion_card keep their own builders"
metrics:
  completed: 2026-12-01
  tasks: 2
  files: 14
---

# Phase 9 Plan 02: Core helpers for the directory Summary

Five helpers added to `lib/core/utils` for the directory screens: rating with a decimal comma, review count with thousands separator, accent- and ñ-insensitive search key, a `tel:` link built from `normalizarTelefono`, and the `wa.me` builder moved to core as `uriWhatsApp`. All five former `whatsappUri` call sites in `lib/` now import it from core.

## Tasks

| # | Task | Status | Commits | Evidence |
|---|------|--------|---------|----------|
| 1 | formatearCalificacion, conteoResenas, normalizarBusqueda, enlaceLlamada | ✅ | RED `b1deaec`, GREEN `e0d51a6` | RED: compile failure "Method not found: 'enlaceLlamada'" (and the formato helpers), 0 passed / 2 failed loads. GREEN: `flutter test test/formato_test.dart test/telefono_co_test.dart` passed all 66 tests; all 5 greps ok (including `String fechaLarga(DateTime` already in formato_hora.dart); `flutter analyze lib/core/utils test/formato_test.dart test/telefono_co_test.dart` found no issues; **HELPERS_F9_OK** printed |
| 2 | Move the wa.me builder to core as uriWhatsApp and update every call site | ✅ | RED `c668c10`, REFACTOR/GREEN `55b89f1` | RED: `test/whatsapp_uri_test.dart` failed (no `core/utils/whatsapp_uri.dart` yet). GREEN: 8 suites (whatsapp_uri, whatsapp_recordatorio, compartir_cobro, whatsapp_acciones, recordar_manana_sheet, compartir_carne_sheet, whatsapp_vacunas, whatsapp_cobro) passed all 73 tests; `grep -rn whatsappUri lib test` returns nothing; 6 lib files contain `uriWhatsApp(` (needs at least 6); `Uri.encodeComponent` present; full `flutter analyze` found no issues; **WAME_CORE_OK** printed |

## Verification

- HELPERS_F9_OK: ✅
- WAME_CORE_OK: ✅
- `flutter analyze` (whole project): ✅ no issues
- The encoding test was moved from `whatsapp_recordatorio_test.dart` to `whatsapp_uri_test.dart`, not copied. It also covers decode round-trip and `\n` -> `%0A`.
- Only the plan's own suites were run, plus analyze (as instructed). The full `flutter test` suite was not run.

## Deviations from Plan

- **[Rule 3 - Blocking] Unused import removed in test/compartir_cobro_test.dart:** once the call was renamed, the `whatsapp_recordatorio.dart` import was unused and analyze warned about it. The plan already allowed removing imports only where they become unused. In the 5 lib call sites the import is still used (by `mapsUri`, `estadoWhatsApp`, the message builders and so on), so it stays there.
- Tests use only phone fixtures already in the repo (`300 123 4567`, `(601) 234 5678`, `+1 415 555 0123`, `2345678`, `573001234567`).

Otherwise the plan was executed as written.

## Notes

- Running `flutter test` / `flutter pub get` regenerated the linux/macos/windows plugin registrant files. Those tool-generated changes were restored, not committed.
- `dart format` reports formatting drift that already existed in about 23 files not touched here (for example `proxima_preview.dart` and `whatsapp_recordatorio_test.dart` at the base commit). It is out of scope and was left alone.

## Threat Model

- T-09-08 (mitigate): ✅ wa.me text always goes through `Uri.encodeComponent`, tested with ¿, —, #, &, a space and a newline. `tel:` is built only from `normalizarTelefono(...).guardado`, which keeps digits and a leading `+` only, and returns null for unknown or empty input.
- T-09-09 (mitigate): ✅ pure rename with the same body. All 5 call-site suites pass.

## Known Stubs

None.

## Self-Check: PASSED

- FOUND: lib/core/utils/whatsapp_uri.dart, test/whatsapp_uri_test.dart
- FOUND commits: b1deaec, e0d51a6, c668c10, 55b89f1
