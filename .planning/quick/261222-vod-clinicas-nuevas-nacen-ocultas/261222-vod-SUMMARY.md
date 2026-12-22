---
quick_id: 261222-vod
status: complete
date: 2026-12-22
---

# Quick 261222-vod: las clínicas nuevas nacen ocultas en el directorio

El cambio está aplicado en la base real: las clínicas nuevas nacen ocultas. El smoke completo pasa.

## Qué cambió

- **Base de datos:** `clinicas.visible_en_directorio` pasa a `default false` (`supabase/schema.sql` y `261222-vod-DELTA.sql`). Las clínicas que ya existen no cambian.
- **App:** `Clinica.desdeJson` devuelve `false` si falta la llave.
- **Smoke:** T74 nuevo, total 335. Los fixtures Beta, Gratis y Retirada se encienden de forma explícita.
- **Decisión D-05** actualizada en `09-CONTEXT.md`.

## Comprobado

- Prueba Dart en rojo antes del cambio y en verde después.
- `flutter analyze` sin hallazgos; `flutter test` completo: 2232 pasan.
- Schema, smoke y delta pasan el analizador de sintaxis de PostgreSQL (`pglast`), incluido el cuerpo PL/pgSQL del smoke.
- Base real, antes de aplicar: valor inicial `true`, firma de `actualizar_clinica` igual a la que usa T74, sin residuos de smoke.

## Aplicación en vivo

- [x] Delta aplicado el 22/12/2026 por el conector de Supabase, con permiso del usuario. `column_default = false` confirmado.
- [x] T74 ejecutado solo, por el conector: `T74: PASS - cambios revertidos`, sin residuos.
- [x] Smoke completo en el SQL Editor, el 22/12/2026: `RLS SMOKE: PASS (335 checks) - cambios revertidos`. Archivo idéntico al de `master` (suma de verificación). Sin residuos después.

## Fuera de alcance

- Un administrador nuevo no recibe ningún aviso de que puede aparecer en el directorio (VET-124).
