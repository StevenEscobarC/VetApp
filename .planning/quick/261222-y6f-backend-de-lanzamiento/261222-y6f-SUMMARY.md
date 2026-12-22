---
quick_id: 261222-y6f
status: complete
date: 2026-12-22
---

# Quick 261222-y6f: base de datos para el lanzamiento

Aplicado en vivo el 2026-12-22 desde el SQL Editor, con el texto comprobado contra el commit publicado.

- Las políticas y el permiso de borrar clientes y mascotas ya no existen. Soporte puede borrar desde el SQL Editor.
- Crear una reseña exige haber sido atendido. Las dos reseñas que existían, de cuentas de prueba, quedaron ocultas y conservadas.
- Reportes, bloqueos y consentimiento tienen tabla y funciones propias.
- La tabla de reseñas ya no expone el identificador del autor a otras cuentas.

## Comprobado

- Local: 353 comprobaciones; al quitar cada una de las 46 protecciones, al menos una falla.
- En vivo: `RLS SMOKE: PASS (353 checks) - cambios revertidos`. Sin usuarios del smoke después, y los mismos clientes, mascotas y consultas que antes.

## Soporte

- Ver reportes: `select * from public.resenas_reportadas();`
- Ocultar: `select public.moderar_resena('<id>', true, 'ofensiva');` y con `false` vuelve a mostrarse.
- No hay aviso automático: alguien debe revisar los reportes con regularidad.

## Límites

- Una clínica puede desvincular a un dueño antes de que la califique.
- La casilla de aceptación en el registro espera el texto de la política.
- No volver a pegar un `schema.sql` anterior: restauraría las políticas viejas.
