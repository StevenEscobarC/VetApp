---
quick_id: 261222-y3c
status: complete
date: 2026-12-22
---

# Quick 261222-y3c

`/reset-password` pide el correo, luego el código y la contraseña nueva, e inicia sesión. Salir a medias, cerrar la app o usar otro correo cierra la sesión del código.

## Pendiente fuera del código

- Cambiar la plantilla del correo de recuperación en Supabase para que muestre `{{ .Token }}` sin enlace.
- SMTP propio: el servicio incluido solo envía a los miembros de la organización.
- Probar con un correo real.

## Comprobado

- `flutter test` completo con las ramas integradas: 2536 pasan. `flutter analyze` sin hallazgos.
- Emulador: revisado en modo oscuro (Inicio, Agenda, Pacientes, Clientes, Más, Mi plan, Equipo, Inventario, Cobros, Protocolos, ficha, cobro y cita). El envío real del correo de recuperación no se ha probado.
