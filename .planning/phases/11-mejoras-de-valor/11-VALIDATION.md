---
phase: 11-mejoras-de-valor
status: partial
updated: 2026-12-23
---

# Validación de la Fase 11

| Comprobación | Resultado | Evidencia |
|---|---|---|
| `flutter analyze` | ✅ | Sin problemas (2026-12-23 23:57) |
| `flutter test` completo | ✅ | 2751 pruebas pasan (2026-12-23 23:57). Antes, la compuerta falló en 2 pruebas de textos largos en PDF; pasan con `TextOverflow.span` |
| Smoke en Postgres 17 local | ✅ | 391 comprobaciones; aislado de la fase, 6 |
| Delta aplicado en producción | ✅ | Las 6 funciones coinciden con `schema.sql`; `anon` no puede ejecutarlas |
| Smoke completo en producción | ⏳ | Espera el inicio de sesión del usuario en el panel de Supabase |
| Fórmula en PDF | ✅ | Hoja generada y revisada a la vista, con la fuente de pruebas |
| Pantallas nuevas en web, claro y oscuro | ✅ | Marcar fallecida, lista, calendario y "Cómo pagar", con servidor falso local |
| Pantallas nuevas en Android | ❌ Pendiente | El emulador espera un reinicio de Windows |
| Deshacer la marca, compartir la fórmula y texto al 200 % en pantalla | ❌ Pendiente | Las dos primeras, solo con pruebas automáticas |
