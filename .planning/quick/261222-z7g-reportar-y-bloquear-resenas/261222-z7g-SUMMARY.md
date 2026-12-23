---
quick_id: 261222-z7g
description: Reportar reseñas, bloquear autores y "Reseñas de tu clínica" (VET-133)
status: complete
date: 2026-12-22
---

# Quick 261222-z7g

Cada reseña ajena tiene un menú para reportarla o bloquear a su autor. "Calificar" aparece después de la primera visita. El veterinario ve las reseñas de su clínica. Un dueño vinculado puede pedir cita aunque ya tenga una próxima o la clínica esté oculta.

## Comprobado

- `flutter test` completo con las ramas integradas: 2616 pasan. `flutter analyze` sin hallazgos.
- Emulador, modo claro, contra el servidor real: aviso de clínica oculta, reseña antigua oculta y reemplazo tras una visita, reportar y repetir el reporte, bloquear y desbloquear, lista del veterinario y su menú.

- Modo oscuro y letra al 130 % en la versión web contra el servidor real: detalle de la veterinaria, menú, hoja de reporte y diálogo de bloqueo.

## Sin comprobar

- Lista de reseñas del veterinario en modo oscuro. Las pruebas automáticas cubren contraste en los dos temas y texto al 200 %.

## Límites

- Mientras la clínica está oculta, el dueño no puede editar ni borrar su reseña.
- Bloquear a un autor desde una lista larga vuelve al inicio de la lista.
