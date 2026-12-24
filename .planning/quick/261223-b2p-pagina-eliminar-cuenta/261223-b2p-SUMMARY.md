---
quick_id: 261223-b2p
description: Página web para eliminar la cuenta sin la app (VET-132)
status: incomplete
date: 2026-12-23
---

# Quick 261223-b2p

Google Play exige una dirección web donde se pueda eliminar la cuenta sin instalar la app. La página `public_carne/eliminar-cuenta/` pide correo y contraseña, muestra qué se borra y qué se conserva según el caso, y usa las mismas RPC que la app. La sesión solo vive en la memoria de la página.

**Sin publicar.** Está en la rama `quick/261223-b2p-pagina-eliminar`: al llegar a `master` se despliega sola. Antes hay que crear la variable de repositorio `SUPABASE_PUBLISHABLE_KEY` (ver README).

## Comprobado

- `node --test test/web/*.mjs`: 16 pasan.
- En local contra el servidor real, con cuentas desechables: contraseña errada, dueño, colega, retirado, único administrador (bloqueado) y único veterinario con la casilla obligatoria. Sin restos en la base.
- Con la red cortada justo al eliminar, la página no afirma nada: ofrece "Comprobar" y luego confirma la eliminación.
- El paso del despliegue rechaza una clave secreta o vacía.

## Sin comprobar

- El workflow completo en GitHub y la página publicada.
- Lector de pantalla y navegadores distintos de Chromium.

## Límites

- Quien olvidó la contraseña debe cambiarla primero en la app.
- Los textos por caso están repetidos en la app y en la página: si cambia uno, cambia el otro.
