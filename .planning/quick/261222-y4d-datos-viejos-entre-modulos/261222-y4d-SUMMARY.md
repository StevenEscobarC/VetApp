---
quick_id: 261222-y4d
status: complete
date: 2026-12-22
---

# Quick 261222-y4d

Los seis casos quedaron corregidos. `refrescar_fichas.dart` reúne lo que hay que releer tras editar una ficha. También se corrigió la pérdida de la foto al salir del formulario mientras subía.

## Límites conocidos

- El detalle de una cita abierto no se relee al volver a la app.
- El selector de cliente de Cobros carga como mucho 1000 clientes.

## Comprobado

- `flutter test` completo con las ramas integradas: 2536 pasan. `flutter analyze` sin hallazgos.
- Emulador: revisado en modo oscuro (Inicio, Agenda, Pacientes, Clientes, Más, Mi plan, Equipo, Inventario, Cobros, Protocolos, ficha, cobro y cita). El envío real del correo de recuperación no se ha probado.
