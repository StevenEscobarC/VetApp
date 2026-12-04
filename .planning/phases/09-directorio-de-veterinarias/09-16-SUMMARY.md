---
phase: 09-directorio-de-veterinarias
plan: 16
status: partial
subsystem: phase-close
tags: [gate, live-probe, apk, dash04, docs, validation]
requires: ["09-01".."09-15"]
provides:
  - "PHASE9_GATE_OK (integrated gate, live probe, debug APK, DASH-04 and dark-mode gates)"
  - "arquitecto-vetapp docs describing Phase 9 as built"
  - "09-VALIDATION.md statuses from literal SUMMARY markers, wave_0_complete: true"
affects: [09-17]
key-files:
  modified:
    - .claude/skills/arquitecto-vetapp/references/modelo-dominio.md
    - .claude/skills/arquitecto-vetapp/SKILL.md
    - .planning/phases/09-directorio-de-veterinarias/09-VALIDATION.md
  created:
    - .planning/phases/09-directorio-de-veterinarias/09-16-SUMMARY.md
decisions:
  - "Pre-existing AppColors.textMuted/textSecondary hits in datos_clinica_screen.dart (lines 117, 149, 324, 334, 542, 549) come from Phase 5.x commits (e2f32c75, c8f4ca5e), not 09-07: recorded as INFO, owned by no plan"
  - "9-12-02 had no literal SOLICITUDES_UI_OK in its SUMMARY; the full chain was re-run here and printed it before marking the row green"
metrics:
  completed: 2026-12-03
  tests: 2147
---

# Phase 9 Plan 16: Phase close, part 1 (automated) Summary (PARTIAL)

Partial run. It covers Task 1 (integrated gate, live probe, APK, DASH-04 gates) and Task 3 steps 2 and 3 (domain docs and VALIDATION bookkeeping). Task 2 (brand re-audit + Linear) and Task 3 step 1 (code review -> 09-REVIEW.md) are run in parallel by the orchestrator and are **not** covered here.

## Task 1: integrated gate, live probe, APK and DASH-04 gates

All commands ran from the worktree root with `set -o pipefail`. The plan's `cd /c/Trabajo/VetApp` prefix was dropped because of worktree isolation. The worktree has no `dart_define.json`, so the values were exported from the main checkout's file as environment variables without printing them.

| Gate | Result (literal) |
|------|------------------|
| `bash supabase/tests/verify_live_schema.sh` | last line `LIVE_SCHEMA_OK`; 102 `OK` lines, 0 `FAIL` |
| RPC names probed vs Dart | the Dart repositories call `directorio_clinicas`, `directorio_clinica`, `resenas_clinica`, `guardar_resena` (directory), `mis_mascotas`, `vincular_cliente`, `solicitar_cita` (client_portal). The probe checks all 7 by the same names: each prints `OK rpc <name> protegido 401` |
| `flutter analyze` | `No issues found! (ran in 13.4s)` |
| `flutter test` (full suite) | `01:33 +2147: All tests passed!`. GATE: GREEN on round 1, no test edited |
| `flutter build apk --debug --dart-define-from-file=<main checkout dart_define.json>` | `√ Built build\app\outputs\flutter-apk\app-debug.apk` (173,345,093 bytes). The APK sits in the worktree: `C:\Trabajo\VetApp\.claude\worktrees\agent-a50d6dea692d362fc\build\app\outputs\flutter-apk\app-debug.apk` |
| `bash tool/dash04_gates.sh` over every Phase 9 UI file in `<interfaces>` (directory/presentation, client_portal/presentation, the 5 appointments files, datos_clinica_screen, carne_screen, app_bloque_error, app_inicial, app_status_chip, app_text_field) | `DASH04_GATES: PASS` |
| EXENTOS list (literal) | `EXENTOS: 1` / `1 SW-01: tematizado en app_theme.dart (08-02)`. This is the `Switch(` at `datos_clinica_screen.dart:503`. `AlertDialog(` in `resena_fila.dart:174` and `resena_sheet.dart:114` is not in the SW-01 pattern, so it needs no exemption |
| UI-SPEC dark-mode grep (directory, client_portal, the 5 appointments files) | empty |
| Dark-mode grep with `datos_clinica_screen.dart` included | 6 hits at lines 117, 149, 324, 334, 542 and 549. `git blame` shows all of them come from `e2f32c75` (2026-10-02) and `c8f4ca5e` (feat(05.1-08), 2026-10-08), which are before Phase 9. 09-07 did not write them. Recorded as **INFO, owned by no plan** (as the plan instructs) |
| `grep -rni "factur" lib/features/directory lib/features/client_portal` | empty |
| `grep -rn "Próximamente\|ComingSoon" lib/features/directory lib/features/client_portal` | empty |
| imports of `home/` outside `lib/features/home/` | empty |
| `client_portal` imports `directory/` (excluding cliente_routes.dart) | empty |
| `grep -rn "ClientHomeScreen" lib test` | empty |
| `grep -c 'checks := checks + 1' supabase/tests/rls_smoke_test.sql` | `327` |
| Task 1 automated verify (whole chain) | **`PHASE9_GATE_OK`** |

After each Flutter run, `git checkout -- linux macos windows` restored the generated plugin files.

Evidence from 09-08, copied and not re-inferred: `RLS SMOKE: PASS (327 checks) - cambios revertidos` and `LIVE_SCHEMA_OK`. Both are kept at 09-VALIDATION.md line 107.

## Task 3 step 2: domain docs

The files were written in place under `.claude/skills/` (no hook blocked the write).

- `references/modelo-dominio.md`:
  - New section 12 "Directorio, reseñas, vinculación y solicitudes de cita (Fase 9)", covering:
    - the `es_cliente` and `_clinica_en_directorio` helpers;
    - `resenas`: unique `(clinica_id, autor_id)`, RLS, column grants, "Nombre I.", and the rule that the client never averages ratings (CR-01);
    - `vinculacion_intentos`;
    - every Phase 9 RPC with its guard: `directorio_clinicas`, `directorio_clinica`, `resenas_clinica`, `guardar_resena` (invoker), `logo_visible_para_mi`, `vincular_cliente` (raises only at the role guard, then advisory lock and jsonb results), `mis_mascotas`, the client branch of `carne_de_mascota`, `solicitar_cita`, and the 8-argument `actualizar_clinica`;
    - the `solicitada` lifecycle: created only by `solicitar_cita`, accepted or rejected by a guarded direct update, excluded from `entre()`, with invalidation in `finally`.
  - Updated sections:
    - §1: the owner now has a CLIENTE account;
    - §2: `clinicas.visible_en_directorio` and `horario`;
    - §3: the outdated "`reclamar_codigo_cliente` no existe aún" line is replaced with `vincular_cliente`;
    - §6: the request columns `solicitada_por`, `franja_preferida`, `motivo_rechazo` and the partial index, plus the trigger rules for them;
    - §7: the outdated "No hay políticas para el rol CLIENTE ... las agregará la Fase 9" line is replaced with the RPC-only access rule;
    - §8: the planned items are updated.
- `SKILL.md`:
  - §1: the CLIENTE has its own 3-tab app, and `ClientHomeScreen` no longer exists.
  - §3: adds `features/directory`, `features/client_portal`, `core/data/vinculacion_revision.dart`, `core/utils/whatsapp_uri.dart` and `core/widgets/status/{app_bloque_error,app_inicial}.dart`.
  - §5: adds the client redirect rule (`== '/cliente' || startsWith('/cliente/')`), the client shell branches and `/agenda/solicitudes`.
  - §7: adds the Phase 9 definer exceptions.
  - §11: the full fake list, including `fake_directorio` and `fake_portal_cliente`.

## Task 3 step 3: 09-VALIDATION.md

- Every automated row from 9-01-01 to 9-14-02 is now `✅ green`, each citing the literal marker printed in its SUMMARY. The "File Exists" W0 cells are updated to ✅. 9-08-01..03 and 9-15-01..02 were already green and are kept.
- 9-12-02: its SUMMARY recorded only the parts (55 passed, `DASH04_GATES: PASS`, analyze clean) and no marker. The literal 09-12 Task 2 chain was re-run here and printed `SOLICITUDES_UI_OK` (55 passed) before the row was marked green.
- 9-16-01 is `✅ green` with `PHASE9_GATE_OK`. 9-16-02 stays ⬜ for the orchestrator. 9-16-03 stays ⬜ with a note that the docs are done and 09-REVIEW.md is missing.
- Manual rows 9-17-01..03 stay ⬜.
- Frontmatter: `wave_0_complete: true`; `nyquist_compliant: true` is kept. The Wave 0 checklist is all checked.
- The RLS SMOKE line (`PASS (327 checks)`) and `LIVE_SCHEMA_OK` are kept at line 107. The SW-01 exemption note now says the Switch is the only EXENTOS entry and that AlertDialog uses no exemption.
- A docs-only grep check (the Task 3 verify without the 09-REVIEW.md test) passed, including the leak grep on all three files.

## Commits

| Hash | Message |
|------|---------|
| 7df8077 | docs(09-16): Phase 9 domain docs and validation bookkeeping |
| (this file) | docs(09-16): partial summary for Task 1 and Task 3 steps 2-3 |

## Deviations from Plan

- [Rule 3 - Blocking] Worktree isolation: the plan's `cd /c/Trabajo/VetApp` prefix was dropped and every command ran from the worktree root. The worktree has no `dart_define.json`, so `SUPABASE_URL` and `SUPABASE_ANON_KEY` were exported from the main checkout's file (never printed), and the APK build pointed at that file by absolute path.
- The DASH-04 run covered the full `<interfaces>` list (adding datos_clinica_screen, carne_screen, app_status_chip and app_text_field) as well as the verify's narrower list. Both print `DASH04_GATES: PASS`.
- Scope: Task 2 and Task 3 step 1 were not run, as the orchestrator assigned. 09-BRAND-AUDIT.md and 09-REVIEW.md were not created.

## Known Stubs

None.

## Gaps / INFO for the orchestrator

- INFO (owned by no plan): six pre-existing light-only `AppColors.textMuted`/`textSecondary` usages in `lib/features/clinic/presentation/screens/datos_clinica_screen.dart` (lines 117, 149, 324, 334, 542, 549; from Phase 5.x). Candidate for the Linear INFO list in Task 2.

## Self-Check: PASSED

- FOUND: `.claude/skills/arquitecto-vetapp/references/modelo-dominio.md`, `.claude/skills/arquitecto-vetapp/SKILL.md`, `09-VALIDATION.md`, and the debug APK in the worktree `build/` folder
- FOUND commit 7df8077
