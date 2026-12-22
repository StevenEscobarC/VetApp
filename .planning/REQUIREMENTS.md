# Requirements: VetApp

**Defined:** 2026-09-24
**Core Value:** El veterinario puede llevar toda su consulta — pacientes, historia clínica, agenda — desde el celular, sin depender de un computador ni de una recepcionista.

## v1 Requirements

Requisitos para el primer release real (reemplazo del UI mockeado por datos reales de Supabase). Cada uno se mapea a una fase del roadmap.

### Fundación (FOUND)

- [x] **FOUND-01**: Existe un proyecto Supabase real en la nube, enlazado al repo, con `schema.sql` aplicado
- [x] **FOUND-02**: La navegación de la app usa `go_router` con las 5 secciones del bottom nav (Inicio, Pacientes, Agenda, Clientes, Más)
- [x] **FOUND-03**: El estado de la app se maneja con Riverpod (`Notifier`/`AsyncNotifier`), sin `setState` directo en pantallas de datos
- [x] **FOUND-04**: Existe una tabla `clientes` independiente de `perfiles`, para que el veterinario pueda registrar clientes sin que estos necesiten autenticarse
- [x] **FOUND-05**: Las políticas RLS de `clinicas`, `perfiles` y `mascotas` están probadas contra el rol `authenticated` (no solo service-role), incluyendo el fix de auto-escalación de privilegios en `perfiles`
- [x] **FOUND-06**: Se elimina el código muerto de la migración Firebase→Supabase (dominio de auth duplicado, `firebase.json`, `google-services.json`, `LoginScreen` duplicado)

### Clientes (CLI)

- [x] **CLI-01**: El veterinario puede crear un cliente (dueño) con nombre y teléfono, sin que el cliente necesite cuenta
- [x] **CLI-02**: El veterinario puede ver y editar los datos de un cliente
- [x] **CLI-03**: El veterinario puede buscar/filtrar clientes por nombre o teléfono
- [x] **CLI-04**: El veterinario puede ver las mascotas asociadas a un cliente
- [x] **CLI-05**: El veterinario puede generar un código/enlace de vinculación desde la ficha del cliente, para que el dueño reclame acceso a sus mascotas registradas cuando cree su propia cuenta (agregado 2026-09-24 — ver DIR-06 en Fase 9 para el lado del cliente)

### Pacientes (PAT)

- [x] **PAT-01**: El veterinario puede crear una ficha de mascota (especie, raza, edad, peso, foto, dueño asociado)
- [x] **PAT-02**: El veterinario puede ver y editar la ficha de una mascota
- [x] **PAT-03**: El veterinario puede subir/cambiar la foto de una mascota (Supabase Storage privado + URL firmada)
- [x] **PAT-04**: El veterinario puede buscar/filtrar mascotas por nombre, dueño o especie
- [x] **PAT-05**: Una mascota puede tener más de un peso registrado en el tiempo (historial de peso)

### Historia clínica (HIST)

- [x] **HIST-01**: El veterinario puede registrar una consulta con campos estructurados (anamnesis, examen físico, diagnóstico, tratamiento, evolución)
- [x] **HIST-02**: El veterinario puede ver la línea de tiempo de consultas de una mascota
- [x] **HIST-03**: El veterinario puede exportar la historia clínica de una mascota a PDF
- [x] **HIST-04**: Los registros de historia clínica son de solo-append (no se editan/borran después de guardados; se corrigen con una entrada nueva)

### Agenda (AGND)

- [x] **AGND-01**: El veterinario puede ver su agenda en vista de día/semana
- [x] **AGND-02**: El veterinario puede crear una cita asociada a un cliente y una mascota
- [x] **AGND-03**: El veterinario puede marcar una cita como confirmada/pendiente/completada
- [x] **AGND-04**: La app envía un recordatorio local (notificación) antes de una cita próxima
- [x] **AGND-05**: El veterinario puede enviar un recordatorio de cita por WhatsApp con un toque (deep-link `wa.me` con mensaje prellenado)
- [x] **AGND-06**: Al completar una cita, se puede crear una entrada de historia clínica vinculada

### Equipo de la clínica (TEAM)

- [x] **TEAM-01**: El admin de la clínica puede invitar a otro veterinario con un código de un solo uso que vence (el vet invitado lo ingresa al registrarse y queda en la misma clínica)
- [x] **TEAM-02**: Dentro de una clínica existen dos roles — admin y veterinario — y solo el admin invita, retira y cambia roles (sin auto-escalación de privilegios; nunca queda una clínica sin admin)
- [x] **TEAM-03**: Al retirar a un veterinario pierde el acceso de inmediato, pero sus consultas/citas/vacunas se conservan con su autoría (desactivar, nunca borrar)
- [x] **TEAM-04**: Cada cita tiene un veterinario asignado (por defecto quien la crea, reasignable); la agenda muestra "Mías" por defecto con filtro "Todas", y los cruces y recordatorios locales se calculan por veterinario
- [x] **TEAM-05**: El perfil del veterinario incluye matrícula profesional opcional (Comvezcol), usada en documentos como el carné de vacunación

### Vacunación (VAC)

- [x] **VAC-01**: El veterinario puede registrar una vacuna/desparasitación aplicada a una mascota (biológico, fecha aplicada)
- [x] **VAC-02**: El sistema calcula automáticamente la próxima fecha de dosis según el protocolo del biológico (no un campo de fecha editable a mano)
- [x] **VAC-03**: El veterinario recibe alerta cuando una mascota tiene una dosis próxima o vencida
- [x] **VAC-04**: El veterinario puede generar un link público de solo lectura con el carné de vacunación de una mascota (sin exponer historia clínica completa)
- [x] **VAC-05**: El dueño puede ver el carné de vacunación compartido sin necesidad de cuenta

### Planes y límites (PLAN)

- [ ] **PLAN-01**: Cada clínica tiene un plan vigente (Gratis, Pro, Clínica por tramo, Beta, o prueba) calculado en el servidor con su vigencia ("pagado hasta", prueba, gracia), y ningún usuario puede cambiar su propio plan
- [ ] **PLAN-02**: En Gratis la clínica puede tener hasta 50 pacientes; al llegar al tope solo se bloquea crear pacientes nuevos (todo lo existente se ve, atiende, vacuna y comparte)
- [ ] **PLAN-03**: El número de veterinarios activos respeta el plan (1 en Gratis/Pro; 2/3/5 en Clínica); generar el primer código en Gratis/Pro abre una prueba Clínica de 30 días (una por clínica); al vencer, tras 15 días de gracia los colegas quedan en solo lectura
- [ ] **PLAN-04**: El logo de la clínica y los protocolos propios solo se usan/crean en Pro y Clínica; al bajar a Gratis el logo se conserva oculto y los links compartidos siguen funcionando
- [ ] **PLAN-05**: Clínica nueva recibe prueba Pro de 30 días; clínicas existentes al desplegar quedan en Beta; el dueño del producto activa/renueva planes (incl. Fundador) con una función de soporte solo para service_role
- [ ] **PLAN-06**: Pantalla Mi plan (todos la ven, solo admin contacta por WhatsApp de soporte, sin precios ni pago en la app), contadores de uso, banner al 80 %/últimos 7 días, hoja explicativa al intentar una acción limitada e insignia del plan en Más

### Inventario (INV)

- [x] **INV-01**: El veterinario puede registrar un producto/insumo con nombre, cantidad y umbral de stock mínimo
- [x] **INV-02**: El veterinario recibe alerta cuando un producto cae por debajo del umbral de stock mínimo
- [x] **INV-03**: El veterinario puede ajustar manualmente la cantidad de un producto

### Facturación (BILL)

- [x] **BILL-01**: El veterinario puede generar una cotización o factura simple en PDF para un cliente
- [x] **BILL-02**: Una factura puede incluir uno o más ítems (servicios/productos) con precio
- [x] **BILL-03**: Al facturar un producto de inventario, el stock se descuenta automáticamente
- [x] **BILL-04**: El veterinario puede marcar una factura como pagada/pendiente

### Dashboard y diseño (DASH)

- [x] **DASH-01**: El veterinario ve un resumen al iniciar sesión (consultas del mes, ingresos del mes, pacientes nuevos)
- [x] **DASH-02**: El veterinario ve sus próximas citas desde el dashboard
- [x] **DASH-03**: El veterinario tiene accesos rápidos para crear paciente, cita o factura desde el dashboard
- [x] **DASH-04**: Todas las pantallas de la app usan el diseño visual definitivo (paleta terracota/crema, tipografía Caprasimo + Figtree) del mockup aprobado

### Directorio de veterinarias (DIR)

<!-- Agregado 2026-09-24 — el cliente deja de estar atado a una sola clínica y puede explorar el directorio de veterinarias de la plataforma. Programado como Fase 9 (al final), después del núcleo de gestión de clínica, porque "Agendar cita" depende de Agenda (Fase 4) y la futura restricción de reseñas a citas reales también. -->

- [x] **DIR-01**: El cliente puede ver un listado de las clínicas activas en la plataforma (nombre, ciudad, dirección, foto/logo si existe, calificación promedio)
- [x] **DIR-02**: El cliente puede buscar veterinarias por nombre o ciudad, con resultados instantáneos mientras escribe
- [x] **DIR-03**: El cliente puede filtrar el listado de veterinarias por ciudad
- [x] **DIR-04**: El cliente puede ver el detalle de una veterinaria (contacto, horario si existe, calificación promedio, reseñas recientes)
- [x] **DIR-05**: Desde el detalle de una veterinaria, el cliente puede iniciar el flujo de "Agendar cita"
- [x] **DIR-06**: El cliente puede vincular su cuenta a un registro de cliente existente usando el código/enlace generado por el veterinario (CLI-05), para ver en "Mis mascotas" las mascotas que el veterinario ya le había registrado

### Reseñas de veterinarias (REV)

<!-- Agregado 2026-09-24 -->

- [x] **REV-01**: El cliente puede dejar una reseña de una clínica (calificación de 1 a 5 estrellas + comentario opcional)
- [x] **REV-02**: Si el cliente ya calificó una clínica, volver a calificarla edita su reseña existente en vez de crear una duplicada (una reseña por cliente por clínica)
- [x] **REV-03**: Cualquier persona autenticada puede leer las reseñas públicas de cualquier clínica
- [x] **REV-04**: Un cliente no puede editar ni borrar la reseña de otro cliente
- [x] **REV-05**: La calificación promedio mostrada en el listado y el detalle coincide con el promedio real de las reseñas de esa clínica

## v2 Requirements

Reconocidos pero diferidos — no forman parte del roadmap actual.

### Diferenciadores avanzados

- **DIFF-01**: Recordatorios automáticos por WhatsApp Business API (sin toque manual del veterinario)
- **DIFF-02**: Facturación electrónica DIAN vía proveedor autorizado (Siigo/Alegra/Factus)
- **DIFF-03**: Notas de voz transcritas automáticamente a historia clínica
- **DIFF-04**: Sugerencias de dosificación asistidas por IA, basadas en tabla determinística (nunca cálculo libre de un LLM)
- **DIFF-05**: Modo offline con sincronización en segundo plano

### Escalamiento

- **SCALE-01**: App complementaria para el dueño de la mascota (ver historial, citas, carné) — el subconjunto de directorio + reseñas (DIR-*, REV-*) ya se adelantó a la Fase 9; lo que queda diferido aquí es ver historial clínico/carné propio y gestionar citas desde el lado del dueño
- **SCALE-02**: ~~Multi-usuario / multi-veterinario por clínica~~ — adelantado a v1 como TEAM-01..05 (Fase 4.1, 2026-10-01); queda diferido aquí: rol auxiliar/recepcionista y un veterinario en varias clínicas a la vez
- **SCALE-03**: Telemedicina veterinaria (videollamada de seguimiento)

## Out of Scope

Exclusiones explícitas. Documentadas para prevenir scope creep.

| Feature | Reason |
|---------|--------|
| Agenda multi-recurso (salas, equipos) | Sobre-ingeniería para esta etapa. Nota: varios veterinarios por clínica SÍ entra en v1 (TEAM-*, Fase 4.1, decidido 2026-10-01) |
| App para dueños de mascotas (login propio) | Duplica superficie de producto (segunda app, segundo auth) antes de validar el producto core del veterinario. Distinto del directorio+reseñas (DIR-*/REV-*, Fase 9): eso reutiliza el rol CLIENTE ya existente en la misma app, no crea una app ni un login separado |
| Telemedicina / videollamada | Conflicto directo con el perfil rural/offline objetivo; infraestructura de video no es prioridad |
| DIAN construido in-house (sin proveedor autorizado) | Requiere habilitación legal/técnica compleja; se integra vía proveedor autorizado, nunca se construye desde cero |
| Dosificación por IA sin tabla determinística | Riesgo de seguridad animal y responsabilidad legal — solo con tabla de referencia validada, nunca cálculo libre de LLM |
| Inventario multi-bodega / por lote | Sobre-ingeniería para un veterinario solo; se reevalúa solo si un cliente real lo pide por razones regulatorias |
| Sincronización en tiempo real (estilo Google Docs) | Conflicto directo con el diseño offline-first futuro — no se puede tener sync en vivo y escritura offline-durable con la misma arquitectura simple |

## Traceability

| Requirement | Phase | Status |
|-------------|-------|--------|
| FOUND-01..06 | Phase 1 — Fundación | Complete |
| CLI-01..05 | Phase 2 — Clientes y Pacientes | Complete |
| PAT-01..05 | Phase 2 — Clientes y Pacientes | Complete |
| HIST-01..04 | Phase 3 — Historia Clínica | Complete |
| AGND-01..06 | Phase 4 — Agenda y Citas | Pending |
| TEAM-01..05 | Phase 4.1 — Equipo de la clínica | Complete |
| VAC-01..05 | Phase 5 — Vacunación y Desparasitación | Complete |
| PLAN-01..06 | Phase 5.1 — Planes y límites | Pending |
| INV-01..03 | Phase 6 — Inventario | Complete |
| BILL-01..04 | Phase 7 — Facturación | Complete |
| DASH-01..04 | Phase 8 — Dashboard y Diseño Visual | Complete |
| DIR-01..06 | Phase 9 — Directorio de Veterinarias | Complete |
| REV-01..05 | Phase 9 — Directorio de Veterinarias | Complete |

**Coverage:**
- v1 requirements: 64 total (41 originales + 10 de DIR/REV + CLI-05/DIR-06 de vinculación de cuenta, agregadas 2026-09-24 + TEAM-01..05, agregadas 2026-10-01)
- Mapped to phases: 64/64 ✓
- Unmapped: 0 ✓

---
*Requirements defined: 2026-09-24*
*Last updated: 2026-10-01 after adding Phase 4.1 (Equipo de la clínica)*
