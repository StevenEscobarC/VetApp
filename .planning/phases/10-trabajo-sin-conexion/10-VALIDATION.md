---
phase: 10-trabajo-sin-conexion
status: partial
updated: 2026-12-23
---

# Validación de la Fase 10

| Comprobación | Resultado | Evidencia |
|---|---|---|
| `flutter analyze` | ✅ | Sin hallazgos |
| `flutter test` completo | ✅ | 2736 pruebas; después se agregaron 4 más, en verde |
| Smoke en Postgres 17 local | ✅ | 385 comprobaciones; aislado de la fase, 15 |
| Delta aplicado en producción | ✅ | Las 4 funciones coinciden con `schema.sql`; `anon` no puede ejecutarlas |
| Smoke completo en producción | ⏳ | Espera el inicio de sesión del usuario en el panel de Supabase |
| APK de depuración | ✅ | Compila con el manifiesto y las reglas de respaldo nuevas |
| Revisión visual y de fallos silenciosos | ✅ | Hallazgos corregidos, salvo los límites del SUMMARY |
| QA en Android (emulador o celular) | ❌ Pendiente | El emulador no arranca hasta un reinicio real de Windows |

## QA en web con cortes de señal

Se usó la app compilada contra un servidor local falso con datos inventados, que corta la conexión a pedido. No toca Supabase.

| Caso | Resultado |
|---|---|
| Abrir la ficha y la historia sin señal | ✅ Datos completos y aviso con la fecha |
| Registrar una consulta sin señal | ✅ Queda en la historia marcada "Solo en este celular" |
| Vuelve la señal | ✅ Se sube sola en unos 24 s, una vez y con su hora original |
| El servidor la rechaza | ✅ "1 sin poder subir", con motivo, Reintentar y Descartar |
| Reintentar cuando ya la acepta | ✅ Se sube y la lista queda al día |
| Cerrar sesión sin señal y con pendientes | ✅ El aviso explica ambas cosas |
| Tema claro y oscuro | ✅ |
| Descargar todos los pacientes | ❌ No disponible en web; cubierto solo por pruebas automáticas |
| Texto al 200 % | ❌ No probado en pantalla real |
