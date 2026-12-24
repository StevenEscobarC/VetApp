---
phase: 10-trabajo-sin-conexion
plan: 01
status: complete
completed: 2026-12-23
---

# Fase 10: Trabajo sin conexión, etapa 1

## Objetivo

El veterinario que trabaja en campo sin señal puede consultar sus pacientes y registrar consultas; lo registrado se sube cuando vuelve la señal, sin duplicarse ni perderse.

## Qué se entrega

- **Lectura sin señal:** agenda, pacientes, clientes, historia clínica y carné ya vistos se abren desde una copia en el celular. "Guardar en este celular" descarga todos los pacientes antes de salir.
- **Consultas sin señal:** se escriben primero en el celular y luego se envían. Cada una lleva un identificador creado en el celular; el servidor reconoce los reintentos.
- **Aviso permanente** encima de la barra inferior: sin conexión, fecha de los datos y registros por subir o rechazados.
- **Más > Trabajo sin conexión:** descarga, lista por subir, reintentar, descartar y qué se puede hacer sin señal.
- **Cerrar sesión** avisa si hay registros por subir o si no hay señal.
- **Servidor:** `registrar_consulta`, `registrar_dosis`, `registrar_mascota` y `registrar_cliente_con_mascota` aceptan el identificador del celular y son repetibles sin duplicar (`10-DELTA.sql`).

## Decisiones

- La copia es por usuario y se borra al cerrar sesión. La cola de pendientes se conserva, porque es la única copia de ese trabajo.
- La copia queda fuera del respaldo de Android.
- La conexión se deduce de las peticiones reales, no de un detector de red.
- Sin paquetes nuevos descargados: los que se declaran ya venían como dependencias transitivas.

## Límites conocidos

- Sin señal solo se registran consultas. Crear pacientes o citas, vacunas, cobros, inventario y fotos necesita señal.
- La subida ocurre con la app abierta, no en segundo plano.
- La copia dura 30 días. El servidor rechaza una consulta con fecha de más de 30 días.
- Un celular con el reloj muy atrasado puede verse como "Sin conexión" aunque tenga señal.
- Una consulta pendiente de un paciente sin copia aparece en Trabajo sin conexión, pero no en su historia.
- En la versión web la copia vive en memoria y se pierde al recargar; la cola de pendientes sí se conserva.
