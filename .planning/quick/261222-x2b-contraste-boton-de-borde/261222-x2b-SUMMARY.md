---
quick_id: 261222-x2b
status: complete
date: 2026-12-22
---

# Quick 261222-x2b: contraste del botón de borde

`outlinedButtonTheme` usa `primaryText` en claro y `primaryHover` en oscuro. Un solo cambio en el tema cubre todos los usos.

## Comprobado

- La prueba nueva falla antes (3.03:1) y pasa después en las dos variantes. Reemplaza una aserción que fijaba el color con poco contraste.
- `flutter test` completo en cuatro partes: 2242 pasan. Una de las partes se quedó colgada sin fallo de prueba; se detuvo y al repetirla pasó completa.
- `flutter analyze` sin hallazgos.
- Emulador: "Agendar cita" revisado en claro y oscuro.
