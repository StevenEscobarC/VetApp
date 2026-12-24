---
quick_id: 261223-a1k
description: Un código de equipo gastado no vuelve a servir al borrarse la cuenta que lo usó
status: complete
date: 2026-12-23
---

# Quick 261223-a1k

**Problema:** al borrar por completo la cuenta que usó un código de equipo, `usada_por` queda vacío (`on delete set null`). El servidor miraba esa columna, así que el código servía otra vez hasta vencer (72 h). Un veterinario retirado podía eliminar su cuenta y volver a la clínica con el mismo código. Existe desde que la app permite eliminar la cuenta (261222-z9j).

**Arreglo:** `consumir_invitacion`, `revocar_invitacion` y la consulta de la app miran `usada_en`, que no se vacía. En vivo desde el 2026-12-23 (`delta.sql`).

## Comprobado

- T109 ejecutado en vivo por separado y con reversión: antes del arreglo falla ("un código gastado dejó entrar a otra cuenta"); después, 0 fallos. Un código sin usar sigue dejando entrar.
- Prueba de la app para la consulta de la invitación vigente: falla sin el arreglo y pasa con él.
- `flutter test` completo en tres partes, todas verdes. La parte 0 se colgó en la primera corrida (sin proceso de pruebas) y pasó al repetirla. `flutter analyze` de lo cambiado, sin hallazgos.
- También se corrigió la concordancia de "Tu cita futura pasa… le queda a él" en la pantalla de eliminar cuenta.
- Los códigos de vínculo de los dueños no tienen este problema: se borran al usarse.

## Sin comprobar

- El smoke completo de 370 checks. La primera corrida falló solo en T109, por repetir correos de prueba que ya usa otro check; corregido en el smoke y pendiente de repetir.
