---
name: supabase-sql-editor
description: Procedimiento obligatorio de VetApp antes de pedirle al usuario que pegue SQL en el SQL Editor de Supabase (delta de fase NN-08-DELTA.sql, supabase/tests/rls_smoke_test.sql o cualquier otro script). Úsala siempre que vayas a decir "pega esto en el SQL Editor", al cerrar el plan de esquema de una fase, al cambiar la firma de una RPC, o cuando el usuario pegue un resultado o error del SQL Editor.
---

# Entregar SQL al SQL Editor sin errores

El usuario pega a mano lo que le damos. Cada error nuestro le cuesta una ronda. Antes de entregar, verifica en vivo con el MCP de Supabase (`execute_sql`, solo lectura) lo que el script da por hecho.

## 1. Pre-vuelo del smoke (`supabase/tests/rls_smoke_test.sql`)

Hazlo siempre que la fase cambió la firma de alguna función, o antes de pedir el smoke:

1. Extrae todas las firmas que el smoke menciona:
   ```bash
   grep -oE "'public\.[a-z_]+\([^')]*\)'" supabase/tests/rls_smoke_test.sql | sort -u
   ```
2. En vivo: `select s from unnest(array[...]) s where to_regprocedure(s) is null;`
3. Cada firma que falte debe ser una que el smoke comprueba **ausente** a propósito (por ejemplo las firmas viejas de `actualizar_clinica` en T28 y T41). Cualquier otra que falte es una firma vieja que hay que actualizar en el smoke **antes** de entregarlo.
4. Si una fase cambia la firma de una RPC, busca la firma vieja en todo el smoke (`grep -n "nombre_rpc("`) y actualiza cada lista de privilegios (T2, T30, Q34, S2, T41…). Ojo: `to_regprocedure` de una firma vieja devuelve null y puede hacer pasar un check en silencio (pasó con T32).
5. Comprueba que el total de `checks` coincide con el "Total esperado" del encabezado.

## 2. Pre-vuelo del delta (`NN-08-DELTA.sql`)

- Debe ser idempotente (`if not exists`, `create or replace`, `drop function if exists` de la firma vieja) y terminar en `notify pgrst, 'reload schema';`.
- Antes de entregarlo, consulta en vivo si ya está aplicado (existe la tabla o la RPC nueva). Si ya está, no lo pidas otra vez.
- Va a un **archivo**, nunca al portapapeles (se sobrescribe).

## 3. Cómo pedirlo (siempre el mismo formato)

Di exactamente:
1. **Qué archivo**: ruta completa y su **primera línea**, para que el usuario confirme que pegó el correcto.
2. **Dónde**: SQL Editor → **New query** (vacía). Nunca encima de otra consulta.
3. **Qué resultado esperar**, literal:
   - Delta: `Success. No rows returned`.
   - Smoke: un error rojo **a propósito** que empieza con `RLS SMOKE: PASS (N checks) - cambios revertidos`. "Success. No rows returned" en el smoke significa que se pegó otro archivo.
4. Un paso a la vez: primero el delta; el smoke solo después de confirmar el delta.

## 4. Al recibir el resultado

- `RLS SMOKE: PASS (N checks)` con el N esperado → corre `bash supabase/tests/verify_live_schema.sh` (debe terminar en `LIVE_SCHEMA_OK`) y cierra la tarea del esquema.
- `RLS SMOKE: FAIL` → separa:
  - **El smoke está mal** (firma vieja, conteo, dato de prueba): corrígelo, repite el pre-vuelo y entrega de nuevo. Dile al usuario que el error era nuestro.
  - **La base está mal** (falta una RPC o una política): revisa en vivo con el MCP qué falta y prepara un delta.
- `ERROR 42883 function ... does not exist` dentro del smoke → casi siempre el delta no se aplicó: verifica en vivo antes de pedir nada.
- `Success. No rows returned` cuando se esperaba el smoke → se pegó el delta otra vez (inofensivo si es idempotente). Repite el paso 3.

## Reglas que no cambian

- Nunca imprimas `dart_define.json`, llaves, la URL ni el project ref en el repo, los docs o Linear.
- El smoke siempre revierte todo (termina en `raise exception`); no lo corras por MCP sin el OK explícito del usuario.
- Cambios de datos reales solo con el OK explícito del usuario.
