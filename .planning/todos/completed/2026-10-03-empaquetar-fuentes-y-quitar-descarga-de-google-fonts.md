---
created: 2026-10-03T05:08:22.752Z
title: Empaquetar fuentes y quitar la descarga de google_fonts
area: ui
files:
  - lib/core/theme/app_typography.dart:2
  - pubspec.yaml:37
---

## Problem

`app_typography.dart` usa `google_fonts`, que descarga Caprasimo y Figtree desde servidores de Google en tiempo de ejecución. Tiene dos efectos:
1. Envía la IP del usuario a Google, un tercero que no está declarado en la política de tratamiento.
2. Sin conexión (uso típico a domicilio) se pierde la tipografía del diseño aprobado en el primer arranque.

## Solution

- Descargar los TTF de Caprasimo y Figtree (licencia OFL) a `assets/google_fonts/` y declararlos en `pubspec.yaml`. `google_fonts` los toma de assets si coinciden los nombres.
- En `main()`, poner `GoogleFonts.config.allowRuntimeFetching = false;`.
- Verificar que los tests de widgets siguen en verde (vetapp-gate) y que la tipografía se ve igual en el emulador sin red.

## Resultado (23/12/2026)

- Caprasimo Regular y Figtree Regular, Medium y SemiBold van en `google_fonts/` (raíz del repo), con su licencia OFL. La carpeta sirve también a `printing`, así que el PDF del carné y el de cobros ya no descargan fuentes.
- `main()` prohíbe la descarga en tiempo de ejecución. `test/fuentes_incluidas_test.dart` falla si el tema usa una variante que no va incluida.
- Comprobado en web: el login usa las dos familias sin pedir fuentes a Google.
- Pendiente: el PDF de la historia clínica todavía descarga Noto Sans. Falta ver la app en Android sin red.
