---
gsd_state_version: 1.0
milestone: v1.0
milestone_name: milestone
status: completed
stopped_at: "Phase 9 complete (25/25 plans, smoke 334 PASS, QA en emulador PASS, R1 omitido, signed off 2026-12-22) — next: auditar el milestone v1.0"
last_updated: "2026-12-22T00:00:00.000Z"
last_activity: "2026-12-22 -- Phase 9 closed (smoke 334 PASS, +2232 tests, usuario: Apruebo la Fase 9; R1 omitido)"
progress:
  total_phases: 11
  completed_phases: 11
  total_plans: 143
  completed_plans: 143
  percent: 100
---

# Project State

## Project Reference

See: .planning/PROJECT.md (updated 2026-09-24)

**Core value:** El veterinario puede llevar toda su consulta — pacientes, historia clínica, agenda — desde el celular, sin depender de un computador ni de una recepcionista.
**Current focus:** Phase 9 complete — todas las fases del roadmap v1.0 cerradas; siguiente: auditoría del milestone

## Current Position

Phase: 09 (directorio de veterinarias) — COMPLETE
Plan: 25 of 25 (17 originales + 8 de corrección)
Status: Fase 9 cerrada y aprobada; el flujo con cuenta real de dueño (R1) se omitió por decisión del usuario
Last activity: 2026-12-22 -- Phase 9 closed (smoke 334 PASS, +2232 tests, usuario: "Apruebo la Fase 9")

Progress: [██████████] 100% (11 de 11 fases completas)

## Performance Metrics

**Velocity:**

- Total plans completed: 143
- Average duration: - min
- Total execution time: 0 hours

**By Phase:**

| Phase | Plans | Total | Avg/Plan |
|-------|-------|-------|----------|
| 1 | 6 | - | - |
| 02 | 10 | - | - |
| 4 | 11 | - | - |
| 04.1 | 11 | - | - |

**Recent Trend:**

- Last 5 plans: -
- Trend: -

*Updated after each plan completion*
| Phase 03-historia-cl-nica P04 | 35min | 2 tasks | 5 files |

## Accumulated Context

### Decisions

Decisions are logged in PROJECT.md Key Decisions table.
Recent decisions affecting current work:

- [Roadmap]: Fase 1 (Fundación) asume la decisión de arquitectura pendiente de crear una tabla `clientes` independiente de `perfiles` (recomendación de research, no confirmada aún con el usuario) — debe validarse al planear la Phase 1.
- [Roadmap]: AGND-05 (recordatorio por WhatsApp) y VAC-04/VAC-05 (carné compartible) se agrupan dentro de sus fases naturales (Agenda, Vacunación) en vez de una fase de "diferenciadores" separada, siguiendo las categorías de REQUIREMENTS.md.
- [Phase 03-historia-cl-nica]: Scoped the Control-general widget test's Sin registrar count assertion to the HistoriaClinicaTimeline descendant tree, since the ficha's own blank fields (e.g. Fecha de nacimiento) also use that copy
- [Phase 03-historia-cl-nica]: The collapsed diagnostico summary line stays visible when a consulta card expands, per UI-SPEC's repeated-here-in-full wording for the Diagnostico block

### Pending Todos

4 pendientes en `.planning/todos/pending/` (de la auditoría competitiva del 02/10/2026):

- Decidir marca antes del lanzamiento público (bloquea registro público / Play)
- Política de tratamiento, términos y autorización en registro (Ley 1581; bloquea cobro)
- Carné público con aviso de privacidad y minimización
- Landing con precios y cookies sin trackers previos

Semilla: `SEED-001` acceso web para veterinario, dueño y admin (después del móvil v1).

### Blockers/Concerns

- [Phase 9]: el recorrido del dueño (vincular, reseñar, pedir cita, aceptar y rechazar) no se ha probado con una cuenta y una clínica reales, solo con cuentas QA. Hacerlo antes del lanzamiento público (pasos en `09-17-PLAN.md`, Task 2).
- [Marca]: nombre comercial elegido (ver todo de marca + `.planning/business/BRAND.md` local). El cambio de nombre en la app espera 3 compuertas: dominios comprados, SIPI limpio y solicitud ante la SIC. Debe ejecutarse antes del registro público, la ficha en Play, la landing o el dominio del carné; si alguna de esas tareas llega a planificación sin las compuertas, frenar y avisar al usuario.

- [Phase 3]: `03-REVIEW.md` WR-04 — `consultas.veterinario_id references auth.users(id) on delete cascade` (`supabase/schema.sql`) means deleting a vet's `auth.users` row would silently delete every consulta they ever authored, for every patient — legally-relevant clinical records destroyed as a side effect of an unrelated account-lifecycle action, the opposite of HIST-04's append-only guarantee. Accepted as theoretical risk for now (no account-deletion feature exists yet, already flagged in a schema comment citing 03-RESEARCH.md A2) — but must be revisited (`on delete restrict` or a placeholder-user pattern) before any account-deletion feature ships. Not fixed this session because it requires another live SQL Editor paste, and the user was on their phone, away from the PC.

- [Phase 1]: El usuario aún no tiene cuenta creada en supabase.com — bloqueante para FOUND-01, debe resolverse al inicio de la Phase 1.
- [Phase 1]: RLS del proyecto no tiene pruebas contra el rol `authenticated` (solo service-role) y `perfiles` permite auto-escalación de privilegios — debe corregirse antes de que cualquier otra fase confíe en el límite multi-tenant.
- [Phase 7]: Tratamiento de IVA para servicios veterinarios en Colombia es de confianza MEDIA (una sola fuente secundaria) — verificar con un contador antes de fijar la lógica de impuestos en la factura.
- [Phase 1]: Gate automático `check.decision-coverage-plan` reportó 0/6 decisiones D-01..D-06 cubiertas al planear la Fase 1 — verificado como falso positivo (probablemente busca un campo YAML estructurado en vez del texto de las secciones "Must-Haves"): las 6 decisiones están citadas explícitamente en los planes (ej. `01-02-PLAN.md:249` "D-01/D-02: Inicio shows only the real nombre + clinic name..."). El usuario aprobó continuar sin replanear. Re-verificar en `/gsd:verify-work` si el gate se corrige.
- [Phase 2]: `02-REVIEW.md` WR-03 — `ClienteDetailScreen`/`MascotaFormScreen` llenan `TextEditingController.text` directamente dentro de `build()`, lo cual dispara `setState()` síncrono mid-build. No falla hoy solo por un detalle interno no documentado de Flutter (el elemento que llama `setState()` es el mismo que está construyéndose) — es frágil ante cualquier refactor futuro (helper widget, `didUpdateWidget`, etc.). Documentado, no arreglado — requiere mover el llenado inicial a `ref.listen(...)` o `addPostFrameCallback`.
- [Phase 2]: UAT en dispositivo (02-10) detectó un parpadeo visual (no fuga de datos, RLS sigue protegiendo todo) — al cambiar de cuenta de veterinario en el mismo dispositivo, la lista de Clientes muestra por una fracción de segundo los datos de la cuenta anterior antes de corregirse a la lista vacía correcta. Causa probable: providers de Riverpod no se invalidan al cambiar de sesión. Usuario decidió diferir el fix (candidato para Fase 8 o un ajuste rápido standalone). También se observó que la vista de Pacientes tarda un poco en cargar en emulador — no confirmado como problema real de producción.
- [Phase 2]: El comando `gsd-sdk query phase.complete "02"` calculó `next_phase: "09"` en vez de `"03"` — parece elegir la siguiente carpeta de fase ya existente en disco (solo `01`, `02` y `09` tenían directorio creado) en vez de seguir el orden numérico/dependencias reales del ROADMAP.md ("Execution Order: 1 → 2 → 3 → ... → 9"; la Fase 9 además depende de la Fase 4, que no existe aún). Corregido manualmente en STATE.md a Fase 3. Verificar este comportamiento antes de confiar en `next_phase` de nuevo al cerrar futuras fases.
- [Phase 3]: **Se repitió el mismo bug** — `gsd-sdk query phase.complete "3"` otra vez calculó `next_phase: "09"` en vez de `"04"` (misma causa probable: elige la siguiente carpeta de fase existente en disco). Además, esta vez `progress.completed_phases` en STATE.md tampoco se incrementó automáticamente (quedó en 2 en vez de 3) — corregido manualmente junto con el routing a Fase 4. Patrón confirmado en 2 de 2 cierres de fase hasta ahora; no confiar en ninguno de los dos campos que escribe `phase.complete` sin verificar manualmente.
- [Phase 4]: **Tercera vez** — `phase.complete "4"` volvió a dar `next_phase: "09"` y no incrementó `completed_phases`. Causa probable confirmada: existe la carpeta sin seguimiento `.planning/phases/09-directorio-de-veterinarias/`. Corregido a Fase 05 a mano. Siempre verificar.
- [Phase 3]: Gate automático `check.decision-coverage-plan` reportó D-01 (corrección sin vínculo formal, HIST-04) como no cubierto al planear la Fase 3 — verificado como el mismo falso positivo de las Fases 1 y 2 (probablemente busca un campo YAML estructurado en vez de prosa): D-01 está citado explícitamente en `03-01-PLAN.md:95,102` ("No corrige_a column (D-01)", "a correction is always a new row (D-01)") y `03-03-PLAN.md:179` ("HIST-04/D-01: a correction is a new consulta"). Se continuó sin replanear (patrón ya establecido, no se re-preguntó al usuario). Re-verificar en `/gsd:verify-work` si el gate se corrige.

### Roadmap Evolution

- Phase 9 added (2026-09-24): Directorio de Veterinarias — el cliente explora, busca y califica las clínicas de la plataforma, con reseñas públicas. Origen: propuesta del usuario durante la discusión de la Fase 2, colocada al final por su dependencia de Agenda (Fase 4). Requisitos DIR-01..05, REV-01..05 agregados a REQUIREMENTS.md.
- Vinculación de cuenta cliente↔mascotas agregada (2026-09-24): `clientes` (vet-managed) y `perfiles` (cuenta CLIENTE autenticada) no tenían vínculo — decisión del usuario: el veterinario invita/vincula desde la ficha del cliente. Lado veterinario = CLI-05 (Fase 2, esta fase); lado cliente (reclamar el código, ver "Mis mascotas") = DIR-06 (Fase 9). Requiere columna nueva `clientes.perfiles_id` (nullable).
- Phase 4.1 inserted after Phase 4: Equipo de la clínica (varios veterinarios por clínica: invitación por código, roles admin/veterinario, agenda por vet) — decidido en discuss de Fase 5 para que 5-8 nazcan multi-vet (URGENT)
- Phase 5.1 inserted after Phase 5: Planes y límites (suscripción por clínica, límite de pacientes y miembros, pantalla Mi plan sin botón de pago, oferta Clínica al generar el primer código de invitación) — recomendado por vetapp-negocio, aprobado por el usuario 2026-10-02

### Quick Tasks Completed

| # | Description | Date | Commit | Directory |
|---|-------------|------|--------|-----------|
| 260930-tu9 | Agentes especializados VetApp (opportunity-research, supabase, brand-ui, gate) + guía de looping `.claude/LOOPING.md` | 2026-09-30 | (this commit) | [260930-tu9-crear-agentes-especializados-vetapp-y-gu](./quick/260930-tu9-crear-agentes-especializados-vetapp-y-gu/) |
| 261001-g9e | Agente `vetapp-qa` (UAT en emulador Android vía adb + uiautomator) y receta QA loop en `.claude/LOOPING.md` | 2026-10-01 | 1f88e7f | [261001-g9e-crear-agente-vetapp-qa-para-pruebas-en-e](./quick/261001-g9e-crear-agente-vetapp-qa-para-pruebas-en-e/) |
| 261001-huq | Skill `arquitecto-vetapp` reescrita según el repo actual (SKILL.md + modelo-dominio desde schema.sql + colombia alineado a lib/core/utils) | 2026-10-01 | 25be488 | [261001-huq-reescribir-skill-arquitecto-vetapp-segun](./quick/261001-huq-reescribir-skill-arquitecto-vetapp-segun/) |
| 261001-lg6 | VET-25: WhatsApp solo abre en app (externalNonBrowserApplication); sin WhatsApp muestra aviso y no marca enviado | 2026-10-01 | 3adfebc | [261001-lg6-fix-whatsapp-sin-app-instalada-abre-nave](./quick/261001-lg6-fix-whatsapp-sin-app-instalada-abre-nave/) |
| fast | Regla de escape de `adb input text` en `vetapp-qa` (sin URL-encoding, verificar antes de guardar) | 2026-10-01 | 94f7c6c | — |
| fast | Hardening advisor 0028/0029: revoke EXECUTE anon/public en helpers RLS y trigger (aplicado en vivo 2026-10-01, VET-21) | 2026-10-01 | 4f44309 | — |
| fast | Skill de proyecto `arquitecto-vetapp` copiada a `.claude/skills/` (estaba solo en la app de Claude) | 2026-10-01 | d4e4e29 | — |
| 261030-p7m | Skill `pm-vetapp` (Project Manager): GSD↔Linear con issue por plan y sub-issues UAT, delegación a `arquitecto-vetapp`/`vetapp-*`, cierre solo con evidencia en VALIDATION; recorrido en seco de 05.1 en el SUMMARY | 2026-10-30 | (this commit) | [261030-p7m-crear-skill-pm-vetapp-con-linear](./quick/261030-p7m-crear-skill-pm-vetapp-con-linear/) |
| fast | Evidencia de 05.1-06 en VALIDATION: T1 `SMOKE_R_OK`, T2 `PROBE_SYNTAX_OK`, `LIVE_SCHEMA_OK`, suite +849; T3 (smoke 238 en vivo) pendiente del usuario (VET-36/VET-37) | 2026-10-30 | 52c0a64 | — |
| fast | 05.1-06 smoke en vivo FAIL 1/238 (R43): el check no reiniciaba `r_c_deriv` tras R16; R43 arranca con el reinicio estándar (vetapp-supabase), re-pegar pendiente | 2026-10-30 | 13d0462 | — |
| fast | 05.1-06 cerrado: smoke en vivo `RLS SMOKE: PASS (238 checks) - cambios revertidos` (corrida 2) registrado en VALIDATION/SUMMARY, plan `[x]` en ROADMAP (VET-36/VET-37 Done) | 2026-10-30 | 225ba94 | — |
| fast | 05.1-11 T1: `PHASE51_GATE_OK`, `LAYERS_OK`, APK debug, `BRAND: OK` (0 bloqueantes, 14 menores en el SUMMARY); T2 QA espera setup del usuario (VET-39) | 2026-10-30 | d25c915 | — |
| fast | 05.1-11 T2: UAT `vetapp-qa` F1..F10 `QA: PASS`, A1 confirmado (F5), clínica QA restaurada a Beta; T3 (visto bueno) pendiente del usuario (VET-40) | 2026-10-31 | 2c7e8af | — |
| fast | 05.1-11 cerrado: el usuario aprobó (T3), VALIDATION `status: approved` sin filas pendientes, plan `[x]` en ROADMAP (VET-38/VET-40 Done); falta `/gsd-verify-work 05.1` | 2026-10-31 | cfda0f8 | — |
| 261031-et0 | VET-43 punto 1: el plan se relee al volver a primer plano, al enfocar Inicio/Más y al abrir Mi plan (sin relanzar); +7 pruebas (856), QA en emulador PASS C1..C5 | 2026-10-31 | bf9c523 | [261031-et0-refrescar-el-plan-sin-relanzar-la-app-ve](./quick/261031-et0-refrescar-el-plan-sin-relanzar-la-app-ve/) |
| 261222-vod | Las clínicas nuevas nacen ocultas en el directorio (`visible_en_directorio default false`), smoke T74 (335), delta aplicado en vivo, smoke 335 PASS | 2026-12-22 | (this commit) | [261222-vod-clinicas-nuevas-nacen-ocultas](./quick/261222-vod-clinicas-nuevas-nacen-ocultas/) |
| 261222-w1k | Aviso en Inicio para que el administrador decida si su clínica aparece en el directorio (VET-124) | 2026-12-22 | (this commit) | [261222-w1k-aviso-directorio-en-inicio](./quick/261222-w1k-aviso-directorio-en-inicio/) |
| 261222-x2b | El botón de borde alcanza contraste AA en toda la app | 2026-12-22 | (this commit) | [261222-x2b-contraste-boton-de-borde](./quick/261222-x2b-contraste-boton-de-borde/) |
| 261222-y3c | Recuperar la contraseña con un código de un solo uso (VET-128) | 2026-12-22 | (merge) | [261222-y3c-recuperar-contrasena-con-codigo](./quick/261222-y3c-recuperar-contrasena-con-codigo/) |
| 261222-y4d | Los cambios se ven en todos los módulos sin reabrir la app (VET-129) | 2026-12-22 | (merge) | [261222-y4d-datos-viejos-entre-modulos](./quick/261222-y4d-datos-viejos-entre-modulos/) |
| 261222-z5e | Textos e iconos legibles en modo claro y oscuro en toda la app (VET-130) | 2026-12-22 | (merge) | [261222-z5e-contraste-y-modo-oscuro](./quick/261222-z5e-contraste-y-modo-oscuro/) |
| 261222-y6f | Reseñas confiables, reportes, bloqueos, consentimiento e historia protegida (VET-131, VET-133, VET-134) | 2026-12-22 | (merge) | [261222-y6f-backend-de-lanzamiento](./quick/261222-y6f-backend-de-lanzamiento/) |
| 261222-z7g | Reportar reseñas, bloquear autores y "Reseñas de tu clínica" (VET-133) | 2026-12-22 | (merge) | [261222-z7g-reportar-y-bloquear-resenas](./quick/261222-z7g-reportar-y-bloquear-resenas/) |
| 261222-z8h | Cruces a la misma hora, recordatorios, citas que pasan de medianoche y relectura al volver (VET-7, 8, 9, 14) | 2026-12-22 | (merge) | [261222-z8h-pendientes-de-agenda](./quick/261222-z8h-pendientes-de-agenda/) |
| 261222-z9j | Eliminar la cuenta desde la app: servidor y pantallas (VET-132) | 2026-12-22 | (merge) | [261222-z9j-eliminar-cuenta](./quick/261222-z9j-eliminar-cuenta/) |
| 261223-a1k | Un código de equipo gastado no vuelve a servir al borrarse la cuenta que lo usó | 2026-12-23 | 73bf6c0 | [261223-a1k-codigo-de-equipo-gastado](./quick/261223-a1k-codigo-de-equipo-gastado/) |
| 261223-c3d | El aviso de error con "Reintentar" ya no se desborda con texto grande | 2026-12-23 | 485d9aa | — |
| 261223-b2p | Página web para eliminar la cuenta sin la app (VET-132) | 2026-12-23 | c9b82ae | [261223-b2p-pagina-eliminar-cuenta](./quick/261223-b2p-pagina-eliminar-cuenta/) |
| 261223-d4e | Los avisos de plan remiten a Mi plan en vez de a un WhatsApp que el build puede no traer | 2026-12-23 | a9b6cc4 | — |
| 261223-e5f | Textos para el dueño: carné vacío y clínica que salió del directorio (VET-122, VET-123) | 2026-12-23 | 7bd9f97 | — |
| 261223-f6g | Fuentes incluidas en la app: sin descargas de Google al abrir ni en los PDF del carné y de cobros (VET-135) | 2026-12-23 | (este commit) | — |

## Deferred Items

Items acknowledged and carried forward from previous milestone close:

| Category | Item | Status | Deferred At |
|----------|------|--------|-------------|
| *(none)* | | | |

## Session Continuity

Last session: 2026-12-22
Stopped at: Phase 9 closed
Resume file: .planning/phases/09-directorio-de-veterinarias/09-17-SUMMARY.md
