---
quick_id: 261222-z5e
status: complete
date: 2026-12-22
---

# Quick 261222-z5e

Los textos e iconos siguen el tema con `ColoresTema`. Las cajas claras que se conservan tienen todos sus textos en tonos oscuros fijos. Los chips de filtro ocupan solo su texto: antes salían uno por fila en Nueva cita, Inventario, Cobros y Protocolos. Dos pruebas nuevas recorren cada texto e icono visible de las pantallas en los dos temas (222 casos), y una revisión del código impide volver a usar colores solo claros.

## Fuera de este cambio

- Texto blanco sobre terracota en los botones principales: 3.61:1. Sigue el diseño aprobado y espera decisión del usuario.

## Comprobado

- `flutter test` completo con las ramas integradas: 2536 pasan. `flutter analyze` sin hallazgos.
- Emulador: revisado en modo oscuro (Inicio, Agenda, Pacientes, Clientes, Más, Mi plan, Equipo, Inventario, Cobros, Protocolos, ficha, cobro y cita). El envío real del correo de recuperación no se ha probado.
