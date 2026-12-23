---
quick_id: 261222-z9j
description: Eliminar la cuenta desde la app: servidor (VET-132)
status: incomplete
date: 2026-12-22
---

# Quick 261222-z9j

La parte de servidor está en vivo desde el 2026-12-22: RPC `mi_cuenta_resumen`, `eliminar_mi_cuenta`, `cuentas_por_borrar`, `purgar_clinica` y la Edge Function `borrar-acceso`. Las pantallas siguen en construcción.

Decisión del usuario: si se va el único veterinario, la clínica se congela 30 días y soporte la borra después. Pasos en `SOPORTE.md`.

## Comprobado

- En vivo: `RLS SMOKE: PASS (369 checks) - cambios revertidos`.
- Función: 401 sin sesión o con un token falso, 200 con sesión, 405 con otro método.
- Con cuentas desechables reales: pide confirmar el cierre, la sesión viva deja de leer datos, el ingreso queda rechazado, el mismo correo se registra de nuevo sin ver lo anterior, y un dueño se elimina por completo.
- Purga: se niega antes de 30 días y con otro nombre; después borra solo esa clínica. Los conteos volvieron a los de antes.

## Sin comprobar

- Dos eliminaciones simultáneas en la misma clínica.

## Límites

- No hay aviso automático: soporte revisa cada semana.
- Las copias de seguridad y la auditoría de Supabase conservan datos hasta que vencen.
