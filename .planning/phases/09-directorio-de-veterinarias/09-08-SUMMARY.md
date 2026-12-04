---
phase: 09
plan: 08
status: complete
---

# 09-08 — Live apply of the Fase 9 delta (BLOCKING)

Step 0 (read-only count): 3 clinics named 'QA %', 0 non-QA clinics named like '%demo%', 4 non-QA clinics (stay visible by default).

Aprobación del usuario (QA ocultas): "Sí" (2026-12-02), in reply to the explicit message naming `fase_09_directorio` and stating that the 3 clinics whose name starts with 'QA ' are hidden from the directory.

Apply path: delta written to `09-08-DELTA.sql` (874 lines, `schema.sql` from the `-- ===== Fase 9` header to `notify pgrst`); the user pastes it in the SQL Editor (MCP `apply_migration` was denied by the auto-mode classifier on the previous live apply and the delta is too large to send inline).

## Resultado

- Delta aplicado en vivo por el usuario (SQL Editor): `Success. No rows returned`.
- Pre-vuelo de firmas (MCP `execute_sql`, solo lectura): de las 55 firmas `public.*` que nombra el smoke, solo faltan las firmas viejas de `actualizar_clinica` (5 y 6 argumentos), que el smoke comprueba ausentes a propósito.
- Primer intento del smoke: `RLS SMOKE: FAIL (1 de 327 checks) -> T30 falta la RPC public.actualizar_clinica(text,text,text,text,text,text)`. Causa: el smoke seguía listando la firma de 6 argumentos después del cambio a 8. Se corrigieron T30 y T32 (T32 pasaba por accidente porque `to_regprocedure` de la firma vieja devolvía null) en e456fdc.
- Smoke en vivo (2026-12-03), línea literal pegada por el usuario: `RLS SMOKE: PASS (327 checks) - cambios revertidos`.
- `bash supabase/tests/verify_live_schema.sh` -> `LIVE_SCHEMA_OK` (anon sin privilegio sobre las RPC y tablas nuevas, bucket de logos privado).

## Desviaciones

- Fix del smoke (T30/T32) hecho por el orquestador, fuera del plan. Lección registrada como procedimiento: pre-vuelo de firmas antes de entregar cualquier SQL al usuario.
