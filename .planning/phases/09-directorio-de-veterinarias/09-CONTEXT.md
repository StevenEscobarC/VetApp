# Phase 9: Directorio de Veterinarias - Context

**Gathered:** 2026-11-30
**Status:** Ready for planning
**Modo:** decisiones tomadas por el orquestador con la opción recomendada en cada punto, por instrucción permanente del usuario ("no esperes confirmación mía, siempre haz lo recomendado", 2026-11-14). Cada decisión cita lo que la apoya.

<domain>
## Phase Boundary

El dueño de mascotas (rol CLIENTE) deja de tener una pantalla vacía. Puede:
- explorar y buscar las veterinarias de la plataforma;
- ver su detalle;
- dejar una reseña;
- iniciar "Agendar cita";
- vincular su cuenta con el registro que su veterinario ya creó (código de 6 dígitos de CLI-05), para ver sus mascotas.

Requisitos: DIR-01..06, REV-01..05.

Fuera de alcance:
- pagos;
- chat;
- mapa o geolocalización;
- moderación de reseñas por la plataforma;
- respuesta del veterinario a una reseña;
- notificaciones push;
- historia clínica visible para el dueño;
- reseñas limitadas a quien tuvo cita (regla futura, ver D-12).

</domain>

<decisions>
## Implementation Decisions

### Experiencia del cliente
- **D-01:** El CLIENTE entra a su propio shell con 3 pestañas: **Veterinarias** (directorio), **Mis mascotas** y **Cuenta**. Reemplaza `client_home_screen.dart`. Mismo sistema visual de la Fase 8 (núcleo `lib/core`, terracota/crema, modo oscuro con `ColoresTema`).
- **D-02:** El veterinario no ve nada nuevo en su navegación, salvo lo que piden D-09 (solicitudes) y D-05 (ajustes del directorio).

### Directorio (DIR-01..04)
- **D-03:** Los datos del directorio salen de **una RPC `security definer` `directorio_clinicas()`**. Las RLS de `clinicas` siguen privadas, y la RPC devuelve solo campos públicos:
  - id, nombre, ciudad, dirección, teléfono, horario y logo;
  - calificación promedio redondeada a 1 decimal, y número de reseñas.

  Solo aparecen clínicas con al menos un veterinario activo y `visible_en_directorio = true`. El detalle sale de `directorio_clinica(id)`, con las reseñas recientes paginadas.
- **D-04:** **El logo se muestra solo si el plan lo permite** (PLAN-04, Fase 5.1). En Gratis va un avatar con la inicial.
- **D-05:** **Visibilidad.** Nueva columna `clinicas.visible_en_directorio boolean default false` (era `true` hasta el 22/12/2026; cambiado en quick 261222-vod: la clínica nace oculta y su admin la enciende) y un interruptor para el admin en "Datos de la clínica" ("Mostrar mi clínica en el directorio"). También una columna opcional `clinicas.horario text` (texto libre, máximo 200 caracteres) editable ahí mismo. Si está vacío, el detalle no muestra horario.
- **D-06:** **Búsqueda instantánea en el cliente** sobre la lista cargada:
  - sin tildes y sin distinguir mayúsculas;
  - por nombre o ciudad;
  - filtro de ciudad con chips (`AppFilterChip`) armados con las ciudades distintas.

  Orden: calificación descendente y luego nombre. El volumen es pequeño y no hace falta búsqueda en el servidor.
- **D-07:** **Estados:**
  - cargando: esqueletos;
  - error: "Reintentar";
  - sin conexión: el texto D-14 de la Fase 8;
  - sin resultados: "No encontramos veterinarias con ese nombre o ciudad."

### Agendar cita (DIR-05)
- **D-08:** "Agendar cita" en el detalle depende de si el cliente está vinculado a esa clínica:
  - **Vinculado (D-10):** abre un formulario de **solicitud**:
    - mascota (de las suyas en esa clínica);
    - fecha preferida;
    - franja (mañana o tarde);
    - motivo opcional.

    Crea una cita en estado `solicitada`, que el esquema ya reserva para la Fase 9, mediante la RPC `solicitar_cita`. La cita no ocupa agenda hasta que el veterinario la acepta.
  - **No vinculado:** muestra "Contactar por WhatsApp" con un mensaje precargado y "Llamar" con el teléfono de la clínica. No se crean registros.
- **D-09:** **El veterinario ve las solicitudes** en Agenda, en una sección "Solicitudes" con contador. Al aceptar, elige hora y la cita pasa a `pendiente` o `confirmada` (transición ya documentada en el esquema). Al rechazar, pasa a `cancelada` con motivo opcional. Las solicitudes entran en la invalidación de Inicio (D-13 de la Fase 8) y nunca cuentan como "próximas" hasta aceptarse.

### Vinculación (DIR-06)
- **D-10:** "Vincular con mi veterinario" está en Mis mascotas y en Cuenta. El cliente escribe el código de 6 dígitos de CLI-05.
  - La RPC `vincular_cliente(codigo)` asigna `clientes.perfil_id = auth.uid()`, consume el código (un solo uso) y limita los intentos: 5 fallidos por hora devuelven un error claro.
  - Un cliente puede vincularse a varias clínicas.
  - Un registro de cliente ya vinculado a otro perfil no se puede reclamar.
- **D-11:** **Mis mascotas (solo lectura):**
  - las mascotas de los registros vinculados, agrupadas por clínica;
  - nombre, especie, edad y próximas citas;
  - el **carné de vacunas** (reutiliza el carné y PDF de la Fase 5).

  Sin historia clínica (privacidad, fuera de alcance), sin cobros y sin edición.

### Reseñas (REV-01..05)
- **D-12:** **Tabla `resenas`:**
  - columnas: `clinica_id`, `autor_id` (perfil CLIENTE), `estrellas` 1–5, `comentario` opcional (máximo 500), `created_at` y `updated_at`;
  - **única por (clinica_id, autor_id)**, así que volver a calificar hace upsert y edita (REV-02).

  Solo un perfil `CLIENTE` puede reseñar; los veterinarios nunca, ni siquiera a otras clínicas. La regla "solo con cita real" queda documentada como futura y no se exige en v1 (nota de alcance del ROADMAP).
- **D-13:** **RLS:**
  - SELECT para `authenticated` (REV-03);
  - INSERT, UPDATE y DELETE solo `autor_id = auth.uid()` con rol CLIENTE (REV-04).

  El autor se muestra como nombre + inicial del apellido, nunca el correo. El promedio y el conteo los calcula el servidor en la RPC (REV-05), y el smoke verifica que el promedio coincide con `avg(estrellas)`.
- **D-14:** El cliente puede borrar su reseña. La clínica no puede borrar ni responder reseñas en v1.

### Plan y permisos
- **D-15:** El directorio, las reseñas y las solicitudes no tienen límite de plan: el efecto de red beneficia a todas las clínicas. Aceptar o rechazar solicitudes es una escritura, así que en solo lectura lleva candado (ControlEscritura, Fase 5.1).
- **D-16:** El smoke crece con bloques T41+ que cubren:
  - campos públicos de la RPC, sin fuga de NIT ni de datos de clientes;
  - visibilidad;
  - unicidad y propiedad de las reseñas;
  - promedio;
  - vinculación de un solo uso con límite de intentos;
  - `solicitar_cita` solo con mascota vinculada;
  - aceptar y rechazar solo por un veterinario de la clínica.

### Claude's Discretion
- Forma exacta de las RPC (JSON o columnas) y paginación de reseñas.
- Layout de las tarjetas del directorio y del detalle, dentro del UI-SPEC.
- Si el límite de intentos de vinculación se guarda en una tabla o se calcula.

</decisions>

<canonical_refs>
## Canonical References

- `.planning/ROADMAP.md`, Phase 9: objetivo, 6 criterios de éxito y nota de alcance.
- `.planning/REQUIREMENTS.md`: DIR-01..06, REV-01..05 y CLI-05.
- `.planning/design/DESIGN-REFERENCE.md` y `vetapp-mobile-designs.html` (pantallas del cliente si existen).
- `.planning/phases/08-dashboard-y-dise-o-visual/08-UI-SPEC.md`: reglas de barrido y modo oscuro.
- `.planning/phases/05.1-planes-y-l-mites/05.1-CONTEXT.md`: PLAN-04 (logo por plan) y D-12 (solo lectura).
- `.planning/phases/04-agenda/` (o el directorio de la Fase 4): estados de cita, y `supabase/schema.sql` líneas 545–680 (`solicitada`).
- `supabase/schema.sql`: `clinicas`, `perfiles` (rol CLIENTE), `clientes.codigo_vinculacion` (CLI-05).
- `.claude/skills/arquitecto-vetapp/SKILL.md` y `references/modelo-dominio.md`.

</canonical_refs>

<deferred>
## Deferred Ideas

- Reseña solo tras una cita completada.
- Respuesta de la clínica a reseñas.
- Reportar reseñas abusivas.
- Mapa, geolocalización y "cerca de mí".
- Historia clínica visible para el dueño.
- Pago en línea al agendar.
- Notificaciones push de solicitud aceptada.
- Que el dueño vea sus cuentas de cobro.

</deferred>

---

*Phase: 09-directorio-de-veterinarias*
*Context gathered: 2026-11-30*
