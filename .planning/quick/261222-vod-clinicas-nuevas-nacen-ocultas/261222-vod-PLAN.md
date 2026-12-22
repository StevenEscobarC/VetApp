---
quick_id: 261222-vod
description: Las clínicas nuevas nacen ocultas en el directorio
date: 2026-12-22
files_modified:
  - supabase/schema.sql
  - supabase/tests/rls_smoke_test.sql
  - lib/features/clinic/domain/clinica.dart
  - test/clinica_contrato_test.dart
  - .planning/phases/09-directorio-de-veterinarias/09-CONTEXT.md
---

# Quick 261222-vod: las clínicas nuevas nacen ocultas en el directorio

**Motivo:** `clinicas.visible_en_directorio` tenía `default true` (D-05). Toda clínica registrada publicaba su teléfono y dirección sin que nadie lo eligiera. El administrador debe encenderlo.

## Tareas

1. **Pruebas primero.** Smoke T74 (clínica recién registrada: columna en false, fuera del directorio y del detalle; aparece cuando su administrador la enciende con `actualizar_clinica`). Los fixtures Beta, Gratis y Retirada se encienden de forma explícita. Total: 335. Prueba Dart: `Clinica.desdeJson` sin la llave devuelve `false`.
2. **Cambio.** `alter column visible_en_directorio set default false` en `schema.sql` y en el delta; `?? false` en `Clinica.desdeJson`.
3. **Cierre.** `flutter analyze`, `flutter test`, delta idempotente, documentos, commit. El usuario pega el delta y después el smoke completo.

## Fuera de alcance

- No se cambia la visibilidad de las clínicas que ya existen.
- Avisar o preguntar en el registro si la clínica quiere aparecer (VET-124).

## Verificación

- `RLS SMOKE: PASS (335 checks)` pegado por el usuario y `column_default = false` en la base real.
