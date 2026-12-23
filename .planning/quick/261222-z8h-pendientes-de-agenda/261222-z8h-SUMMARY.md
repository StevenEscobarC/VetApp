---
quick_id: 261222-z8h
description: Cruces a la misma hora, recordatorios, citas que pasan de medianoche y relectura al volver (VET-7, 8, 9, 14)
status: complete
date: 2026-12-22
---

# Quick 261222-z8h

- Dos citas a la misma hora se marcan como cruce.
- Dos recordatorios ya no comparten identificador.
- "Termina a las" aclara cuando es el día siguiente.
- La cita abierta se relee al volver a la app; sin señal se conserva y ofrece reintentar. También en la consulta que nace de una cita.
- Abrir una cita por enlace directo en una clínica con varios veterinarios ya no falla según el orden de carga.
- VET-126 ya estaba resuelta y VET-10 no hace falta: nada en la app usa esa función.

## Comprobado

- `flutter test` completo con las ramas integradas: 2616 pasan. `flutter analyze` sin hallazgos.

## Límites

- Los recordatorios no se han probado en un Android real.
- No se detecta el cruce de una cita que pasa de medianoche con otra del día siguiente.
- El calendario resalta "hoy" según la zona horaria del teléfono.
