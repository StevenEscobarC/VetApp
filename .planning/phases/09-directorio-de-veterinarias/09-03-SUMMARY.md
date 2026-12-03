---
phase: 09-directorio-de-veterinarias
plan: 03
subsystem: supabase (schema, RLS, smoke, live probe)
tags: [sql, rls, security-definer, storage-policy, smoke, tdd]
requires: []
provides:
  - "clinicas.visible_en_directorio, clinicas.horario (200)"
  - "es_cliente(), _clinica_en_directorio(uuid), logo_visible_para_mi(text)"
  - "resenas table + RLS + column grant update (estrellas, comentario)"
  - "directorio_clinicas(), directorio_clinica(uuid), resenas_clinica(uuid, timestamptz, uuid, int), guardar_resena(uuid, int, text)"
  - "storage policy clinica_logos_directorio_select"
  - "vinculacion_intentos + vincular_cliente(text)"
  - "citas.solicitada_por, citas.franja_preferida, citas.motivo_rechazo, citas_solicitadas_idx"
  - "mis_mascotas(), carne_de_mascota owner branch, solicitar_cita(uuid, date, text, text)"
  - "hardened citas_validar_update, retirar_miembro moving 'solicitada', actualizar_clinica (8 args)"
affects: [09-04, 09-05, 09-06, 09-07, 09-08]
tech-stack:
  added: []
  patterns:
    - "definer read RPCs with explicit whitelists (never c.*, to_jsonb(c), row_to_json)"
    - "jsonb result instead of raise for expected failures so the attempt log survives (Pitfall 1)"
    - "pg_advisory_xact_lock per caller to serialize limits"
    - "pg_trigger_depth() > 1 to let the FK on-delete-set-null action through an immutability trigger"
key-files:
  created: []
  modified:
    - supabase/schema.sql
    - supabase/tests/rls_smoke_test.sql
    - supabase/tests/verify_live_schema.sh
decisions:
  - "A blocked vincular_cliente attempt is also logged (exito false), so T55 sees 6 rows and the hour window slides while the user keeps trying"
  - "solicitada_por stays immutable for users, but the FK on-delete-set-null (a nested trigger, pg_trigger_depth() > 1) may null it, so deleting a CLIENTE profile does not fail"
  - "mis_mascotas keeps an unanswered request visible for the whole Bogotá day of its 09:00/14:00 marker (estado solicitada uses start of today, pendiente/confirmada use now())"
  - "resenas: revoke all from public/anon/authenticated, then grant select, insert, delete + column update, so Supabase default privileges (truncate, references, full update) do not leak"
  - "carne_de_mascota non-vet non-client branch keeps the old message 'Solo un veterinario puede ver el carné.' (42501)"
metrics:
  started: 2026-12-03
  completed: 2026-12-03
  tasks: 3
  files: 3
---

# Phase 9 Plan 03: Fase 9 SQL delta (directorio, reseñas, vinculación, solicitudes) Summary

The whole Phase 9 backend is one idempotent block, `-- ===== Fase 9: Directorio (delta idempotente) =====`, in `supabase/schema.sql`. It covers whitelisted directory RPCs with logo-by-plan, the `resenas` table with author-only RLS and a column grant, a Storage policy that exposes only a clinic's current logo, single-use linking capped at 5 failures per hour and logged without raise, read-only Mis mascotas plus an owner branch of the carné, `solicitar_cita`, the hardened appointment trigger, `retirar_miembro` and an 8-argument `actualizar_clinica`. The smoke now has 26 new checks (T41..T66, 327 in total). The live probe covers the 10 new RPCs and 2 new tables.

## Delta location (no SQL text reproduced)

- `supabase/schema.sql`: the Fase 9 block runs from line 5691 (header) to line 6562. Line 6564, the last line of the file, is still `notify pgrst, 'reload schema';`. Part A ends at line 5970 and part B starts at line 5972.
- `supabase/tests/rls_smoke_test.sql`: header line 40 (`Total esperado: 327.`), the `d_*` declarations in the declare section, Setup D, and T41..T66 just before the "Volver a postgres y reportar" footer.

## Tasks

| # | Task | Commit | Gate (run from the worktree root with `set -o pipefail`) | Result |
|---|------|--------|-----------------------------|--------|
| 1 | RED smoke block T41..T66, total 327 | `d175c54` | task 1 automated verify | ✅ `SMOKE_327_RED_OK` (327 `checks := checks + 1` lines, `Total esperado:` once, T41..T66 labels found). RED: before part A, `grep -c "directorio_clinicas\|vincular_cliente\|solicitar_cita" supabase/schema.sql` returned 0, so the block could not pass. |
| 2 | GREEN delta part A: directorio, reseñas, logo policy | `dc989e9` | task 2 automated verify | ✅ `DELTA_A_OK` |
| 3 | GREEN delta part B + `verify_live_schema.sh` | `b81e20d` | task 3 automated verify | ✅ `DELTA_B_OK` (includes `bash -n` of the probe and the no-URL/no-JWT scan) |

After the last commit, all three gates were re-run on the final tree and printed `SMOKE_327_RED_OK`, `DELTA_A_OK` and `DELTA_B_OK`.

Not verified here (by design): the live apply, `RLS SMOKE: PASS (327 checks) - cambios revertidos` and `LIVE_SCHEMA_OK` are produced by 09-08. No psql or SQL parser is available locally, so the SQL has been reviewed but not executed. Before part B was committed, the `$$` delimiters in the block were counted: 28, which matches 14 function bodies. `flutter test` was not run because this plan changes no Dart files.

## Deviations from Plan

### Auto-fixed Issues

**1. [Rule 1 - Bug] Existing smoke checks Q48 and T28 pinned the 6-argument `actualizar_clinica` signature**
- **Found during:** Task 3
- **Issue:** Q48 calls `has_function_privilege(..., 'public.actualizar_clinica(text,text,text,text,text,text)', ...)` outside any exception block. Once the 6-argument signature is dropped, that call raises "function does not exist" and aborts the whole smoke before the final PASS/FAIL raise. T28 also failed whenever the 6-argument signature was missing.
- **Fix:** Both checks now target `(text,text,text,text,text,text,boolean,text)`. The check count did not change (still 327).
- **Files modified:** supabase/tests/rls_smoke_test.sql
- **Commit:** `b81e20d`

**2. [Rule 2 - Correctness] The FK `on delete set null` on `citas.solicitada_por` would collide with the immutability rule**
- **Found during:** Task 3
- **Issue:** Deleting a CLIENTE profile makes the FK action run an UPDATE that sets `solicitada_por` to null. The hardened trigger would reject it, so the profile could not be deleted.
- **Fix:** Nulling is allowed only when `pg_trigger_depth() > 1`, which is the FK action. A direct user update still gets 'La solicitud original no se puede modificar.'
- **Files modified:** supabase/schema.sql
- **Commit:** `b81e20d`

**3. [Rule 2 - Correctness] Blocked linking attempts are logged**
- **Found during:** Task 3
- **Issue:** The RESEARCH Pattern 4 sketch returns `bloqueado` without inserting a row. The plan requires that every attempt is logged, and T55 expects 6 rows.
- **Fix:** Insert `exito = false` before returning `bloqueado`.
- **Commit:** `b81e20d`

## Smoke fixtures and design notes (for 09-08)

- The fixtures are fake: clinics 'Smoke D Beta/Gratis/Oculta/Retirada', CLIENTE profiles 'Dalia Smoke', 'Bruno Smoke' and 'Carla Smoke', phones 30000000xx and emails @vetapp.invalid. Linking codes are picked at run time from a random range, excluding codes already present in `clientes`, so they never collide with the global unique index of the live base.
- T49 relies on the RLS WITH CHECK running before the unique index, so it expects 42501 rather than 23505.
- T62 switches Beta to Gratis temporarily to make the colleague read-only (LP004), then restores it with `asignar_plan(d_c_beta, 'beta')`.
- T64 retires `d_vet_col`. T65 uses `d_vet_col2` as the active non-admin.

## Known Stubs

None.

## Threat Flags

None. Every new surface is in the plan's threat register (T-09-01..05, T-09-10..12, T-09-43). No secrets, project refs, URLs or real phone numbers were written. STATE.md, ROADMAP.md and the live database were not touched.

## Self-Check: PASSED

- FOUND: supabase/schema.sql (Fase 9 block, line 5691)
- FOUND: supabase/tests/rls_smoke_test.sql (`Total esperado: 327.`)
- FOUND: supabase/tests/verify_live_schema.sh (`directorio_clinicas`, ends with `LIVE_SCHEMA_OK`)
- FOUND commits: d175c54, dc989e9, b81e20d
