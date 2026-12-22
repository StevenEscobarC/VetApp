---
quick_id: 261222-vod
status: incomplete
date: 2026-12-22
---

# Quick 261222-vod: las clínicas nuevas nacen ocultas en el directorio

El código está listo. Falta que el usuario aplique el delta en la base real; hasta entonces las clínicas nuevas siguen naciendo visibles.

## Qué cambió

- **Base de datos:** `clinicas.visible_en_directorio` pasa a `default false` (`supabase/schema.sql` y `261222-vod-DELTA.sql`). Las clínicas que ya existen no cambian.
- **App:** `Clinica.desdeJson` devuelve `false` si falta la llave.
- **Smoke:** T74 nuevo, total 335. Los fixtures Beta, Gratis y Retirada se encienden de forma explícita.
- **Decisión D-05** actualizada en `09-CONTEXT.md`.

## Comprobado

- Prueba Dart en rojo antes del cambio y en verde después.
- `flutter analyze` sin hallazgos; `flutter test` completo: 2232 pasan.
- Schema, smoke y delta pasan el analizador de sintaxis de PostgreSQL (`pglast`), incluido el cuerpo PL/pgSQL del smoke.
- Base real, solo lectura: valor inicial todavía `true`, firma de `actualizar_clinica` igual a la que usa T74, sin residuos de smoke.

## Pendiente

- [ ] El usuario pega `261222-vod-DELTA.sql`.
- [ ] El usuario pega el smoke completo: `RLS SMOKE: PASS (335 checks)`.

## Fuera de alcance

- Un administrador nuevo no recibe ningún aviso de que puede aparecer en el directorio (VET-124).
