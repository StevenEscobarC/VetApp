---
quick_id: 261222-z9j
description: Eliminar la cuenta desde la app: servidor y pantallas (VET-132)
status: incomplete
date: 2026-12-22
---

# Quick 261222-z9j

La parte de servidor está en vivo desde el 2026-12-22: RPC `mi_cuenta_resumen`, `eliminar_mi_cuenta`, `cuentas_por_borrar`, `purgar_clinica` y la Edge Function `borrar-acceso`.

En la app: "Eliminar cuenta" está en Cuenta (dueño), en Mi perfil (veterinario) y en Acceso revocado (veterinario retirado). La pantalla dice qué se borra y qué se conserva según el caso, pide la contraseña y termina en "Tu cuenta fue eliminada". Si se pierde la respuesta, la app le pregunta al servidor antes de afirmar algo. La sesión, los recordatorios, las preferencias y las fotos se borran del teléfono.

Decisión del usuario: si se va el único veterinario, la clínica se congela 30 días y soporte la borra después. Pasos en `SOPORTE.md`.

## Comprobado

- En vivo: `RLS SMOKE: PASS (369 checks) - cambios revertidos`.
- Función: 401 sin sesión o con un token falso, 200 con sesión, 405 con otro método.
- Con cuentas desechables reales: pide confirmar el cierre, la sesión viva deja de leer datos, el ingreso queda rechazado, el mismo correo se registra de nuevo sin ver lo anterior, y un dueño se elimina por completo.
- Purga: se niega antes de 30 días y con otro nombre; después borra solo esa clínica. Los conteos volvieron a los de antes.

- `flutter test` completo: 2679 pasan. `flutter analyze` sin hallazgos.
- Versión web contra el servidor real, con cuentas desechables: único veterinario (modo oscuro; contraseña errada, luego correcta, aviso, sesión local vacía e ingreso rechazado) y dueño vinculado (modo claro; conserva su mascota con la clínica congelada y luego se elimina). Sin restos en la base.
- 2026-12-23, web contra el servidor real: el veterinario retirado se elimina desde Acceso revocado; el único administrador con un colega ve "Primero nombra a otro administrador" y el botón abre Equipo; el colega se elimina, su cita futura pasa al administrador y su consulta conserva la autoría.
- Dos eliminaciones simultáneas en vivo, 4 rondas (dos administradores; administrador y colega): siempre gana una y la otra recibe CU002 o CU003. Nunca quedó una clínica sin administrador.
- Esa prueba encontró que un código de equipo gastado volvía a servir. Corregido en el quick 261223-a1k.
- La revisión encontró que una casilla sin marcar casi no se veía (1,25:1). Corregida en el tema para toda la app, con prueba.

## Sin comprobar

- Android: el emulador no arranca en este equipo (WHPX, acceso denegado). Falta ver el borrado de la caché y de los recordatorios.

## Límites

- Falta la página web para pedir la eliminación, que exige Google Play.
- No hay aviso automático: soporte revisa cada semana.
- Las copias de seguridad y la auditoría de Supabase conservan datos hasta que vencen.
