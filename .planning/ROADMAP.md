# Roadmap: VetApp

## Overview

VetApp pasa de ser una app Flutter con UI mockeada a una herramienta real de gestión veterinaria sobre Supabase. El camino empieza asegurando la base (backend en la nube, RLS probado, Riverpod/go_router realmente conectados) porque todo lo demás depende de esa base siendo confiable. Sobre esa fundación se construyen, en orden de dependencia, los registros centrales (clientes y pacientes) de los que dependen la historia clínica, la agenda, la vacunación y la facturación. El inventario se resuelve en paralelo a esas fases porque solo depende de la fundación. Facturación cierra el ciclo operativo (consulta → cobro → descuento de stock). El dashboard y la aplicación final del diseño visual van al final porque agregan datos de todos los módulos anteriores y no pueden mostrarse como "reales" hasta que el resto lo sea.

## Phases

**Phase Numbering:**

- Integer phases (1, 2, 3): Planned milestone work
- Decimal phases (2.1, 2.2): Urgent insertions (marked with INSERTED)

Decimal phases appear between their surrounding integers in numeric order.

- [x] **Phase 1: Fundación** - Proyecto Supabase real, RLS probado y Riverpod/go_router realmente conectados (completed 2026-09-24)
- [x] **Phase 2: Clientes y Pacientes** - CRUD real de dueños y mascotas con foto y búsqueda
 (completed 2026-09-26)

- [x] **Phase 3: Historia Clínica** - Registro estructurado, línea de tiempo y exportación a PDF por paciente
 (completed 2026-10-01)

- [x] **Phase 4: Agenda y Citas** - Calendario de citas con recordatorios locales y por WhatsApp (completed 2026-10-01)
- [x] **Phase 4.1: Equipo de la clínica** (INSERTED) - Varios veterinarios por clínica: invitación por código, roles admin/veterinario, agenda por veterinario
 (completed 2026-10-02)
- [x] **Phase 5: Vacunación y Desparasitación** - Carné digital con cálculo automático de próxima dosis y enlace compartible
 (completed 2026-10-03)
- [x] **Phase 5.1: Planes y límites** (INSERTED) - Suscripción por clínica: límites de pacientes/miembros, pantalla Mi plan (sin pago en la app), oferta Clínica al invitar
 (completed 2026-10-31)
- [x] **Phase 6: Inventario** - Control de stock de medicamentos/insumos con alertas de mínimo (completed 2026-11-13)
- [x] **Phase 7: Facturación** - Cotizaciones/facturas en PDF con descuento automático de inventario (completed 2026-11-16)
- [x] **Phase 8: Dashboard y Diseño Visual** - Resumen operativo real y diseño terracota/crema aplicado a toda la app
- [x] **Phase 9: Directorio de Veterinarias** - El cliente explora, busca y califica las clínicas de la plataforma, con reseñas públicas (completed 2026-12-22)
- [ ] **Phase 10: Trabajo sin conexión** - Consultar pacientes y registrar consultas sin señal; etapa 1 en código, falta la prueba en Android
- [ ] **Phase 11: Mejoras de valor** - Mascota fallecida, cómo pagar y fórmula en PDF; en código, falta verlas en un dispositivo

## Phase Details

### Phase 1: Fundación

**Goal**: Existe un backend Supabase real y confiable (RLS probado contra el rol `authenticated`) y la app usa Riverpod/go_router de verdad para estado y navegación, en vez de mocks y `setState`/`Navigator` directos.
**Mode:** mvp
**Depends on**: Nothing (first phase)
**Requirements**: FOUND-01, FOUND-02, FOUND-03, FOUND-04, FOUND-05, FOUND-06
**Success Criteria** (what must be TRUE):

  1. La app se conecta a un proyecto Supabase real en la nube (no mock/local) con `schema.sql` aplicado
  2. La navegación de la app usa `go_router` con las 5 secciones del bottom nav, y las pantallas de datos manejan su estado con Riverpod (`Notifier`/`AsyncNotifier`), sin `setState` directo
  3. El veterinario puede crear un cliente en una tabla `clientes` independiente de `perfiles`, sin que el cliente necesite autenticarse
  4. Las políticas RLS de `clinicas`, `perfiles` y `mascotas` bloquean el acceso entre clínicas cuando se prueban como rol `authenticated` (no solo service-role), y `perfiles` no permite auto-escalación de privilegios
  5. No queda código muerto de la migración Firebase→Supabase (`firebase.json`, `google-services.json`, dominio de auth duplicado, `LoginScreen` duplicado)

**Plans**: 6 plans

Plans:
**Wave 1**

- [x] 01-01-PLAN.md — Harden schema.sql (clientes, mascotas->clientes, perfiles_update fix), RLS smoke test, apply to cloud project (BLOCKING human step)
- [x] 01-02-PLAN.md — Walking skeleton core: Riverpod auth AsyncNotifier, go_router 5-tab shell, real Inicio (test-first)
- [x] 01-03-PLAN.md — Terracota/crema palette + Caprasimo/Figtree typography tokens
- [x] 01-04-PLAN.md — Remove Firebase config/Gradle plugin and dead auth domain layer

**Wave 2** *(blocked on Wave 1 completion)*

- [x] 01-05-PLAN.md — Auth screens on Riverpod/go_router with brand block; delete AuthGate + mock home

**Wave 3** *(blocked on Wave 2 completion)*

- [x] 01-06-PLAN.md — README + full gate + human-verified skeleton run on a real device

**UI hint**: yes

### Phase 2: Clientes y Pacientes

**Goal**: El veterinario puede gestionar clientes y mascotas reales de principio a fin, sin datos mockeados.
**Mode:** mvp
**Depends on**: Phase 1
**Requirements**: CLI-01, CLI-02, CLI-03, CLI-04, CLI-05, PAT-01, PAT-02, PAT-03, PAT-04, PAT-05
**Success Criteria** (what must be TRUE):

  1. El veterinario puede crear un cliente (dueño) con nombre y teléfono, sin que el cliente necesite cuenta
  2. El veterinario puede ver, editar y buscar/filtrar clientes por nombre o teléfono
  3. El veterinario puede ver las mascotas asociadas a un cliente
  4. El veterinario puede crear, ver y editar la ficha de una mascota (especie, raza, edad, peso, foto, dueño)
  5. El veterinario puede subir/cambiar la foto de una mascota (Storage privado + URL firmada), ver el historial de peso en el tiempo, y buscar/filtrar mascotas por nombre, dueño o especie
  6. El veterinario puede generar un código/enlace de vinculación desde la ficha del cliente para que el dueño reclame acceso a sus mascotas cuando cree su cuenta (habilita DIR-06 en Fase 9)

**Plans**: 10 plans

Plans:
**Wave 1**

- [x] 02-01-PLAN.md — Schema delta (foto_path, mascota_pesos, link-code columns, 3 security-invoker RPCs, private mascota-fotos bucket + Storage RLS), 53-check RLS smoke test, apply to cloud project (BLOCKING human step)
- [x] 02-02-PLAN.md — Photo packages legitimacy gate (BLOCKING human step) + install (cached_network_image ^3.4.1) + Android/iOS camera permissions
- [x] 02-03-PLAN.md — Slice: Clientes list with instant debounced search (CLI-03)

**Wave 2** *(blocked on Wave 1 completion)*

- [x] 02-04-PLAN.md — Slice: combined alta cliente+mascota in one screen via atomic RPC (CLI-01, PAT-01)

**Wave 3** *(blocked on Wave 2 completion)*

- [x] 02-05-PLAN.md — Slice: camera-first pet photo in the alta, private Storage + cacheKey rule (PAT-03)
- [x] 02-06-PLAN.md — Slice: Pacientes list with two-step search by nombre/dueño/especie + species chips (PAT-04)
- [x] 02-07-PLAN.md — Slice: client ficha — edit, their pets, 'Vincular cuenta' 6-digit code (CLI-02, CLI-04, CLI-05)

**Wave 4** *(blocked on Wave 3 completion)*

- [x] 02-08-PLAN.md — Slice: pet ficha — data, append-only weight history, photo replacement, list thumbnails/navigation (PAT-02, PAT-03, PAT-05)

**Wave 5** *(blocked on Wave 4 completion)*

- [x] 02-09-PLAN.md — Slice: 'Nueva mascota' for existing owner (D-03) + pet edit form (PAT-01, PAT-02)

**Wave 6** *(blocked on Wave 5 completion)*

- [x] 02-10-PLAN.md — README + full gate + validation sign-off + human-verified device UAT against the live backend

**UI hint**: yes

### Phase 3: Historia Clínica

**Goal**: El veterinario puede llevar una historia clínica digital estructurada, trazable y exportable por paciente.
**Mode:** mvp
**Depends on**: Phase 2
**Requirements**: HIST-01, HIST-02, HIST-03, HIST-04
**Success Criteria** (what must be TRUE):

  1. El veterinario puede registrar una consulta con campos estructurados (anamnesis, examen físico, diagnóstico, tratamiento, evolución)
  2. El veterinario puede ver la línea de tiempo de consultas de una mascota
  3. El veterinario puede exportar la historia clínica de una mascota a PDF
  4. Las entradas de historia clínica guardadas no se pueden editar ni borrar — las correcciones se hacen con una entrada nueva

**Plans**: 6 plans

Plans:
**Wave 1**

- [x] 03-01-PLAN.md — Schema delta (append-only consultas + RLS, atomic registrar_consulta RPC feeding mascota_pesos), 70-check RLS smoke test, apply to cloud project (BLOCKING human step)
- [x] 03-02-PLAN.md — PDF packages legitimacy gate (BLOCKING human step) + install exact pins pdf 3.12.0 / printing 5.14.3
- [x] 03-03-PLAN.md — Slice: 'Nueva consulta' from the pet ficha — reconciled Consulta entity, repository/RPC, 2-required-field form, weight feeds weight history (HIST-01, HIST-04, D-02, D-03)

**Wave 2** *(blocked on Wave 1 completion)*

- [x] 03-04-PLAN.md — Slice: clinical timeline inline in the pet ficha, newest first, expandable, no edit/delete (HIST-02, HIST-04)

**Wave 3** *(blocked on Wave 2 completion)*

- [x] 03-05-PLAN.md — Slice: export the whole history to PDF via the native share sheet (HIST-03, D-04, D-05)

**Wave 4** *(blocked on Wave 3 completion)*

- [x] 03-06-PLAN.md — README + full gate + HIST-04 structural check + validation sign-off + human-verified device UAT against the live backend

**UI hint**: yes

### Phase 4: Agenda y Citas

**Goal**: El veterinario puede gestionar su agenda de citas y avisar a sus clientes, sin depender de una recepcionista.
**Mode:** mvp
**Depends on**: Phase 2, Phase 3
**Requirements**: AGND-01, AGND-02, AGND-03, AGND-04, AGND-05, AGND-06
**Success Criteria** (what must be TRUE):

  1. El veterinario puede ver su agenda en vista de día/semana
  2. El veterinario puede crear una cita asociada a un cliente y una mascota
  3. El veterinario puede marcar una cita como confirmada/pendiente/completada
  4. El veterinario recibe un recordatorio local (notificación) antes de una cita próxima
  5. El veterinario puede enviar un recordatorio de cita por WhatsApp con un toque (deep-link `wa.me` con mensaje prellenado)
  6. Al completar una cita, el veterinario puede crear una entrada de historia clínica vinculada

**Plans**: 11 plans

Plans:
**Wave 1**

- [x] 04-01-PLAN.md — Backend: citas + cita_mascotas, RLS, crear_cita/actualizar_cita, registrar_consulta(p_cita_id), 95-check smoke test + human apply (vetapp-supabase)
- [x] 04-02-PLAN.md — Platform: notification/url_launcher/prefs deps, es_CO localization, Android desugaring + receivers, APK build spike
- [x] 04-03-PLAN.md — Ver agenda: Bogotá time utils, Cita entity, read repository, AgendaScreen (day strip, hourly list, Próxima, states)
- [x] 04-04-PLAN.md — Phone normalization (+57) with soft warning, 'Agendar cita' on fichas, combined-alta return mode

**Wave 2** *(blocked on Wave 1 completion)*

- [x] 04-05-PLAN.md — Crear cita: form with cliente search, multi-mascota, motivo/duración, first free slot, domicilio, overlap warning

**Wave 3** *(blocked on Wave 2 completion)*

- [x] 04-06-PLAN.md — Estados + detalle + editar: Confirmar/No asistió/Cancelar/Reabrir with Deshacer, CitaDetailScreen, edit mode
- [x] 04-07-PLAN.md — Local reminders core: plan builder, flutter_local_notifications service, idempotent resync, sign-out cancel, tap-to-open

**Wave 4** *(blocked on Wave 3 completion)*

- [x] 04-08-PLAN.md — WhatsApp (wa.me D-14) individual + 'Recordar a todos los de mañana', Cómo llegar (Maps)

**Wave 5** *(blocked on Wave 4 completion)*

- [x] 04-09-PLAN.md — Completar cita -> consulta(s) vinculadas (prefill, one per mascota, Completar sin consulta)
- [x] 04-10-PLAN.md — Permission rationale after first cita, denied banner, Más > Recordatorios (15/30/60/120)

**Wave 6** *(blocked on Wave 5 completion)*

- [x] 04-11-PLAN.md — Integrated gate, live embed probe, vetapp-brand-ui audit, device UAT

**UI hint**: yes

### Phase 04.1: Equipo de la clínica (INSERTED)

**Goal**: Una clínica puede tener varios veterinarios que comparten pacientes, clientes, historia clínica y agenda, sin que nadie pueda escalar privilegios ni borrar la autoría clínica de otro, y sin agregar fricción al veterinario independiente que trabaja solo.
**Mode:** mvp
**Depends on**: Phase 4
**Requirements**: TEAM-01, TEAM-02, TEAM-03, TEAM-04, TEAM-05
**Success Criteria** (what must be TRUE):

  1. El admin genera un código de invitación (un solo uso, vence en 72 h) y un veterinario nuevo que se registra con él queda en la misma clínica viendo sus datos
  2. Un veterinario no-admin no puede cambiar su propio rol, unirse a otra clínica ni retirar a otros (probado en `rls_smoke_test.sql`)
  3. Al retirar a un veterinario pierde acceso de inmediato; sus consultas, citas y vacunas siguen visibles con "Atendió: Dr(a). X" (ya no hay `ON DELETE CASCADE` que borre historia clínica)
  4. La agenda muestra "Mías" por defecto con filtro "Todas" (solo visible con 2+ veterinarios); cruces y recordatorios locales son por veterinario asignado; el WhatsApp va firmado por el veterinario asignado
  5. Un veterinario que trabaja solo no ve ningún cambio en su flujo (sin selectores ni filtros nuevos)
**Plans:** 11/11 plans complete
**UI hint**: yes

Plans:
- [x] 04.1-01-PLAN.md — Schema delta Fase 4.1 (membresía, invitaciones, roles, retiro, citas por vet, RESTRICT, autoría) + smoke P1..P30 + aplicar en SQL Editor [BLOCKING]
- [x] 04.1-02-PLAN.md — Más > Equipo visible (AuthProfile, providers de equipo, gate D-00, VetAvatar)
- [x] 04.1-03-PLAN.md — Registro con código de invitación
- [x] 04.1-04-PLAN.md — Invitar: generar/compartir (share_plus)/copiar/revocar código
- [x] 04.1-05-PLAN.md — Agenda "Mías | Todas" con marcador por veterinario y cruces por vet
- [x] 04.1-06-PLAN.md — "Atendió: Dr(a). X" en historia clínica + Mi perfil con matrícula
- [x] 04.1-07-PLAN.md — Roles y retiro (reasignar citas D-15, salir D-14)
- [x] 04.1-08-PLAN.md — Asignar/reasignar cita a un colega
- [x] 04.1-09-PLAN.md — Recordatorios por veterinario y WhatsApp firmado por el asignado
- [x] 04.1-10-PLAN.md — Acceso revocado (crear mi clínica / unirme con código)
- [x] 04.1-11-PLAN.md — Gate + probe en vivo + auditoría de marca + UAT vetapp-qa

### Phase 5: Vacunación y Desparasitación

**Goal**: El veterinario puede llevar el carné de vacunación/desparasitación de cada mascota con alertas automáticas, y compartirlo sin exponer la historia clínica completa.
**Mode:** mvp
**Depends on**: Phase 2, Phase 4.1 (las dosis registran qué veterinario las aplicó; matrícula del vet en el carné)
**Requirements**: VAC-01, VAC-02, VAC-03, VAC-04, VAC-05
**Success Criteria** (what must be TRUE):

  1. El veterinario puede registrar una vacuna/desparasitación aplicada a una mascota (biológico, fecha aplicada)
  2. La próxima fecha de dosis se calcula automáticamente según el protocolo del biológico (no es un campo editable a mano)
  3. El veterinario recibe una alerta cuando una mascota tiene una dosis próxima o vencida
  4. El veterinario puede generar un link público de solo lectura con el carné de vacunación de una mascota, sin exponer la historia clínica completa
  5. El dueño puede ver el carné de vacunación compartido sin necesidad de cuenta

**Plans**: 17 plans

Plans:
**Wave 1**

- [x] 05-01-PLAN.md — Schema delta Fase 5: protocolos (semillas), dosis append-only, alertas, enlaces, _carne_filas (fuente única) y 15 RPCs
- [x] 05-02-PLAN.md — Contrato Dart: entidades derivadas, VacunaFailure, WhatsApp, DosisEstadoChip, SupabaseVacunaRepository, fake
- [x] 05-03-PLAN.md — Superficie pública: Edge Function `carne` (JSON) + página estática GitHub Pages + workflow

**Wave 2** *(blocked on Wave 1 completion)*

- [x] 05-05-PLAN.md — Registrar dosis (/dosis/nueva): biológico, fecha, chips de duración, Otro, externa, próxima calculada
- [x] 05-06-PLAN.md — Compartir carné: enlace permanente, WhatsApp, hoja nativa, PDF "Hecho con VetApp", regenerar
- [x] 05-14-PLAN.md — Logo de la clínica (D-26..D-28): logo_path, bucket privado clinica-logos, RPC actualizar_clinica solo admin, logo_path en el carné + contrato Dart (lib/features/clinic)

**Wave 3** *(blocked on Wave 2 completion)*

- [x] 05-04-PLAN.md — Smoke Q1..Q48 (193 checks, incl. logo) + sondas + [BLOCKING] aplicar en vivo (MCP) y pegar smoke
- [x] 05-07-PLAN.md — Carné en la ficha (/pacientes/:id/carne), tarjetas por biológico, anular con motivo, badge
- [x] 05-08-PLAN.md — Más > Protocolos (catálogo editable, solo admin en multi-vet)
- [x] 05-09-PLAN.md — Vacunas pendientes (/vacunas): Recordar/Agendar/Registrar/Descartar-posponer
- [x] 05-10-PLAN.md — Completar cita -> registrar dosis vinculada a la cita

**Wave 4** *(blocked on Wave 3 completion)*

- [x] 05-12-PLAN.md — Tarjeta Inicio, acceso rápido "Vacunar" (Inicio/Agenda) y badges en lista de pacientes
- [x] 05-15-PLAN.md — Más > Datos de la clínica: el admin edita nombre/ciudad/dirección/teléfono y el logo (cámara/galería, recorte cuadrado, comprimido)
- [x] 05-16-PLAN.md — Logo de la clínica en el carné de la app y en el PDF (+ Caprasimo en el PDF, respaldo Figtree)
- [x] 05-17-PLAN.md — Logo en la página pública: la Edge Function firma el logo (300 s) y la página lo muestra con respaldo solo nombre

**Wave 5** *(blocked on Wave 4 completion)*

- [x] 05-11-PLAN.md — [BLOCKING] Desplegar Edge Function + GitHub Pages, sondas y README (respaldo documentado)

**Wave 6** *(blocked on Wave 5 completion)*

- [x] 05-13-PLAN.md — Cierre: gate, sonda en vivo, auditoría de marca, UAT vetapp-qa y verificación en celular real
**UI hint**: yes

### Phase 05.1: Planes y límites (INSERTED)

**Goal:** Cada clínica tiene un plan (Gratis / Pro / Clínica) que la app respeta — límite de pacientes en Gratis, límite de miembros según el plan, pantalla "Mi plan" sin botón de pago (cobro por fuera: Wompi / Mercado Pago, política de Google Play) y la oferta de 30 días del plan Clínica al generar el primer código de invitación — sin bloquear nunca la historia clínica existente. Estrategia de precios en `.planning/business/STRATEGY.md`.
**Mode:** mvp
**Requirements**: PLAN-01, PLAN-02, PLAN-03, PLAN-04, PLAN-05, PLAN-06
**Success Criteria** (what must be TRUE):

  1. Una clínica en Gratis no puede crear el paciente 51 (bloqueo en servidor) pero sigue viendo, atendiendo, vacunando y compartiendo todo lo existente
  2. Generar el primer código de invitación en Gratis/Pro abre una prueba Clínica de 30 días (una sola vez); tras vencer y 15 días de gracia, los colegas quedan en solo lectura (probado en `rls_smoke_test.sql`)
  3. Logo y protocolos propios solo en Pro/Clínica; al bajar a Gratis el logo deja de mostrarse en carné/PDF/página pero los links siguen funcionando
  4. Ningún usuario puede cambiar su plan; el dueño del producto activa/renueva planes con `asignar_plan` (solo service_role), incluido Fundador; clínicas existentes quedan en Beta
  5. Mi plan muestra plan, vigencia y contadores, con contacto por WhatsApp de soporte solo para admin y sin precios ni pago; banners al 80 %/últimos 7 días y hojas explicativas al tocar una acción limitada
**Depends on:** Phase 5
**Plans:** 11/11 plans executed
**UI hint**: yes

Plans:
**Wave 1**

- [x] 05.1-01-PLAN.md — Delta SQL Fase 5.1: clinica_planes, _plan_efectivo (fuente única), backfill Beta, prueba Pro al alta, mi_plan/puede_escribir, triggers LP001..LP004, prueba Clínica en invitaciones, logo oculto en el carné, asignar_plan solo service_role
- [x] 05.1-02-PLAN.md — Mi plan: contrato Dart (MiPlan, repositorio, providers, fake), pantalla /mas/plan y fila con insignia en Más

**Wave 2** *(blocked on Wave 1 completion)*

- [x] 05.1-03-PLAN.md — [BLOCKING] Aplicar el delta en vivo (MCP) y correr los 193 checks existentes sin cambios
- [x] 05.1-04-PLAN.md — Límite de 50 pacientes: mapeo LP00x, hoja explicativa, gate de acciones y candado de solo lectura en altas
- [x] 05.1-05-PLAN.md — Contacto por WhatsApp de soporte (solo admin, sin precios) y banner de Inicio (80 %, últimos 7 días, Beta con fecha, gracia, solo lectura)

**Wave 3** *(blocked on Wave 2 completion)*

- [x] 05.1-06-PLAN.md — Smoke R1..R45 (238 checks) + sondas + [BLOCKING] pegar smoke en vivo
- [x] 05.1-07-PLAN.md — Prueba Clínica 30 días al generar el primer código y cupos en Equipo
- [x] 05.1-08-PLAN.md — Logo y protocolos propios en Gratis: avisos, hojas y "Guardar en mi catálogo"
- [x] 05.1-09-PLAN.md — Solo lectura de colegas: ficha, historia clínica, carné e Inicio

**Wave 4** *(blocked on Wave 3 completion)*

- [x] 05.1-10-PLAN.md — Solo lectura de colegas en la agenda y tope de pacientes desde el formulario de cita

**Wave 5** *(blocked on Wave 4 completion)*

- [x] 05.1-11-PLAN.md — Cierre: gate, sonda en vivo, auditoría de marca/copy sin dinero, UAT vetapp-qa en emulador y aprobación

### Phase 6: Inventario

**Goal**: El veterinario puede controlar el stock de medicamentos/insumos y anticipar cuándo reabastecer.
**Mode:** mvp
**Depends on**: Phase 1
**Requirements**: INV-01, INV-02, INV-03
**Success Criteria** (what must be TRUE):

  1. El veterinario puede registrar un producto/insumo con nombre, cantidad y umbral de stock mínimo
  2. El veterinario recibe una alerta cuando un producto cae por debajo del umbral de stock mínimo
  3. El veterinario puede ajustar manualmente la cantidad de un producto

**Plans:** 10/10 plans complete (incl. 06-10 gap closure)

Plans:
**Wave 1**

- [x] 06-01-PLAN.md — Contrato del servidor: productos + movimientos solo-append, RPC definer (crear/actualizar/archivar/mover_stock/inventario_resumen), RLS, guard en 9 tablas, autoría; smoke S1..S20 (258 checks) + R44 + sondas
- [x] 06-02-PLAN.md — Contrato Dart: Producto/Unidad/MovimientoStock, InventarioFailure tipado, repositorio, providers + acciones con invalidación G4, fake y overrides en 9 tests
- [x] 06-03-PLAN.md — formatearCop/parsearCop/formatearMiles, parsearFecha(permitirFuturo) y extensión retrocompatible de AppTextField

**Wave 2** *(blocked on Wave 1 completion)*

- [x] 06-04-PLAN.md — [BLOCKING] Aplicar el delta Fase 6 en vivo (MCP con OK) y pegar el smoke (258 checks) + sonda
- [x] 06-05-PLAN.md — Más > Inventario: lista con insignias y búsqueda, Nuevo producto en un paso, rutas de primer nivel

**Wave 3** *(blocked on Wave 2 completion)*

- [x] 06-06-PLAN.md — Ajuste rápido −1/+ con Deshacer, hoja Ajustar stock (Compra/Uso/Vencido/Conteo) y confirmación > 10
- [x] 06-07-PLAN.md — Alerta de stock bajo: tarjeta en Inicio, pastilla en Más, filtros Bajos/Vence pronto y Pedir por WhatsApp

**Wave 4** *(blocked on Wave 3 completion)*

- [x] 06-08-PLAN.md — Detalle del producto con historial y autoría, editar (mínimo/precios solo admin) y archivar

**Wave 5** *(blocked on Wave 4 completion)*

- [x] 06-09-PLAN.md — Cierre: gate, sonda en vivo, auditoría de marca, UAT vetapp-qa en emulador y aprobación
- [x] 06-10 (gap closure del code review) — conteo con cantidad esperada (IN004), deshacer solo ajustes, error de red por tipo, topes de la hoja; smoke 261 checks en vivo
**UI hint**: yes

### Phase 7: Facturación

**Goal**: El veterinario puede cobrar sus consultas y productos con una cotización/factura simple, y el inventario se actualiza solo.
**Mode:** mvp
**Depends on**: Phase 2, Phase 6
**Requirements**: BILL-01, BILL-02, BILL-03, BILL-04
**Success Criteria** (what must be TRUE):

  1. El veterinario puede generar una cotización o factura simple en PDF para un cliente
  2. Una factura puede incluir uno o más ítems (servicios/productos) con precio
  3. Al facturar un producto de inventario, el stock se descuenta automáticamente
  4. El veterinario puede marcar una factura como pagada/pendiente

**Plans:** 17/17 plans complete (incl. 07-17 gap closure)

Plans:
**Wave 1**

- [x] 07-01-PLAN.md — Contrato del servidor A: cobros/cobro_items/contadores/servicios, cédula y NIT, helper privado de stock, emitir CC (idempotente, sin huecos, conversión), cotización, pagar, anular; smoke T1..T23 (284) + R44 a 13 tablas
- [x] 07-02-PLAN.md — Contrato Dart: Cobro/CobroItem/enums, CobroFailure tipado, repositorio, providers + acciones que invalidan siempre (cobros + inventario), rutas, fake
- [x] 07-03-PLAN.md — Helpers puros: clave de idempotencia (Random.secure), valor en letras, mensaje formal de WhatsApp, cédula/NIT

**Wave 2** *(blocked on Wave 1 completion)*

- [x] 07-04-PLAN.md — Contrato del servidor B: editar cotización, resumen del mes, payload del PDF, servicios (admin), actualizar_clinica con p_nit; smoke T24..T30 (291) + sondas
- [x] 07-05-PLAN.md — Más > Cobros: resumen, Cotizaciones/Cuentas de cobro, tarjetas con estado, detalle en lectura, botón Cobrar y fila Cobrada
- [x] 07-06-PLAN.md — Cédula opcional del cliente y NIT o cédula de la clínica

**Wave 3** *(blocked on Wave 2 completion)*

- [x] 07-07-PLAN.md — Emitir cuenta de cobro o cotización con servicios y "Otro" (borrador con clave estable, sin conexión sin duplicar)
- [x] 07-08-PLAN.md — [BLOCKING] Aplicar el delta Fase 7 en vivo (MCP con OK) y pegar el smoke (291 checks) + sonda
- [x] 07-09-PLAN.md — Marcar como pagada y PDF por WhatsApp / hoja de compartir
- [x] 07-10-PLAN.md — Servicios y precios (solo admin, sugerencias sin precio)

**Wave 4** *(blocked on Wave 3 completion)*

- [x] 07-11-PLAN.md — Productos de inventario en el cobro: tope de stock, errores en la línea, historial "Cuenta de cobro CC-0012"
- [x] 07-12-PLAN.md — Anular con motivo (admin o autor) y devolución del stock
- [x] 07-13-PLAN.md — "Finalizar y cobrar" y "Cobrar"/"Cobrada" en la cita
- [x] 07-14-PLAN.md — "Cobrar" tras la consulta y en la historia; "Nueva cuenta de cobro" en el cliente

**Wave 5** *(blocked on Wave 4 completion)*

- [x] 07-15-PLAN.md — Cotizaciones: editar, convertir en cuenta de cobro con un toque, reemitir una anulada

**Wave 6** *(blocked on Wave 5 completion)*

- [x] 07-16-PLAN.md — Cierre: gate, sonda en vivo, auditoría de marca, code review, UAT vetapp-qa en emulador y aprobación
- [x] 07-17 (gap closure del code review) — reintento sin conexión bloqueado, re-búsqueda de la clave (BC002/BC003), filtros en el servidor, stock como aviso, NIT con centinela; smoke 293 en vivo
**UI hint**: yes

### Phase 8: Dashboard y Diseño Visual

**Goal**: El veterinario ve un resumen operativo real al iniciar sesión, y toda la app refleja el diseño visual definitivo aprobado (terracota/crema, Caprasimo + Figtree), sin restos del dashboard mockeado.
**Mode:** mvp
**Depends on**: Phase 2, Phase 3, Phase 4, Phase 6, Phase 7 (agrega datos de todos los módulos anteriores; el diseño toca además la Phase 5)
**Requirements**: DASH-01, DASH-02, DASH-03, DASH-04
**Success Criteria** (what must be TRUE):

  1. El veterinario ve un resumen real al iniciar sesión (consultas del mes, ingresos del mes, pacientes nuevos), reemplazando el dashboard mockeado de 1400 líneas
  2. El veterinario ve sus próximas citas desde el dashboard
  3. El veterinario tiene accesos rápidos para crear paciente, cita o factura desde el dashboard
  4. Todas las pantallas de la app usan el diseño visual definitivo (paleta terracota/crema, tipografía Caprasimo + Figtree) del mockup aprobado

**Plans**: 20 plans (incl. 08-17..08-20 gap closure)

Plans:
- [x] 08-01-PLAN.md — RPC inicio_resumen (mes de Bogotá, consultas por mascotas, ingresos = regla de cobros_resumen) + smoke T33..T40 (total 301) + sonda
- [x] 08-02-PLAN.md — Core: temas de componente (switch, checkbox, FAB, diálogo, snackbar, date picker, bottom sheet), botón de texto AA, AppButton cuadrado, tokens en core, borrar ComingSoonScreen, script de compuertas DASH-04
- [x] 08-03-PLAN.md — Datos de Inicio: formatearCopCorto, repositorio + fake, proximas() en el repositorio de citas y su fake, providers, contador inicioRevisionProvider
- [x] 08-04-PLAN.md — [BLOCKING] Aplicar el delta Fase 8 en vivo (MCP o portapapeles) y pegar el smoke (301 checks) + sonda
- [x] 08-05-PLAN.md — Refresco de Inicio tras citas, consultas, cobros y altas de mascota, y al volver a la pestaña
- [x] 08-06-PLAN.md — Inicio: encabezado, 3 métricas del mes, errores por bloque, pull-to-refresh y reanudación
- [x] 08-07-PLAN.md — Barrido de diseño: agenda (AppButton, DayStrip 48 dp, tokens)
- [x] 08-08-PLAN.md — Barrido de diseño: cobros (AppButton en formulario y hojas, tokens; VET-78)
- [x] 08-09-PLAN.md — Barrido de diseño: inventario y plan (AppButton, insignia, cabecera al cargar; VET-57)
- [x] 08-10-PLAN.md — Barrido de diseño: equipo y vacunación
- [x] 08-11-PLAN.md — Barrido de diseño: auth (login, CTAs muertos del cliente) y main
- [x] 08-12-PLAN.md — Inicio: accesos rápidos (Paciente, Cita, Cobro, Vacunar) y próximas citas
- [x] 08-13-PLAN.md — Cierre automático: gate, compuertas DASH-04 sobre lib, re-auditoría de marca, Linear, code review, docs
- [x] 08-14-PLAN.md — Harness de pruebas: override compartido del repositorio de Inicio en los tests del router real
- [x] 08-15-PLAN.md — VacunasPendientesCard(mostrarSiVacia) y avisoPlanVisibleProvider
- [x] 08-16-PLAN.md — QA vetapp-qa claro/oscuro, solo lectura en la clínica QA (checkpoint) y aprobación
- [x] 08-17-PLAN.md — (gap F6) perfil sin red no cierra sesión: pull, reanudar y arranque en frío
- [x] 08-18-PLAN.md — (gap F9) core: ColoresTema, helper de contraste, AppFilterChip y AppStatusChip en oscuro
- [x] 08-19-PLAN.md — (gap F9) invitación de Equipo, carné y Pacientes legibles en oscuro
- [x] 08-20-PLAN.md — (gap) re-QA F6/F9 claro y oscuro con vetapp-qa; decisión del Atrás entre ramas
**UI hint**: yes

## Progress

**Execution Order:**
Phases execute in numeric order: 1 → 2 → 3 → 4 → 5 → 6 → 7 → 8 → 9

| Phase | Plans Complete | Status | Completed |
|-------|----------------|--------|-----------|
| 1. Fundación | 6/6 | Complete    | 2026-09-24 |
| 2. Clientes y Pacientes | 10/10 | Complete   | 2026-09-26 |
| 3. Historia Clínica | 6/6 | Complete    | 2026-10-01 |
| 4. Agenda y Citas | 11/11 | Complete    | 2026-10-01 |
| 5. Vacunación y Desparasitación | 17/17 | Complete    | 2026-10-03 |
| 6. Inventario | 10/10 | Complete    | 2026-11-13 |
| 7. Facturación | 17/17 | Complete    | 2026-11-16 |
| 8. Dashboard y Diseño Visual | 21/21 | Complete    | 2026-11-30 |
| 9. Directorio de Veterinarias | 25/25 | Complete    | 2026-12-22 |
| 10. Trabajo sin conexión | 1/1 | QA Android pendiente | - |
| 11. Mejoras de valor | 1/1 | QA Android pendiente | - |

### Phase 9: Directorio de Veterinarias

**Goal:** El cliente ya no está atado a una sola clínica: puede explorar, buscar y calificar las veterinarias de la plataforma, con reseñas públicas y un punto de entrada a agendar cita.
**Mode:** mvp
**Depends on:** Phase 2 (registro de cliente ya desacoplado de clínica; genera el código de vinculación que aquí se reclama), Phase 4 (Agenda — el botón "Agendar cita" enlaza ahí)
**Requirements**: DIR-01, DIR-02, DIR-03, DIR-04, DIR-05, DIR-06, REV-01, REV-02, REV-03, REV-04, REV-05
**Success Criteria** (what must be TRUE):

  1. El cliente puede ver el listado de clínicas activas (nombre, ciudad, dirección, foto/logo si existe, calificación promedio) sin tener que pertenecer a ninguna
  2. El cliente puede buscar veterinarias por nombre o ciudad con resultados instantáneos, y filtrar por ciudad
  3. El cliente puede ver el detalle de una veterinaria (contacto, horario si existe, calificación promedio, reseñas recientes) y desde ahí iniciar "Agendar cita"
  4. El cliente puede dejar una reseña (estrellas + comentario opcional) de una clínica; si ya la calificó, volver a calificar edita su reseña en vez de duplicarla
  5. Cualquier persona autenticada puede leer las reseñas públicas de una clínica, pero solo el autor puede editar/borrar la suya, y la calificación promedio mostrada coincide con el promedio real
  6. El cliente puede vincular su cuenta a un registro de cliente existente usando el código/enlace generado por el veterinario (Fase 2), y a partir de ahí ve en "Mis mascotas" las mascotas que el veterinario ya le había registrado

**Plans**: 25 plans (17 originales en 7 olas + 8 de corrección, 09-18..09-25)

Plans:
- [x] 09-01-PLAN.md — Core (ola 1): AppStatus requested/rejected, parámetros de AppTextField (contador), AppBloqueError, AppInicial, ColoresTema.acentoFuerte, vinculacionRevisionProvider, contraste oscuro
- [x] 09-02-PLAN.md — Core (ola 1): formatearCalificacion, conteoResenas, normalizarBusqueda, enlaceLlamada, uriWhatsApp en core/utils con sus llamadas
- [x] 09-03-PLAN.md — SQL (único dueño de schema/smoke/verify): directorio en lista blanca, reseñas con RLS, política de logos, vincular_cliente con límite, mis_mascotas, carné del dueño, solicitar_cita, trigger, retirar_miembro, actualizar_clinica, clínicas QA ocultas; smoke T41..T66 (total 327)
- [x] 09-04-PLAN.md — Datos del directorio: entidades, filtro sin tildes, repositorio, providers (reseñas paginadas, ResenaActions), fake
- [x] 09-05-PLAN.md — Datos del portal del cliente: Mis mascotas, vinculación, solicitud, providers, fake
- [x] 09-06-PLAN.md — Solicitudes (veterinario, datos): entre() sin 'solicitada', SolicitudCita, aceptar/rechazar con guarda, fake_citas, invalidación de Inicio
- [x] 09-07-PLAN.md — Datos de la clínica: horario y "Mostrar mi clínica en el directorio" (formulario y solo lectura)
- [x] 09-08-PLAN.md — Aplicar en vivo (BLOCKING): MCP o 09-08-DELTA.sql pegado por el usuario, smoke 327, LIVE_SCHEMA_OK
- [x] 09-09-PLAN.md — Lista del directorio: búsqueda instantánea, chips de ciudad, estados, tarjeta y logo con inicial
- [x] 09-10-PLAN.md — Hojas del directorio: reseña (crear, editar, borrar, selector de estrellas) y contacto sin vincular (WhatsApp, Llamar)
- [x] 09-11-PLAN.md — Mis mascotas por clínica con estado de solicitudes + carné soloLectura con PDF directo
- [x] 09-12-PLAN.md — Solicitudes en Agenda: aviso, pantalla, hojas de aceptar/rechazar con candado
- [x] 09-13-PLAN.md — Detalle de la veterinaria (contacto, horario, calificación, reseñas, "Agendar cita") + lista completa de reseñas
- [x] 09-14-PLAN.md — Formularios del cliente: vincular con código y solicitud de cita
- [x] 09-15-PLAN.md — Shell del cliente (3 pestañas), Cuenta, rutas /cliente, redirect en ambas direcciones, borrar ClientHomeScreen
- [x] 09-16-PLAN.md — Cierre automático: gate, compuertas DASH-04, re-auditoría de marca, Linear (INFO), revisión de código, docs
- [x] 09-17-PLAN.md — QA en emulador claro/oscuro con cuentas QA, flujo real del dueño (BLOCKING) y aprobación (R1 omitido por decisión del usuario)
- [x] 09-18-PLAN.md — Corrección: paginación de reseñas, límite de 500 caracteres y error aislado en el detalle
- [x] 09-19-PLAN.md — Corrección: solicitudes del veterinario (errores de red, solo desde hoy, conteo al retirar miembro)
- [x] 09-20-PLAN.md — Corrección: hora confirmada en Mis mascotas, rechazo según el servidor y vinculación saturada
- [x] 09-21-PLAN.md — Corrección: subrutas del cliente a pantalla completa y semántica de Cuenta
- [x] 09-22-PLAN.md — Corrección: chips y contraste de Datos de la clínica
- [x] 09-23-PLAN.md — Corrección: huecos del servidor (schema y smoke)
- [x] 09-24-PLAN.md — Corrección: hallazgos de la revisión posterior al merge (smoke 334)
- [x] 09-25-PLAN.md — Corrección: fallos de la QA en emulador (errores completos, arranque sin conexión, contacto, contraste)
**UI hint**: yes

**Nota de alcance:** agregada el 2026-09-24 a partir de una propuesta del usuario. Deliberadamente al final del roadmap porque depende de Agenda (Fase 4) para el flujo "Agendar cita", y porque la regla de negocio "solo puede reseñar quien tuvo una cita real" (aún no exigible sin Agenda) debe revisarse una vez ese módulo exista — por ahora las reseñas quedan abiertas a cualquier cliente registrado, con esa restricción futura documentada en el research/plan de esta fase.

### Phase 10: Trabajo sin conexión

**Goal:** El veterinario que atiende en campo sin señal puede ver sus pacientes y registrar consultas, que se suben al volver la señal sin duplicarse ni perderse.
**Mode:** mvp
**Depends on:** Phase 3 (historia clínica), Phase 5 (carné)
**Success Criteria** (what must be TRUE):

  1. Sin señal se abren agenda, pacientes, clientes, historia y carné guardados en el celular, con la fecha de los datos a la vista
  2. Una consulta registrada sin señal se sube una sola vez al volver la señal, con su fecha original
  3. Ningún registro pendiente se pierde sin aviso: ni por rechazo del servidor ni al cerrar sesión

Plans:

- [x] 10-01 — Copia local, cola de consultas y servidor repetible (ver 10-01-SUMMARY.md)

### Phase 11: Mejoras de valor

**Goal:** El veterinario resuelve en la app tres situaciones diarias que antes quedaban por fuera: una mascota que fallece, decirle al dueño cómo pagar y entregar la fórmula.
**Mode:** mvp
**Depends on:** Phase 3 (historia clínica), Phase 5 (carné), Phase 7 (cobros)
**Success Criteria** (what must be TRUE):

  1. Una mascota fallecida conserva su historia, no genera avisos y no admite citas nuevas
  2. La cuenta de cobro pendiente dice cómo pagar, en el PDF y en WhatsApp
  3. Quien atendió puede compartir la fórmula en PDF sin exponer el diagnóstico

Plans:

- [x] 11-01 — Servidor, app y pruebas (ver 11-01-SUMMARY.md)
