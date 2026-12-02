# Phase 9: Directorio de Veterinarias - Research

**Researched:** 2026-11-30
**Domain:** Flutter (Riverpod 3 + go_router 17) + Supabase (RPC `security definer`, RLS por rol CLIENTE, Storage privado, límite de intentos)
**Confidence:** HIGH en schema, rutas y patrones (todo verificado leyendo `supabase/schema.sql`, `lib/` y el código fuente de go_router 17.3.0). MEDIUM en el límite de intentos y la política de Storage (diseño nuevo, verificado contra la documentación de Supabase).

<user_constraints>
## User Constraints (from CONTEXT.md)

### Locked Decisions

#### Experiencia del cliente
- **D-01:** El CLIENTE entra a su propio shell con 3 pestañas: **Veterinarias** (directorio), **Mis mascotas** y **Cuenta**. Reemplaza `client_home_screen.dart`. Mismo sistema visual de la Fase 8 (núcleo `lib/core`, terracota/crema, modo oscuro con `ColoresTema`).
- **D-02:** El veterinario no ve nada nuevo en su navegación, salvo lo que piden D-09 (solicitudes) y D-05 (ajustes del directorio).

#### Directorio (DIR-01..04)
- **D-03:** Los datos del directorio salen de **una RPC `security definer` `directorio_clinicas()`**. Las RLS de `clinicas` siguen privadas, y la RPC devuelve solo campos públicos:
  - id, nombre, ciudad, dirección, teléfono, horario y logo;
  - calificación promedio redondeada a 1 decimal, y número de reseñas.

  Solo aparecen clínicas con al menos un veterinario activo y `visible_en_directorio = true`. El detalle sale de `directorio_clinica(id)`, con las reseñas recientes paginadas.
- **D-04:** **El logo se muestra solo si el plan lo permite** (PLAN-04, Fase 5.1). En Gratis va un avatar con la inicial.
- **D-05:** **Visibilidad.** Nueva columna `clinicas.visible_en_directorio boolean default true` y un interruptor para el admin en "Datos de la clínica" ("Mostrar mi clínica en el directorio"). También una columna opcional `clinicas.horario text` (texto libre, máximo 200 caracteres) editable ahí mismo. Si está vacío, el detalle no muestra horario.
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

#### Agendar cita (DIR-05)
- **D-08:** "Agendar cita" en el detalle depende de si el cliente está vinculado a esa clínica:
  - **Vinculado (D-10):** abre un formulario de **solicitud**:
    - mascota (de las suyas en esa clínica);
    - fecha preferida;
    - franja (mañana o tarde);
    - motivo opcional.

    Crea una cita en estado `solicitada`, que el esquema ya reserva para la Fase 9, mediante la RPC `solicitar_cita`. La cita no ocupa agenda hasta que el veterinario la acepta.
  - **No vinculado:** muestra "Contactar por WhatsApp" con un mensaje precargado y "Llamar" con el teléfono de la clínica. No se crean registros.
- **D-09:** **El veterinario ve las solicitudes** en Agenda, en una sección "Solicitudes" con contador. Al aceptar, elige hora y la cita pasa a `pendiente` o `confirmada` (transición ya documentada en el esquema). Al rechazar, pasa a `cancelada` con motivo opcional. Las solicitudes entran en la invalidación de Inicio (D-13 de la Fase 8) y nunca cuentan como "próximas" hasta aceptarse.

#### Vinculación (DIR-06)
- **D-10:** "Vincular con mi veterinario" está en Mis mascotas y en Cuenta. El cliente escribe el código de 6 dígitos de CLI-05.
  - La RPC `vincular_cliente(codigo)` asigna `clientes.perfil_id = auth.uid()`, consume el código (un solo uso) y limita los intentos: 5 fallidos por hora devuelven un error claro.
  - Un cliente puede vincularse a varias clínicas.
  - Un registro de cliente ya vinculado a otro perfil no se puede reclamar.
- **D-11:** **Mis mascotas (solo lectura):**
  - las mascotas de los registros vinculados, agrupadas por clínica;
  - nombre, especie, edad y próximas citas;
  - el **carné de vacunas** (reutiliza el carné y PDF de la Fase 5).

  Sin historia clínica (privacidad, fuera de alcance), sin cobros y sin edición.

#### Reseñas (REV-01..05)
- **D-12:** **Tabla `resenas`:**
  - columnas: `clinica_id`, `autor_id` (perfil CLIENTE), `estrellas` 1–5, `comentario` opcional (máximo 500), `created_at` y `updated_at`;
  - **única por (clinica_id, autor_id)**, así que volver a calificar hace upsert y edita (REV-02).

  Solo un perfil `CLIENTE` puede reseñar; los veterinarios nunca, ni siquiera a otras clínicas. La regla "solo con cita real" queda documentada como futura y no se exige en v1 (nota de alcance del ROADMAP).
- **D-13:** **RLS:**
  - SELECT para `authenticated` (REV-03);
  - INSERT, UPDATE y DELETE solo `autor_id = auth.uid()` con rol CLIENTE (REV-04).

  El autor se muestra como nombre + inicial del apellido, nunca el correo. El promedio y el conteo los calcula el servidor en la RPC (REV-05), y el smoke verifica que el promedio coincide con `avg(estrellas)`.
- **D-14:** El cliente puede borrar su reseña. La clínica no puede borrar ni responder reseñas en v1.

#### Plan y permisos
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

### Deferred Ideas (OUT OF SCOPE)
- Reseña solo tras una cita completada.
- Respuesta de la clínica a reseñas.
- Reportar reseñas abusivas.
- Mapa, geolocalización y "cerca de mí".
- Historia clínica visible para el dueño.
- Pago en línea al agendar.
- Notificaciones push de solicitud aceptada.
- Que el dueño vea sus cuentas de cobro.
</user_constraints>

<phase_requirements>
## Phase Requirements

| ID | Description | Research Support |
|----|-------------|------------------|
| DIR-01 | Listado de clínicas activas (nombre, ciudad, dirección, logo, calificación) | Patrón 1 (`directorio_clinicas()`), Patrón 3 (logo por Storage) |
| DIR-02 | Búsqueda instantánea por nombre o ciudad | Patrón 9 (filtro local con `sinAcentos` extraído a `core/utils`) |
| DIR-03 | Filtro por ciudad | Patrón 9 (chips con ciudades distintas normalizadas) |
| DIR-04 | Detalle (contacto, horario, promedio, reseñas recientes) | Patrón 1 (`directorio_clinica`, `resenas_clinica` paginada) |
| DIR-05 | "Agendar cita" desde el detalle | Patrón 6 (`solicitar_cita`), Patrón 7 (aceptar y rechazar), Patrón 10 (WhatsApp y Llamar) |
| DIR-06 | Vincular con el código de CLI-05 y ver Mis mascotas | Patrón 4 (`vincular_cliente` + `vinculacion_intentos`), Patrón 5 (`mis_mascotas()`, carné del dueño) |
| REV-01 | Reseña con 1 a 5 estrellas y comentario opcional | Patrón 2 (tabla `resenas`, `guardar_resena`) |
| REV-02 | Volver a calificar edita la reseña | Patrón 2 (`on conflict (clinica_id, autor_id) do update`) |
| REV-03 | Cualquier persona autenticada lee las reseñas | Patrón 2 (policy SELECT `to authenticated`) + RPC con el nombre corto |
| REV-04 | Nadie edita ni borra la reseña de otro | Patrón 2 (RLS `autor_id = auth.uid()` + privilegios por columna) |
| REV-05 | El promedio mostrado es igual al real | Patrón 1 (`round(avg(estrellas)::numeric, 1)` en el servidor) + smoke de paridad |
</phase_requirements>

## Summary

La fase no necesita paquetes nuevos. Todo se arma con Riverpod 3, go_router 17.3.0, supabase_flutter, `url_launcher` (ya instalado, `lanzadorExternoProvider`) y los widgets de `lib/core`. El trabajo pesado está en el servidor:
- 3 columnas en `clinicas`;
- 1 tabla `resenas`;
- 1 tabla interna `vinculacion_intentos`;
- 4 columnas en `citas`;
- unas 9 RPC;
- 1 política de Storage nueva;
- extender `carne_de_mascota` con una rama para el dueño;
- redefinir `actualizar_clinica`.

Hallazgos que cambian el plan:
1. **Nombre real de la columna:** es `clientes.perfiles_id`, no `perfil_id` como dice D-10. El esquema de Fase 2 ya trae `perfiles_id`, `codigo_vinculacion` (6 dígitos, único global) y `codigo_expira_en` (24 h). `generar_codigo_vinculacion` ya se niega a emitir códigos para un cliente vinculado, y el reclamo borra el código. Por eso "ya vinculado a otro perfil" se reduce a "código inválido" sin código extra. [VERIFIED: schema.sql:205-220, 361-416]
2. **El límite de intentos no puede usar `raise`.** Un `raise exception` revierte toda la transacción de la RPC, incluido el registro del intento fallido, así que el contador nunca subiría. `vincular_cliente` debe **devolver un resultado** (`jsonb {ok, motivo, intentos_restantes}`) en vez de lanzar error en los fallos. [ASSUMED: semántica estándar de transacciones de Postgres/PostgREST; HIGH]
3. **`solicitada` ya se filtra mal en la app.** `EstadoCita.desdeValor('solicitada')` devuelve `pendiente`, y `SupabaseCitaRepository.entre()` (agenda semanal) **no filtra por estado**. En cuanto exista la primera solicitud:
   - aparece en la agenda como cita pendiente;
   - cuenta para los avisos de solape en `cita_form_screen`;
   - **programa un recordatorio local** (`recordatorios_providers.dart:207` usa `entre()` y filtra pendiente o confirmada en Dart).

   `proximas()` sí la excluye con `inFilter('estado', ['pendiente','confirmada'])`. Hay que agregar `.neq('estado', 'solicitada')` a `entre()` y leer las solicitudes con su propia consulta y su propia entidad. [VERIFIED: supabase_cita_repository.dart:27-70, cita.dart:15-23, recordatorios_plan.dart:55-69]
4. **El logo no lo ve hoy ningún CLIENTE.** El bucket `clinica-logos` es privado y su política SELECT exige `es_veterinario()` de la misma clínica. `createSignedUrl` exige `select` sobre `storage.objects` [CITED: supabase.com/docs/reference/dart/storage-from-createsignedurl]. La solución sin Edge Function es una política SELECT adicional (permisiva, se suma con OR) que llama a un helper `security definer`. Con eso, el `ClinicaLogo` actual (que firma con `createSignedUrl(path, 3600)`) funciona tal cual para el cliente. Y el PDF del carné (que usa `download`) también. [VERIFIED: schema.sql:3179-3194, clinica_logo_datasource.dart:47-58]
5. **El veterinario de una solicitud es un marcador de posición.** `citas.veterinario_id` es `not null` (D-17 de la Fase 4.1). `solicitar_cita` asigna el admin activo más antiguo de la clínica, y aceptar **siempre** reescribe `veterinario_id` con el elegido o con quien acepta. El trigger `citas_validar_update` ya permite reasignar y editar la fecha en `solicitada`, y ya permite `solicitada -> pendiente|confirmada|cancelada`. [VERIFIED: schema.sql:1723-1776]

**Primary recommendation:** toda la superficie del cliente (directorio, detalle, Mis mascotas, carné) se lee por RPC `security definer` de solo lectura con validación de rol y salida en lista blanca. Las RLS de `clinicas`, `clientes`, `mascotas` y `citas` **no se abren** al rol CLIENTE. Las escrituras del cliente pasan por 3 RPC (`guardar_resena`, `vincular_cliente`, `solicitar_cita`). Las del veterinario (aceptar y rechazar) reutilizan el update directo de `citas` que ya protegen la RLS, el trigger de transiciones y `guard_solo_lectura`.

## Architectural Responsibility Map

| Capability | Primary Tier | Secondary Tier | Rationale |
|------------|-------------|----------------|-----------|
| Listado público de clínicas, promedio y conteo | Database (RPC definer) | Client (orden y filtro) | RLS de `clinicas` sigue privada; REV-05 exige cálculo en servidor |
| Búsqueda y filtro por ciudad | Client (Dart puro) | — | D-06: volumen pequeño, lista ya cargada |
| Logo por plan | Database (RPC decide `logo_path`) + Storage policy | Client (`ClinicaLogo` firma URL) | El plan vive en `_plan_efectivo`; Storage valida la ruta exacta |
| Reseñas (CRUD propio) | Database (RLS + RPC upsert) | Client | REV-04 es control de acceso, no UI |
| Vinculación con límite de intentos | Database (RPC definer + tabla interna) | Client (mensajes) | El límite tiene que vivir en el servidor; si lo lleva el cliente se puede saltar |
| Mis mascotas, próximas citas, carné del dueño | Database (RPC definer, lista blanca) | Client | Evita abrir RLS de 4 tablas; sin historia clínica |
| Solicitud de cita | Database (RPC definer) | Client (form) | El CLIENTE no tiene policy INSERT en `citas` (y no debe tenerla) |
| Aceptar o rechazar | Database (RLS `citas_update` + trigger + guard LP004) | Client (`ControlEscritura`) | Ya existe; solo se agregan columnas |
| Ruteo por rol | Client (go_router `redirect`) | — | Una sola compuerta en `app_router.dart` |
| WhatsApp / Llamar | Client (`lanzadorExternoProvider`) | — | Sin registros en BD (D-08) |

## Standard Stack

### Core (todo ya instalado; sin cambios en `pubspec.yaml`)
| Library | Version | Purpose | Why Standard |
|---------|---------|---------|--------------|
| flutter_riverpod | 3.3.2 (lock) | Providers a mano (`FutureProvider.autoDispose`, acciones con `Ref`) | Patrón del proyecto [VERIFIED: pubspec.lock vía CLAUDE.md] |
| go_router | 17.3.0 (lock) | Segundo `StatefulShellRoute.indexedStack` para el cliente | Ya es el único router [VERIFIED: app_router.dart] |
| supabase_flutter | 2.17.2 (lock) | `rpc()`, `from().upsert`, `storage.createSignedUrl` | Backend único |
| url_launcher | ^6.3.2 | `wa.me` y `tel:` vía `lanzadorExternoProvider` | Ya inyectable y con fake (`test/helpers/fake_url_launcher.dart`) |
| cached_network_image | ^3.4.1 | Logo firmado en tarjetas | Ya lo usa `ClinicaLogo` |
| pdf + printing | (lock) | Carné PDF del dueño (reutiliza `CarnePdfService`) | Fase 5 |

### Alternatives Considered
| Instead of | Could Use | Tradeoff |
|------------|-----------|----------|
| Política Storage SELECT adicional para logos | Edge Function que firma (como `carne`) | Más infraestructura y despliegue manual; la política es SQL idempotente y reutiliza `ClinicaLogo` |
| Política Storage | Bucket público | Rompe D-26 (bucket privado) y `verify_live_schema.sh` ya exige que la URL pública no sirva |
| RPC `mis_mascotas()` definer | Políticas RLS CLIENTE en `clientes`, `mascotas`, `citas`, `cita_mascotas` | 4 políticas nuevas que además alimentan helpers (`es_autor_en_mi_clinica`, embeds de PostgREST); fuga de `notas`, `email`, `cedula`; más superficie para el smoke |
| Tabla `vinculacion_intentos` | Calcular desde otra tabla | No hay otra fuente de intentos fallidos; un fallo no deja rastro sin tabla |
| `guardar_resena` RPC (invoker) | `.upsert(onConflict:'clinica_id,autor_id')` directo | Ambos respetan RLS; la RPC fija `autor_id = auth.uid()` en el servidor, valida la visibilidad y es testeable en el smoke con un solo nombre |

**Installation:** ninguna.

## Package Legitimacy Audit

No se instalan paquetes externos en esta fase. **Packages removed:** none. **Flagged:** none.

## Architecture Patterns

### System Architecture Diagram

```
CLIENTE (app)                                   Supabase (Postgres + Storage)
──────────────                                  ──────────────────────────────
login ─► authProfileProvider ─► redirect(rol) ─┐
                                               ▼
        /cliente (shell 3 pestañas)
 ┌──────────────┬───────────────┬────────────┐
 │ Veterinarias │ Mis mascotas  │ Cuenta     │
 └──────┬───────┴──────┬────────┴─────┬──────┘
        │              │              │ vincular(código) ──► vincular_cliente() ──► [vinculacion_intentos] (cuenta fallos/h)
        │              │                                            └─► clientes.perfiles_id = uid, código = null
        │              └─► mis_mascotas() ──► clientes(perfiles_id=uid) → mascotas → citas futuras (lista blanca)
        │                    └─ tap carné ─► carne_de_mascota(id) [rama dueño] ─► _carne_filas / dosis
        ├─► directorio_clinicas() ──► clinicas ⋈ (vet activo) ⋈ avg/count(resenas) ⋈ _plan_efectivo(logo)
        │      └─ ClinicaLogo(path) ─► storage.createSignedUrl ─► policy clinica_logos_directorio_select
        │                                                        └─► logo_visible_para_mi(name) [definer]
        └─► detalle: directorio_clinica(id) + resenas_clinica(id, cursor)
               ├─ calificar ─► guardar_resena() / delete own (RLS)
               └─ Agendar cita
                    ├─ vinculado a esa clínica ─► solicitar_cita(mascota, fecha, franja, motivo) ─► citas(estado='solicitada')
                    └─ no vinculado ─► wa.me / tel: (lanzadorExternoProvider), sin BD

VETERINARIO (app)
  Agenda ─► sección "Solicitudes (n)" ─► from('citas').eq('estado','solicitada')   (RLS citas_select)
            ├─ Aceptar(hora, vet) ─► update citas set estado, fecha_hora, veterinario_id  ─► trigger citas_validar_update + guard_solo_lectura(LP004)
            └─ Rechazar(motivo)   ─► update citas set estado='cancelada', motivo_rechazo
            finally: invalidate(solicitudes, agendaSemana) + citasRevision++ + inicioRevision++
  Agenda semanal / recordatorios / solapes ─► entre() con estado <> 'solicitada'
  Más ▸ Datos de la clínica ─► actualizar_clinica(..., p_visible_en_directorio, p_horario)
```

### Recommended Project Structure
```
lib/
├── core/utils/texto.dart                     # sinAcentos() extraído (hoy 3 copias privadas)
├── core/utils/telefono_co.dart               # + enlaceLlamada(raw) -> Uri? (tel:+57…)
├── features/directory/                        # NUEVA feature (nombre en inglés como las demás carpetas)
│   ├── data/repositories/supabase_directorio_repository.dart   # directorio_clinicas, directorio_clinica, resenas_clinica, guardar_resena, borrar
│   ├── domain/{clinica_directorio.dart, resena.dart, directorio_failure.dart, filtro_directorio.dart}
│   └── presentation/{directorio_routes.dart, providers/directorio_providers.dart,
│                     screens/{directorio_screen.dart, clinica_detalle_screen.dart},
│                     widgets/{clinica_tarjeta.dart, estrellas.dart, resena_sheet.dart, contactar_clinica.dart}}
├── features/client_portal/                    # NUEVA: shell del cliente
│   ├── data/repositories/supabase_portal_cliente_repository.dart  # vincular_cliente, mis_mascotas, solicitar_cita
│   ├── domain/{mis_mascotas.dart, resultado_vinculacion.dart, portal_failure.dart}
│   └── presentation/{cliente_routes.dart, cliente_shell.dart, providers/…,
│                     screens/{mis_mascotas_screen.dart, cuenta_screen.dart, vincular_screen.dart, solicitud_cita_screen.dart}}
├── features/appointments/
│   ├── domain/entities/solicitud_cita.dart    # entidad propia (NO un valor nuevo de EstadoCita)
│   ├── data/repositories/supabase_cita_repository.dart  # entre() + neq solicitada; solicitudes(); aceptar(); rechazar()
│   └── presentation/widgets/{solicitudes_seccion.dart, aceptar_solicitud_sheet.dart}
└── features/auth/presentation/screens/client_home_screen.dart   # SE BORRA (D-01)
```

### Pattern 1: RPC de directorio (DIR-01, DIR-04, REV-05)

**Forma:** `returns table` para la lista (columnas tipadas, igual que `inicio_resumen`) y `jsonb` para el detalle. Las reseñas se paginan aparte con cursor (keyset) en `resenas_clinica`. Así el detalle no recarga la clínica al pedir "Ver más".

```sql
-- Fase 9: columnas nuevas (D-05)
alter table public.clinicas add column if not exists visible_en_directorio boolean not null default true;
alter table public.clinicas add column if not exists horario text;
alter table public.clinicas drop constraint if exists clinicas_horario_longitud;
alter table public.clinicas add constraint clinicas_horario_longitud
  check (horario is null or char_length(horario) <= 200);

-- Clínica listable: visible y con al menos un veterinario activo. Helper interno.
create or replace function public._clinica_en_directorio(p_clinica uuid)
returns boolean language sql stable security definer set search_path = public
as $$ select exists (
  select 1 from public.clinicas c
  where c.id = p_clinica and c.visible_en_directorio
    and exists (select 1 from public.perfiles p
                where p.clinica_id = c.id and p.rol = 'VETERINARIO' and p.activo)
) $$;
revoke all on function public._clinica_en_directorio(uuid) from public, anon;
grant execute on function public._clinica_en_directorio(uuid) to authenticated; -- la usan políticas RLS

drop function if exists public.directorio_clinicas();
create or replace function public.directorio_clinicas()
returns table (id uuid, nombre text, ciudad text, direccion text, telefono text,
               horario text, logo_path text, calificacion numeric, resenas int)
language sql stable security definer set search_path = public
as $$
  select c.id, c.nombre, c.ciudad, c.direccion, c.telefono, nullif(btrim(c.horario), ''),
         case when coalesce((select e.logo_permitido from public._plan_efectivo(c.id) e), false)
              then c.logo_path end,
         r.promedio, coalesce(r.n, 0)
  from public.clinicas c
  left join lateral (
    select round(avg(x.estrellas)::numeric, 1) as promedio, count(*)::int as n
    from public.resenas x where x.clinica_id = c.id
  ) r on true
  where auth.uid() is not null and public._clinica_en_directorio(c.id)
  order by r.promedio desc nulls last, c.nombre
$$;
revoke all on function public.directorio_clinicas() from public, anon;
grant execute on function public.directorio_clinicas() to authenticated;
```
- **Lista blanca:** nunca `select c.*` ni `to_jsonb(c)`. Así nunca salen `nit`, `created_at` ni datos del plan. `logo_path` sale solo si el plan lo permite, con la misma expresión que `carne_de_mascota` (schema.sql:4031). [VERIFIED: schema.sql]
- `directorio_clinica(p_id)` devuelve un `jsonb`:
  - los mismos campos;
  - `mi_resena` (estrellas, comentario y updated_at del llamador, o null);
  - `vinculado` (bool: existe `clientes` con `clinica_id = p_id and perfiles_id = auth.uid()`);
  - las primeras 10 reseñas.

  Si la clínica no existe **o** no está en el directorio, devuelve `null` (la misma respuesta en los dos casos, para no servir de oráculo). La app muestra "Esta veterinaria ya no está disponible."
- `resenas_clinica(p_clinica uuid, p_antes timestamptz default null, p_antes_id uuid default null, p_limite int default 10)` ordena por `(updated_at desc, id desc)` y devuelve `autor` = `coalesce(nullif(public._nombre_corto(p.nombre), ''), 'Cliente')` y `es_mia`. **Nunca** devuelve `autor_id` ni email. Reutiliza `_nombre_corto`, que ya existe ("Nombre I.", schema.sql:2050). [VERIFIED]
- REV-05: el redondeo va en un solo lugar (la RPC). La app **no** recalcula promedios: muestra `calificacion` con 1 decimal y coma (`4,3`).

### Pattern 2: Tabla `resenas` + RLS (REV-01..04)

```sql
create table if not exists public.resenas (
  id uuid primary key default gen_random_uuid(),
  clinica_id uuid not null references public.clinicas(id) on delete cascade,
  autor_id uuid not null references public.perfiles(id) on delete cascade,
  estrellas smallint not null constraint resenas_estrellas_rango check (estrellas between 1 and 5),
  comentario text constraint resenas_comentario_longitud check (comentario is null or char_length(comentario) <= 500),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint resenas_clinica_autor_key unique (clinica_id, autor_id)   -- REV-02
);
create index if not exists resenas_clinica_reciente_idx on public.resenas (clinica_id, updated_at desc, id desc);
create index if not exists resenas_autor_idx on public.resenas (autor_id);

drop trigger if exists resenas_tocar_updated_at on public.resenas;
create trigger resenas_tocar_updated_at before update on public.resenas
for each row execute procedure public.tocar_updated_at();

alter table public.resenas enable row level security;

create or replace function public.es_cliente()
returns boolean language sql stable security definer set search_path = public
as $$ select exists (select 1 from public.perfiles where id = auth.uid() and rol = 'CLIENTE') $$;

drop policy if exists resenas_select on public.resenas;
create policy resenas_select on public.resenas for select to authenticated using (true);           -- REV-03 (D-13)
drop policy if exists resenas_insert on public.resenas;
create policy resenas_insert on public.resenas for insert to authenticated
  with check (autor_id = auth.uid() and public.es_cliente() and public._clinica_en_directorio(clinica_id));
drop policy if exists resenas_update on public.resenas;
create policy resenas_update on public.resenas for update to authenticated
  using (autor_id = auth.uid() and public.es_cliente())
  with check (autor_id = auth.uid() and public.es_cliente());
drop policy if exists resenas_delete on public.resenas;
create policy resenas_delete on public.resenas for delete to authenticated
  using (autor_id = auth.uid() and public.es_cliente());                                              -- D-14

-- Privilegios por columna (patrón de la Fase 4.1): el autor no puede mover su reseña de clínica ni cambiar autor.
revoke all on public.resenas from anon;
revoke update on public.resenas from authenticated;
grant update (estrellas, comentario) on public.resenas to authenticated;
```
- **Upsert por RPC** `guardar_resena(p_clinica_id uuid, p_estrellas int, p_comentario text)`, `security invoker` (la RLS aplica adentro):
  ```sql
  insert into public.resenas (clinica_id, autor_id, estrellas, comentario)
  values (p_clinica_id, auth.uid(), p_estrellas, nullif(btrim(p_comentario), ''))
  on conflict (clinica_id, autor_id) do update
     set estrellas = excluded.estrellas, comentario = excluded.comentario
  returning id;
  ```
  `on conflict do update` exige que la policy UPDATE también pase, y que haya privilegio de UPDATE sobre las columnas que se asignan (`estrellas`, `comentario`). `updated_at` lo pone el trigger, que corre con el dueño de la tabla; el `grant update` por columna no lo bloquea, porque un trigger BEFORE asigna `NEW` y no pasa por el chequeo de privilegios. [ASSUMED; verificar en el smoke con un upsert real]
- **Por qué `es_cliente()` y no `not es_veterinario()`:** un veterinario **retirado** (`activo = false`) haría falso `es_veterinario()` y podría reseñar. `es_cliente()` mira `rol = 'CLIENTE'`.
- La lectura directa de la tabla (D-13) expone `autor_id` (uuid, no PII). La app **no** lee la tabla directo: usa la RPC, que sí trae el nombre corto. Riesgo aceptado y documentado (ver Security).

### Pattern 3: Logo para el CLIENTE (D-04)

```sql
-- true si p_name es EXACTAMENTE el logo vigente de una clínica que el llamador puede ver:
-- en el directorio, o vinculada por un registro de cliente (carné), y con plan que permite logo.
create or replace function public.logo_visible_para_mi(p_name text)
returns boolean language sql stable security definer set search_path = public
as $$ select exists (
  select 1 from public.clinicas c
  where c.logo_path = p_name
    and coalesce((select e.logo_permitido from public._plan_efectivo(c.id) e), false)
    and (public._clinica_en_directorio(c.id)
         or exists (select 1 from public.clientes cl where cl.clinica_id = c.id and cl.perfiles_id = auth.uid()))
) $$;
revoke all on function public.logo_visible_para_mi(text) from public, anon;
grant execute on function public.logo_visible_para_mi(text) to authenticated;

drop policy if exists clinica_logos_directorio_select on storage.objects;
create policy clinica_logos_directorio_select on storage.objects for select to authenticated
  using (bucket_id = 'clinica-logos' and public.logo_visible_para_mi(name));
```
- Las políticas permisivas se combinan con OR: `clinica_logos_select` (veterinarios) sigue igual.
- La igualdad exacta con `clinicas.logo_path` impide leer logos viejos o de clínicas ocultas.
- Con esto `ClinicaLogo(logoPath: …)` y `clinicaLogoUrlProvider` funcionan sin cambios para el CLIENTE. También el PDF del carné (`download`). [VERIFIED: createSignedUrl requiere `objects: select` — supabase.com/docs/reference/dart/storage-from-createsignedurl]
- Costo: una firma por tarjeta visible (provider `family` + `autoDispose`, URL de 3600 s cacheada por `cached_network_image`). Con decenas de clínicas es aceptable.

### Pattern 4: `vincular_cliente(codigo)` con límite de intentos (DIR-06, D-10)

```sql
create table if not exists public.vinculacion_intentos (
  id bigint generated always as identity primary key,
  perfil_id uuid not null references public.perfiles(id) on delete cascade,
  exito boolean not null,
  created_at timestamptz not null default now()
);
create index if not exists vinculacion_intentos_perfil_idx on public.vinculacion_intentos (perfil_id, created_at desc);
alter table public.vinculacion_intentos enable row level security;   -- sin políticas: solo la RPC escribe/lee
revoke all on public.vinculacion_intentos from public, anon, authenticated;

create or replace function public.vincular_cliente(p_codigo text)
returns jsonb language plpgsql volatile security definer set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_fallos int;
  v_cliente public.clientes;
  v_codigo text := regexp_replace(coalesce(p_codigo, ''), '\D', '', 'g');
begin
  if v_uid is null or not public.es_cliente() then
    raise exception 'Solo una cuenta de dueño puede vincularse.' using errcode = 'insufficient_privilege';
  end if;

  -- Serializa intentos concurrentes del mismo perfil (evita saltarse el límite con peticiones en paralelo).
  perform pg_advisory_xact_lock(hashtextextended('vincular:' || v_uid::text, 0));

  select count(*) into v_fallos from public.vinculacion_intentos
   where perfil_id = v_uid and not exito and created_at > now() - interval '1 hour';
  if v_fallos >= 5 then
    return jsonb_build_object('ok', false, 'motivo', 'bloqueado', 'intentos_restantes', 0);
  end if;

  update public.clientes
     set perfiles_id = v_uid, codigo_vinculacion = null, codigo_expira_en = null
   where v_codigo ~ '^[0-9]{6}$'
     and codigo_vinculacion = v_codigo and codigo_expira_en > now() and perfiles_id is null
  returning * into v_cliente;

  insert into public.vinculacion_intentos (perfil_id, exito) values (v_uid, v_cliente.id is not null);

  if v_cliente.id is null then
    return jsonb_build_object('ok', false, 'motivo', 'invalido', 'intentos_restantes', greatest(0, 4 - v_fallos));
  end if;

  return jsonb_build_object('ok', true,
    'clinica', (select jsonb_build_object('id', c.id, 'nombre', c.nombre) from public.clinicas c where c.id = v_cliente.clinica_id),
    'mascotas', (select count(*) from public.mascotas m where m.dueno_id = v_cliente.id));
end;
$$;
revoke all on function public.vincular_cliente(text) from public, anon;
grant execute on function public.vincular_cliente(text) to authenticated;
```
- **Un solo uso:** el `update … returning` borra el código en la misma sentencia, y el índice único global impide que un código apunte a dos clientes. [VERIFIED: schema.sql:220]
- **Choques:**
  - "ya vinculado a otro perfil" o "ya usado" o "vencido" o "inexistente" dan **el mismo** `motivo: 'invalido'` (sin oráculo de enumeración);
  - el mismo perfil puede vincular varias clínicas (D-10) o dos registros de la misma clínica (duplicados del veterinario). Se permite: no hay restricción, y Mis mascotas agrupa por clínica.
- **`guard_solo_lectura` en `clientes`:** corre, pero `puede_escribir()` devuelve true para quien no es veterinario, así que el plan de la clínica no bloquea el reclamo. [VERIFIED: schema.sql:3464-3470]
- **Mensajes (en `_messageFor` del repo):**
  - `invalido`: "Ese código no es válido o ya venció. Pídele a tu veterinario uno nuevo.";
  - `bloqueado`: "Hiciste demasiados intentos. Espera una hora e inténtalo de nuevo."
- Limpieza: un `delete from vinculacion_intentos where created_at < now() - interval '7 days'` dentro de la misma RPC (barato, sin cron).

### Pattern 5: Mis mascotas y carné del dueño (D-11)

- `mis_mascotas()` (`security definer`, `stable`, solo `es_cliente()`) devuelve `jsonb` agrupado por clínica:
  ```
  [{ clinica: {id, nombre, ciudad, telefono, logo_path(según plan)},
     mascotas: [{id, nombre, especie, raza, fecha_nacimiento}],
     citas: [{id, fecha_hora, estado, franja_preferida, motivo, motivo_rechazo, mascotas:[nombre]}] }]
  ```
  - Filtro: `clientes.perfiles_id = auth.uid()`.
  - Citas: futuras (`fecha_hora >= now()`) en `solicitada|pendiente|confirmada`, más las solicitudes rechazadas (`solicitada_por is not null and estado='cancelada'`) de los últimos 7 días, para que el dueño vea "No aceptada" y el motivo.
  - **Lista blanca:** sin `notas` de la cita, sin `email`, `cedula` ni `notas` del cliente, sin consultas, sin cobros.
- **Carné:** extender `carne_de_mascota(p_mascota_id)` con una rama para el dueño en vez de duplicarla:
  ```sql
  if public.es_veterinario() and v_clinica is not null then
     -- rama actual (sin cambios)
  elsif public.es_cliente() then
     select m.* into v_mascota from public.mascotas m
       join public.clientes cl on cl.id = m.dueno_id and cl.clinica_id = m.clinica_id
      where m.id = p_mascota_id and cl.perfiles_id = auth.uid();
     if not found then raise exception 'No tienes acceso a este carné.' using errcode = 'insufficient_privilege'; end if;
     v_clinica := v_mascota.clinica_id;
  else raise … end if;
  ```
  - Después, todo el cálculo usa `v_clinica` como hoy.
  - Para el dueño, devolver `foto_path` en null (no hay política de Storage de `mascota-fotos` para el CLIENTE) y no devolver `observaciones` internas de anulación. Lo más simple: mantener la forma y vaciar `motivo_anulacion`.
- **UI del carné:** `CarneScreen` lee `miPlanProvider` y `puedeEscribirProvider`. Para un CLIENTE, `miPlanProvider` devuelve `null` y `puedeEscribir` queda en `true`, así que **mostraría "Registrar dosis" y "Compartir"**. Agregar `CarneScreen(soloLectura: true)`, que oculta las 2 acciones de escritura y la hoja de compartir, y conserva el PDF. Ruta del cliente: `/cliente/mascotas/:id/carne`. [VERIFIED: carne_screen.dart:96-170, plan_providers.dart:24-47]

### Pattern 6: `solicitar_cita` (DIR-05, D-08)

Columnas nuevas en `citas` (todas nulas para las citas creadas por el veterinario):
```sql
alter table public.citas add column if not exists solicitada_por uuid references public.perfiles(id) on delete set null;
alter table public.citas add column if not exists franja_preferida text;
alter table public.citas add column if not exists motivo_rechazo text;
-- checks: franja_preferida in ('manana','tarde'); char_length(motivo_rechazo) <= 200
create index if not exists citas_solicitadas_idx on public.citas (clinica_id, created_at) where estado = 'solicitada';
```
`solicitar_cita(p_mascota_id uuid, p_fecha date, p_franja text, p_motivo text default null)`, `security definer`, devuelve `uuid`:
1. `es_cliente()`, o `insufficient_privilege`.
2. La mascota es de un `clientes` con `perfiles_id = auth.uid()`. Si no: "Esa mascota no está vinculada a tu cuenta." (`insufficient_privilege`). La clínica y el cliente **salen de la mascota**, nunca de un parámetro.
3. Rangos: `p_fecha between _hoy_bogota() and _hoy_bogota() + 60`, `p_franja in ('manana','tarde')` y `char_length(motivo) <= 200`.
4. La clínica sigue en el directorio (`_clinica_en_directorio`). Si no, "Esta veterinaria no está recibiendo solicitudes."
5. **Anti-spam:** como máximo 3 solicitudes `solicitada` abiertas por `solicitada_por` y clínica.
6. `veterinario_id` = admin activo más antiguo (la misma consulta que `retirar_miembro`, schema.sql:1386-1390). Si no hay ninguno, un veterinario activo cualquiera.
7. `fecha_hora = (p_fecha + time '09:00' / '14:00') at time zone 'America/Bogota'`. Es un marcador para ordenar; la hora real la fija el veterinario al aceptar.
8. `insert into citas (…, estado, solicitada_por, franja_preferida, motivo) values (…, 'solicitada', auth.uid(), p_franja, coalesce(nullif(btrim(p_motivo),''),'Consulta general'))` y `insert into cita_mascotas`.

   Como la función es definer, se salta la policy `cita_mascotas_insert`, que exige `pendiente|confirmada`. Por eso las guardas de dueño de los pasos 2 y 8 deben estar en la RPC. [CITED: supabase.com/docs/guides/database/postgres/row-level-security — "the owner is `postgres`, which has `bypassrls`"]
- Triggers que corren: `guard_solo_lectura` (pasa: CLIENTE → `puede_escribir()` true). D-15 se cumple: el plan no limita las solicitudes.
- El CLIENTE sigue **sin** policy INSERT ni SELECT en `citas`. `citas_insert` exige `es_veterinario()` y `estado in ('pendiente','confirmada')`. [VERIFIED: schema.sql:1710-1718]

### Pattern 7: Aceptar y rechazar (D-09) reutilizando las transiciones existentes

- No hace falta RPC nueva: el update directo ya está protegido por:
  - `citas_update` (veterinario de la clínica);
  - `citas_validar_update` (`solicitada -> pendiente|confirmada|cancelada`; fecha y reasignación permitidas en `solicitada`; nunca `-> solicitada`);
  - `guard_solo_lectura` (LP004 para el colega en solo lectura).

  Se reutiliza `_actualizarFila` de `SupabaseCitaRepository`, que ya hace `.select('id')` contra el falso éxito y mapea errores con `mensajeErrorCita`. [VERIFIED: supabase_cita_repository.dart:169-210]
  - `aceptarSolicitud(id, fechaHora, veterinarioId, confirmar)` → `{'estado': confirmar ? 'confirmada' : 'pendiente', 'fecha_hora': utc, 'veterinario_id': veterinarioId ?? miId}`. Siempre se manda `veterinario_id`: si el marcador es un admin retirado, el trigger valida al nuevo con `es_miembro_activo`.
  - `rechazarSolicitud(id, motivo)` → `{'estado': 'cancelada', 'motivo_rechazo': motivo?.trim()}`.
- Endurecer el trigger `citas_validar_update` (redefinirlo al final del archivo):
  - `solicitada_por` y `franja_preferida` son inmutables;
  - `motivo_rechazo` solo cambia cuando `old.estado = 'solicitada' and new.estado = 'cancelada'`.
- `retirar_miembro`: agregar `'solicitada'` a `estado in ('pendiente','confirmada')` (schema.sql:1400) para que las solicitudes del veterinario retirado pasen al destino. Si no se agrega, sigue funcionando porque aceptar reasigna, pero la lista mostraría un veterinario retirado.
- **UI:** sección "Solicitudes (n)" arriba de la agenda semanal, solo si `n > 0`. Es de toda la clínica (ignora `filtroAgendaProvider`, porque nadie las tiene asignadas de verdad).
  - Aceptar abre una hoja con día (por defecto la fecha preferida), `TimeStepper` (por defecto 9:00 o 14:00 según la franja), veterinario (si es multi-veterinario) y "Confirmar de una vez".
  - Rechazar abre una hoja con motivo opcional (200).
  - Los dos botones van envueltos en `ControlEscritura` (D-15).
- **Invalidación:** al aceptar o rechazar, en un `finally`:
  - `invalidate(solicitudesProvider)`;
  - `invalidate(agendaSemanaProvider)`;
  - `citasRevisionProvider++`;
  - `inicioRevisionProvider++`.

  Es el mismo patrón que `CitaActions.cambiarEstado` (citas_providers.dart:145-152). `solicitudesProvider` también se relee al volver a la app (`AlReanudar.enRef`) y con pull-to-refresh, porque las solicitudes llegan de otra persona. Sin polling.
- **Nunca "próximas":** `proximas()` ya filtra `pendiente|confirmada`; se agrega una prueba que lo fije. `inicio_resumen()` no cuenta citas. `contarCitasAbiertas` (team) ya filtra.

### Pattern 8: Shell del cliente en go_router (D-01)

```dart
// redirect (app_router.dart): reemplaza la rama actual del cliente
if (!profile.esVeterinario) {
  return location == '/cliente' || location.startsWith('/cliente/') ? null : '/cliente';
}
...
if (location == '/cliente' || location.startsWith('/cliente/')) return '/inicio'; // en lugar de '/cliente' en vetExitPaths
```
```dart
StatefulShellRoute.indexedStack(
  builder: (context, state, shell) => ClienteShell(navigationShell: shell),
  branches: [
    StatefulShellBranch(routes: [GoRoute(path: '/cliente', builder: …DirectorioScreen,
        routes: [GoRoute(path: 'clinica/:id', builder: …ClinicaDetalleScreen,
                   routes: [GoRoute(path: 'solicitar', builder: …SolicitudCitaScreen)])])]),
    StatefulShellBranch(routes: [GoRoute(path: '/cliente/mascotas', builder: …MisMascotasScreen,
        routes: [GoRoute(path: ':id/carne', builder: …CarneScreen(soloLectura: true))])]),
    StatefulShellBranch(routes: [GoRoute(path: '/cliente/cuenta', builder: …CuentaScreen)]),
  ],
),
GoRoute(path: '/cliente/vincular', builder: …VincularScreen), // fuera del shell, pantalla completa
```
- **Las rutas hermanas con prefijo `/cliente` funcionan.** go_router 17.3.0 descarta una ruta padre cuando ninguna subruta encaja con el resto de la ubicación ("If not finding a sub route match, it is considered not matched for this route") y sigue con la siguiente. Así `/cliente/mascotas` cae en la segunda rama aunque `/cliente` sea prefijo. [VERIFIED: go_router-17.3.0/lib/src/match.dart:278-282]
- Mantener `/cliente` como raíz del directorio conserva los 3 tests existentes que esperan `'/cliente'` (`router_auth_offline_test.dart:114`, `router_equipo_test.dart:56,59`).
- Rama de error intacta: `auth.hasError && !auth.hasValue → /inicio`. Un cliente sin red al arrancar ve la tarjeta de error del perfil en Inicio. Es el comportamiento heredado; no se toca (QA F6).

### Pattern 9: Búsqueda y filtro local (DIR-02/03, D-06)

- Extraer `sinAcentos(String)` a `lib/core/utils/texto.dart`. Hoy hay **3 copias privadas idénticas** (`elegir_cliente_sheet.dart:20`, `producto_cobro_sheet.dart:32`, `biologico_picker_sheet.dart:18`). Reemplazarlas es opcional; lo nuevo usa la de `core`. [VERIFIED: grep]
- `filtrarDirectorio(lista, query, ciudad)` es Dart puro en `domain/filtro_directorio.dart`:
  - coincide `sinAcentos(nombre).contains(q) || sinAcentos(ciudad).contains(q)`;
  - el chip de ciudad compara `sinAcentos(ciudad.trim())`, así "Medellín" y "medellin " son el mismo chip. La etiqueta del chip usa la forma más frecuente;
  - el orden del servidor (calificación desc, nombre) se conserva y el filtro no reordena;
  - las clínicas con `ciudad = ''` no generan chip.

### Pattern 10: WhatsApp y Llamar (D-08, no vinculado)

- `numeroWhatsApp(clinica.telefono)` devuelve `null` para fijos (`60x…`) y desconocidos. En ese caso solo se muestra "Llamar". [VERIFIED: telefono_co.dart:104-118]
- Agregar a `telefono_co.dart`: `Uri? enlaceLlamada(String raw)`. Usa `normalizarTelefono` y devuelve `tel:+57XXXXXXXXXX` (celular o fijo), `tel:+<intl>`, o `null` si está vacío o es desconocido. No hay ningún `tel:` en el repo todavía.
- Abrir WhatsApp con `lanzadorExternoProvider.abrir(Uri.https('wa.me', '/$numero', {'text': mensaje}))`. Aquí se acepta el respaldo en el navegador porque no cuenta como recordatorio, a diferencia de VET-25. Llamar también usa `abrir(tel:)`. Si devuelve `false`: snackbar "No pudimos abrir WhatsApp/el teléfono".
- Mensaje sin marca (el renombre a Rondavet está pendiente): "Hola, {clínica}. Los encontré en el directorio de veterinarias y quisiera agendar una cita para mi mascota."
- Sin teléfono en ninguno de los dos formatos: "Esta veterinaria no tiene teléfono registrado."

### Pattern 11: Ajustes del directorio (D-05)

- Redefinir `actualizar_clinica` como `drop function if exists public.actualizar_clinica(text, text, text, text, text, text);` y luego `create` con dos parámetros más:
  - `p_visible_en_directorio boolean default null` (null = sin cambio);
  - `p_horario text default '__sin_cambio__'` (centinela, igual que `p_nit`).

  Así las llamadas actuales siguen siendo válidas y PostgREST no ve sobrecargas ambiguas (precedente: schema.sql:1541-1542, 5513). [VERIFIED]
- `columnasClinica` (repositorio de clínica) y la entidad `Clinica` suman `visibleEnDirectorio` y `horario`. En "Datos de la clínica" van un `SwitchListTile` tematizado ("Mostrar mi clínica en el directorio") y `AppTextField` con 200 caracteres para el horario. Solo el admin edita, igual que hoy.

### Anti-Patterns to Avoid
- **Abrir la RLS de `clinicas`, `clientes`, `mascotas` o `citas` al CLIENTE:** filtra columnas privadas (NIT, notas, cédula, email) y cambia el resultado de los embeds de PostgREST que ya usa la app del veterinario.
- **`raise` en el fallo de `vincular_cliente`:** borra el registro del intento y anula el límite (hallazgo 2).
- **Agregar `solicitada` a `EstadoCita`:** rompe `switch` exhaustivos (`cita_detail_screen.dart:498`, `estado_cita_ui.dart`, `cita_card.dart`, `recordatorios_plan.dart`). Usar una entidad `SolicitudCita` propia y dejar `desdeValor` como está (defensivo).
- **Calcular el promedio en Dart:** viola REV-05 cuando la lista llega paginada o filtrada.
- **`to_jsonb(clinica)` en la RPC:** filtra `nit` el día que se agregue otra columna privada.
- **Reusar `/inicio` o `AppShell` para el cliente:** dispara providers de veterinario (`miPlanProvider`, `inicio_resumen`, que lanza 42501).
- **Mostrar `autor_id` o el email en reseñas:** D-13.

## Don't Hand-Roll

| Problem | Don't Build | Use Instead | Why |
|---------|-------------|-------------|-----|
| Nombre "Nombre I." | Otro formateador | `public._nombre_corto()` (SQL) | Ya existe y está probado (D-20 de la Fase 5) |
| Firmar el logo | Edge Function nueva | Política Storage + `ClinicaLogo` / `clinicaLogoUrlProvider` | Cero infraestructura; widget y caché existentes |
| Normalizar teléfono / wa.me | Regex nuevo | `normalizarTelefono`, `numeroWhatsApp` (+ `enlaceLlamada`) | Plan de numeración CO ya codificado |
| Abrir apps externas | `launchUrl` directo | `lanzadorExternoProvider` | Testeable con `fake_url_launcher.dart` |
| Quitar tildes | 4.ª copia privada | `core/utils/texto.dart` | Hoy hay 3 copias |
| Transiciones de cita | RPC aceptar/rechazar con lógica propia | Update directo + trigger `citas_validar_update` | Una sola máquina de estados |
| Candado en solo lectura | Chequeo ad hoc | `ControlEscritura` + `puedeEscribirProvider` | D-15, patrón de la Fase 5.1 |
| Carné del dueño | Pantalla y PDF nuevos | `CarneScreen(soloLectura: true)` + `CarnePdfService` | D-11 |
| Plan efectivo / logo permitido | Reglas en la RPC | `_plan_efectivo(c.id).logo_permitido` | Fuente única (Fase 5.1) |
| Refrescar al volver a la app | Timer o polling | `AlReanudar.enRef(ref, ref.invalidateSelf)` | Patrón et0 de la Fase 8 |

**Key insight:** casi todo lo difícil (transiciones, plan, logo, carné, normalización de teléfonos, nombre corto) ya existe. El riesgo de esta fase está en **no abrir de más** el acceso y en **filtrar `solicitada`** en cada lectura existente de citas.

## Runtime State Inventory

No es una fase de renombre. Aun así hay estado vivo que cambia al aplicar el schema:

| Category | Items Found | Action Required |
|----------|-------------|------------------|
| Stored data | Todas las clínicas existentes (QA, demo y la del usuario) quedan con `visible_en_directorio = true` por el default (D-05). Hoy no existen citas `solicitada` ni reseñas. | Antes de publicar, marcar las clínicas QA o demo como `false` (update manual en el SQL Editor con OK del usuario). Documentarlo en el plan de aplicación. |
| Live service config | Supabase en la nube: el schema se aplica a mano (SQL Editor) o por MCP con OK explícito. Sin Edge Function nueva. | Paso humano BLOCKING: aplicar `schema.sql`, correr el smoke (nuevo total) y `verify_live_schema.sh`. |
| OS-registered state | Recordatorios locales ya programados (`flutter_local_notifications`) en los teléfonos de los veterinarios. | Ninguna mientras `entre()` excluya `solicitada` antes de que exista la primera solicitud (mismo release). |
| Secrets/env vars | Ninguno nuevo (anon key + sesión). | Ninguna. |
| Build artifacts | Ninguno. | Ninguna. |

## Common Pitfalls

### Pitfall 1: El contador de intentos se revierte
**What goes wrong:** `insert` en `vinculacion_intentos` seguido de `raise exception` revierte el insert, y el límite nunca se alcanza.
**How to avoid:** devolver `jsonb {ok:false, motivo}` y no lanzar error en los fallos esperados. Lanzar solo cuando el rol no es válido.
**Warning signs:** en el smoke, el sexto intento no devuelve `bloqueado`.

### Pitfall 2: Las solicitudes aparecen como citas
**What goes wrong:** `entre()` sin filtro de estado, junto con `desdeValor('solicitada') → pendiente`, hace que la solicitud salga en la agenda, en los solapes y en un recordatorio local.
**How to avoid:** `.neq('estado','solicitada')` en `entre()`, con un test de repositorio que lo verifique en el query string (`estado=neq.solicitada`), igual que el test actual de `proximas()`.

### Pitfall 3: `es_veterinario()` es falso para un veterinario retirado
**What goes wrong:** usar `not es_veterinario()` como "es cliente" deja reseñar, vincular o solicitar a un veterinario retirado.
**How to avoid:** `es_cliente()` comprueba `rol = 'CLIENTE'`. El smoke incluye el caso del veterinario retirado.

### Pitfall 4: Una función definer salta la RLS
**What goes wrong:** `solicitar_cita` y `mis_mascotas` corren como `postgres` (bypassrls), así que cualquier olvido de filtro es una fuga entre clínicas o entre dueños.
**How to avoid:** cada consulta filtra por `perfiles_id = auth.uid()` o por la clínica derivada de la mascota, nunca por un parámetro, y la salida va en lista blanca. Smoke con un segundo dueño y una segunda clínica. [CITED: supabase.com/docs/guides/database/postgres/row-level-security]

### Pitfall 5: Ordenar por `promedio desc` deja las clínicas sin reseñas arriba o mezcladas
**How to avoid:** `order by promedio desc nulls last, nombre`. La app conserva ese orden. Una clínica sin reseñas muestra "Sin reseñas", no "0,0".

### Pitfall 6: La clínica de prueba tiene Pro y no Gratis
**What goes wrong:** toda clínica nueva arranca con 30 días de prueba Pro (`clinicas_crear_plan`), así que en el smoke `logo_permitido` es true y la prueba de "Gratis sin logo" pasa por la razón equivocada.
**How to avoid:** en el setup, `update clinica_planes set prueba_pro_hasta = _hoy_bogota() - 1` para la clínica "Gratis". El bloque R de la Fase 5.1 tiene precedente. [VERIFIED: schema.sql:3443-3456]

### Pitfall 7: `CarneScreen` muestra acciones de veterinario al dueño
**What goes wrong:** `puedeEscribirProvider` devuelve `true` cuando `miPlan` es `null`.
**How to avoid:** el parámetro `soloLectura` y un widget test con el perfil CLIENTE que verifique que no existen "Registrar dosis" ni "Compartir carné".

### Pitfall 8: Sobrecarga ambigua de `actualizar_clinica`
**What goes wrong:** crear la nueva firma sin borrar la de 6 argumentos deja dos funciones, y PostgREST responde 300 o falla.
**How to avoid:** `drop function if exists … (text,text,text,text,text,text)` antes de `create`, y actualizar el payload en `verify_live_schema.sh`.

### Pitfall 9: Los tests del router esperan `/cliente`
**How to avoid:** mantener `/cliente` como raíz del directorio (Pattern 8). Si se cambiara, hay que actualizar 3 tests.

### Pitfall 10: Fecha preferida en la zona del dispositivo
**How to avoid:** mandar `p_fecha` como `date` (`yyyy-mm-dd` de `diaBogota`) y dejar que el servidor arme `fecha_hora` en `America/Bogota`. Al aceptar, armar el instante con los helpers de `zona_bogota.dart`.

## Code Examples

### Repositorio: excluir solicitudes de la agenda (fix obligatorio)
```dart
// supabase_cita_repository.dart — entre()
final rows = await _client
    .from('citas')
    .select(_select)
    .neq('estado', 'solicitada') // Fase 9: una solicitud no ocupa agenda (D-08)
    .gte('fecha_hora', inicioUtc.toUtc().toIso8601String())
    .lt('fecha_hora', finUtc.toUtc().toIso8601String())
    .order('fecha_hora');
```

### Repositorio: solicitudes de la clínica
```dart
Future<List<SolicitudCita>> solicitudes() async {
  final rows = await _client
      .from('citas')
      .select('id, fecha_hora, franja_preferida, motivo, created_at, '
              'clientes!citas_cliente_misma_clinica_fkey(nombre, telefono), '
              'cita_mascotas(mascotas!cita_mascotas_mascota_fkey(id, nombre, especie))')
      .eq('estado', 'solicitada')
      .order('created_at', ascending: true);
  ...
}
```

### Vinculación: resultado sin excepción
```dart
final r = await _client.rpc('vincular_cliente', params: {'p_codigo': codigo}) as Map<String, dynamic>;
if (r['ok'] == true) return ResultadoVinculacion.ok(clinica: r['clinica']['nombre'] as String);
throw PortalFailure(switch (r['motivo']) {
  'bloqueado' => 'Hiciste demasiados intentos. Espera una hora e inténtalo de nuevo.',
  _ => 'Ese código no es válido o ya venció. Pídele a tu veterinario uno nuevo.',
});
```

## State of the Art

| Old Approach | Current Approach | When Changed | Impact |
|--------------|------------------|--------------|--------|
| `ClientHomeScreen` vacío | Shell del cliente con 3 pestañas | Fase 9 | Borrar el archivo y su import en el router |
| `reclamar_codigo_cliente` (diseño de 02-RESEARCH, `returns uuid` + `raise`) | `vincular_cliente` con `jsonb` y límite de intentos | Fase 9 (D-10) | El diseño de la Fase 2 no tenía límite y lanzaba error en el fallo; se reemplaza |
| `solicitada` reservado y leído como pendiente | Entidad `SolicitudCita` + filtro explícito | Fase 9 | Corregir `entre()` |

**Desactualizado:** `modelo-dominio.md` dice que `reclamar_codigo_cliente` "no existe aún" y que "no hay políticas para CLIENTE". Hay que actualizar la skill al cerrar la fase.

## Assumptions Log

| # | Claim | Section | Risk if Wrong |
|---|-------|---------|---------------|
| A1 | Un `raise` en la RPC revierte el insert del intento (transacción única por petición en PostgREST) | Pattern 4, Pitfall 1 | Bajo: el diseño que devuelve jsonb es correcto en cualquier caso |
| A2 | `on conflict do update` con `grant update (estrellas, comentario)` deja que el trigger fije `updated_at` | Pattern 2 | Si falla, también hay que dar `grant update (updated_at)`; el smoke T47 lo detecta |
| A3 | Una política Storage que llama a una función `security definer` de `public` se evalúa bien en `createSignedUrl` y `download` | Pattern 3 | Si no, plan B: Edge Function que firma (patrón `carne`). El smoke T52 y la QA en el emulador lo verifican |
| A4 | Límites: máximo 3 solicitudes abiertas por dueño y clínica, ventana de 60 días, 200 caracteres de motivo | Pattern 6 | Son valores de producto; ajustables sin migración |
| A5 | Las rechazadas se muestran al dueño 7 días | Pattern 5 | Producto; ajustable |
| A6 | El marcador de `veterinario_id` es el admin más antiguo | Pattern 6 | Solo afecta la vista previa; aceptar reasigna |
| A7 | Dejar `visible_en_directorio = true` en las clínicas existentes es aceptable (D-05 lo fija como default) | Runtime State | Clínicas QA visibles para clientes reales: mitigado con el update manual previo |

## Open Questions (RESOLVED)

1. **¿Puede el veterinario desvincular una cuenta?** (por ejemplo, si el dueño vinculó por error o cambió de teléfono)
   - What we know: no hay requisito ni decisión. `generar_codigo_vinculacion` se niega si ya hay vínculo.
   - Recommendation: fuera de alcance en v1. Anotar en el backlog de Linear. Si aparece en QA, una RPC admin `desvincular_cliente` es trivial.
   - RESOLVED: fuera de alcance en v1; issue de Linear I-04 creado en 09-16.
2. **¿Se avisa al veterinario de una solicitud nueva?**
   - What we know: las notificaciones push están diferidas.
   - Recommendation: el contador en Agenda más el refresco al volver a la app. Opcional: un chip "Solicitudes (n)" en Inicio, solo si el UI-SPEC lo pide (no está en D-09).
   - RESOLVED: contador "Solicitudes (n)" en Agenda + refresco al volver a la app (`AlReanudar`), en 09-12 (datos en 09-06); sin chip en Inicio.
3. **Moderación de PII en comentarios.**
   - Recommendation: v1 sin moderación (diferida). Texto de ayuda en el formulario: "No incluyas teléfonos ni datos personales." Opcional en el servidor: rechazar comentarios con `@` o con 7 o más dígitos seguidos (`check_violation` con un mensaje claro). Esto se decide en el plan.
   - RESOLVED: sin filtro de contenido en el servidor en v1 (moderación fuera de alcance); autor como "Nombre I." y tope de 500; riesgo residual en Linear I-02 (09-16).

## Environment Availability

| Dependency | Required By | Available | Version | Fallback |
|------------|------------|-----------|---------|----------|
| Flutter SDK | build/test | ✓ | 3.41.4 stable | — |
| go_router (pub cache) | Pattern 8 | ✓ | 17.3.0 | — |
| Supabase (nube) | schema + smoke | ✓ (paso humano) | — | MCP con OK explícito |
| Emulador Android (vetapp-qa) | QA visual | ✓ (memoria del proyecto) | — | — |
| bash + curl + node | `verify_live_schema.sh` | ✓ (Git Bash) | — | — |

**Missing dependencies with no fallback:** ninguna.

## Validation Architecture

### Test Framework
| Property | Value |
|----------|-------|
| Framework | flutter_test (SDK) + fakes a mano en `test/helpers/` (133 archivos en `test/`); repositorios con `MockClient` de `package:http/testing` (ver `supabase_cita_repository_test.dart`); smoke SQL en `supabase/tests/rls_smoke_test.sql` |
| Config file | `analysis_options.yaml` (flutter_lints); sin config de test |
| Quick run command | `flutter test test/<archivo_tocado>_test.dart` + `flutter analyze` |
| Full suite command | `flutter test` + `flutter analyze` + smoke SQL (301 → **327**) + `bash supabase/tests/verify_live_schema.sh` + `bash tool/dash04_gates.sh <rutas nuevas>` |

### Phase Requirements → Test Map
| Req ID | Behavior | Test Type | Automated Command | File Exists? |
|--------|----------|-----------|-------------------|-------------|
| DIR-01 | RPC solo con campos públicos; visibilidad; logo por plan | SQL smoke | T42–T45 | ❌ |
| DIR-01 | mapeo de filas → `ClinicaDirectorio` (calificación numeric→double, null = sin reseñas) | unit | `flutter test test/supabase_directorio_repository_test.dart` | ❌ Wave 0 |
| DIR-01/D-07 | esqueletos, error con "Reintentar", sin conexión (texto de la Fase 8), vacío | widget | `flutter test test/directorio_screen_test.dart` | ❌ |
| DIR-02/03 | `sinAcentos`, filtro por nombre o ciudad, chips de ciudades distintas normalizadas, orden conservado | unit | `flutter test test/filtro_directorio_test.dart test/texto_test.dart` | ❌ |
| DIR-04 | detalle: horario oculto si está vacío, promedio "4,3", reseñas, "Ver más" (cursor), clínica no disponible | widget | `flutter test test/clinica_detalle_screen_test.dart` | ❌ |
| DIR-04 | logo: `ClinicaLogo` con path, avatar con inicial sin path | widget | idem | ❌ |
| DIR-04 | el CLIENTE puede firmar el logo vigente de una clínica visible, no el de una oculta, Gratis o una ruta vieja | SQL smoke | T52 | ❌ |
| DIR-05 | vinculado → formulario de solicitud; no vinculado → WhatsApp (`wa.me` con texto) y Llamar (`tel:`) vía fake launcher; sin teléfono → mensaje | widget | `flutter test test/clinica_detalle_screen_test.dart` | ❌ |
| DIR-05 | `enlaceLlamada` (celular, fijo 60x, internacional, vacío) | unit | `flutter test test/telefono_co_test.dart` | ✅ ampliar |
| DIR-05 | `solicitar_cita`: solo mascota vinculada, rangos, tope 3, estado `solicitada`, cita_mascotas, fecha_hora Bogotá | SQL smoke | T58–T60 | ❌ |
| DIR-05 | formulario: mascota de esa clínica, fecha ≥ hoy, franja obligatoria, motivo ≤ 200, éxito → snackbar + invalida mis_mascotas | widget | `flutter test test/solicitud_cita_screen_test.dart` | ❌ |
| D-09 | `entre()` manda `estado=neq.solicitada`; `proximas()` sigue con `in.(pendiente,confirmada)`; `solicitudes()` `eq.solicitada` | unit | `flutter test test/supabase_cita_repository_test.dart` | ✅ ampliar |
| D-09 | aceptar y rechazar: veterinario de la clínica sí; otra clínica 0 filas; colega solo lectura LP004; `-> solicitada` prohibido; motivo solo al rechazar | SQL smoke | T61–T64 | ❌ |
| D-09/D-15 | sección "Solicitudes (n)", aceptar con hora y vet, rechazar con motivo, candado en solo lectura, invalidación (`inicioRevision` y `citasRevision` suben en `finally`) | widget + unit | `flutter test test/solicitudes_agenda_test.dart` | ❌ |
| DIR-06 | `vincular_cliente`: éxito, un solo uso, vencido, ya vinculado → mismo `invalido`, 5 fallos → `bloqueado` (incluso con código bueno), otro perfil no afectado, veterinario → 42501 | SQL smoke | T53–T56 | ❌ |
| DIR-06 | `mis_mascotas()` solo los registros propios, lista blanca; carné del dueño sí, ajeno no, veterinario sin regresión | SQL smoke | T57 | ❌ |
| DIR-06 | pantalla Vincular: 6 dígitos, mensajes `invalido`/`bloqueado`, éxito → Mis mascotas recarga | widget | `flutter test test/vincular_screen_test.dart` | ❌ |
| DIR-06/D-11 | Mis mascotas agrupadas por clínica, edad, próximas citas y solicitudes ("Solicitud enviada", "No aceptada" + motivo), vacío con CTA "Vincular" | widget | `flutter test test/mis_mascotas_screen_test.dart` | ❌ |
| D-11 | `CarneScreen(soloLectura: true)` sin "Registrar dosis" ni "Compartir carné" | widget | `flutter test test/carne_screen_test.dart` | ✅/❌ ampliar |
| REV-01/02 | upsert edita (conteo 1), estrellas 1–5, comentario ≤ 500 | SQL smoke | T46–T47 | ❌ |
| REV-01/02 | hoja de reseña: estrellas obligatorias, contador 500, editar precarga, borrar con confirmación | widget | `flutter test test/resena_sheet_test.dart` | ❌ |
| REV-03 | SELECT para cualquier autenticado; nombre corto, sin autor_id ni email en la RPC | SQL smoke | T48, T50 | ❌ |
| REV-04 | otro cliente no edita ni borra; veterinario (activo o retirado) no reseña; autor falso bloqueado; clínica oculta bloqueada | SQL smoke | T49, T51 | ❌ |
| REV-05 | `calificacion = round(avg(estrellas),1)` y `resenas = count(*)` | SQL smoke | T45 | ❌ |
| D-01 | redirect: cliente → `/cliente`, `/cliente/mascotas` y `/cliente/cuenta` sin rebote; veterinario en `/cliente/*` → `/inicio` | widget (router) | `flutter test test/router_cliente_shell_test.dart` (+ los 3 existentes en verde) | ❌ |
| D-05 | interruptor y horario en Datos de la clínica; `actualizar_clinica` con centinelas | widget + SQL | `flutter test test/datos_clinica_screen_test.dart` + T65 | ✅ ampliar / ❌ |
| Visual | pantallas del cliente en claro y oscuro, 48 dp | manual (`vetapp-qa`) + `tool/dash04_gates.sh` | capturas en `qa/` | manual (apariencia) |

### Smoke SQL: bloque T41..T66 (26 checks → total esperado **301 + 26 = 327**)
Bloque nuevo después de T40, con fixtures `d_*` propios:
- 2 clínicas visibles: una Beta con logo, otra Gratis con logo_path y la prueba Pro vencida;
- 1 clínica oculta;
- 1 clínica con su único veterinario retirado;
- 2 CLIENTE (`d_cli_a`, `d_cli_b`);
- 1 veterinario retirado.

Mismo estilo `checks := checks + 1; begin … exception when others then failures := failures || …`. Actualizar la cabecera del archivo con la línea "Fase 9 (bloque T41..T66, 26 checks) … Total esperado: 327".

| # | Check |
|---|-------|
| T41 | Estructura y privilegios: existen las RPC nuevas; `anon` sin execute en ninguna; `authenticated` sí en las públicas; `_clinica_en_directorio` y `logo_visible_para_mi` sin anon; todas `security definer` (salvo `guardar_resena`, invoker) con `search_path` fijado |
| T42 | `directorio_clinicas()` devuelve exactamente las columnas de la lista blanca; ninguna fila trae `nit`; el resultado serializado no contiene el NIT de prueba ni el nombre, teléfono o email de ningún cliente |
| T43 | Visibilidad: la clínica oculta y la clínica sin veterinario activo no aparecen; `directorio_clinica(oculta)` y `directorio_clinica(gen_random_uuid())` devuelven el mismo null |
| T44 | Logo por plan: Beta → `logo_path`; Gratis → null (en lista y detalle) |
| T45 | Promedio y conteo: reseñas 5, 4 y 4 → 4.3 y 3; igual a `round(avg(estrellas),1)` de la tabla; clínica sin reseñas → null y 0 |
| T46 | `guardar_resena` del CLIENTE A crea; repetir con 2 estrellas actualiza (count sigue en 1, `updated_at` avanza o no retrocede) (REV-02) |
| T47 | Checks: estrellas 0 y 6 rechazadas; comentario de 501 rechazado; comentario vacío se guarda como null |
| T48 | SELECT de `resenas` como CLIENTE B y como veterinario ve las 3 filas (REV-03); `anon` no tiene privilegio |
| T49 | CLIENTE B: update y delete de la reseña de A → 0 filas; insert con `autor_id = A` rechazado; update de `clinica_id` sin privilegio (REV-04) |
| T50 | `directorio_clinica` y `resenas_clinica` devuelven `autor` = "Nombre I." y no traen ninguna clave `autor_id` ni `email`; `es_mia` true solo para el autor; el cursor pagina sin repetir |
| T51 | Veterinario activo y veterinario retirado no pueden reseñar ninguna clínica; un CLIENTE no puede reseñar una clínica oculta; A puede borrar su reseña (D-14) |
| T52 | Storage: CLIENTE `select` sobre `storage.objects` del logo vigente Beta → visible; logo Gratis, logo de clínica oculta (no vinculada) y ruta distinta → 0 filas; vinculado a la clínica oculta → visible |
| T53 | `vincular_cliente`: código válido → `ok`, `perfiles_id = uid`, código y expiración en null, devuelve la clínica; el mismo código otra vez → `invalido` |
| T54 | Código vencido → `invalido`; inexistente → `invalido` (misma forma de respuesta); `generar_codigo_vinculacion` sobre un cliente ya vinculado sigue fallando |
| T55 | 5 fallos → el sexto, **con código válido**, devuelve `bloqueado` y no vincula; los intentos quedan registrados (la tabla tiene 6 filas del perfil); CLIENTE B no queda bloqueado |
| T56 | Veterinario (activo) llama `vincular_cliente` → 42501; `anon` sin execute |
| T57 | `mis_mascotas()`: A ve solo las mascotas de sus registros vinculados (2 clínicas, agrupadas); B ve `[]`; la salida no trae `notas`, `email`, `cedula` ni consultas. `carne_de_mascota`: A con la suya OK, con una ajena 42501, veterinario de la clínica sigue OK |
| T58 | `solicitar_cita` de A: crea `estado='solicitada'`, `solicitada_por = A`, `cita_mascotas` con la mascota, `fecha_hora` a las 09:00 Bogotá (mañana), veterinario = admin; la consulta de próximas (`estado in (pendiente,confirmada)`) no la incluye |
| T59 | `solicitar_cita` rechazada: mascota de otro dueño, mascota no vinculada, fecha pasada, fecha a más de 60 días, franja inválida, cuarta solicitud abierta, veterinario llamando (42501), clínica oculta |
| T60 | El CLIENTE no puede `insert` directo en `citas` (ni con `solicitada`) ni leer `citas` o `cita_mascotas` (0 filas) |
| T61 | Aceptar: veterinario de la clínica hace update `solicitada → pendiente` con fecha y veterinario nuevos → OK; `→ confirmada` también OK |
| T62 | Aceptar desde otra clínica → 0 filas; colega en solo lectura → LP004 |
| T63 | Rechazar: `solicitada → cancelada` con `motivo_rechazo`; `motivo_rechazo` en una cita no solicitada rechazado; `cancelada → solicitada` rechazado; `solicitada_por` y `franja_preferida` inmutables |
| T64 | `retirar_miembro` mueve también las solicitudes del retirado al destino |
| T65 | `actualizar_clinica` con `p_visible_en_directorio=false` y `p_horario`: persiste; horario de 201 → rechazado; llamada sin los parámetros nuevos conserva valores y NIT; un no admin → 42501; la clínica desaparece del directorio |
| T66 | Regresión de privacidad: con todas las RPC del cliente ejecutadas, ningún dato de `clientes` de otra clínica sale por `directorio_*` ni por `mis_mascotas` (búsqueda del nombre "Smoke D Privado" en el `jsonb` serializado = 0) |

### `verify_live_schema.sh` (actualización)
- Agregar al `for rpc in …`: `directorio_clinicas directorio_clinica resenas_clinica guardar_resena vincular_cliente mis_mascotas solicitar_cita es_cliente _clinica_en_directorio logo_visible_para_mi`. Payloads:
  - `{"p_id":"0000…"}`;
  - `{"p_clinica":"0000…"}`;
  - `{"p_clinica_id":"0000…","p_estrellas":5,"p_comentario":null}`;
  - `{"p_codigo":"000000"}`;
  - `{"p_mascota_id":"0000…","p_fecha":"2026-01-01","p_franja":"manana"}`;
  - `{"p_name":"x"}`;
  - el resto `{}`.

  Todas sin execute para `anon` → sumarlas a la rama que acepta 404 como "protegida" (precedente: Fase 7 e `inicio_resumen`).
- Actualizar el payload de `actualizar_clinica` con `"p_visible_en_directorio":null,"p_horario":"__sin_cambio__"`.
- Tablas nuevas: `resenas?select=id&limit=1` y `vinculacion_intentos?select=id&limit=1` con `anon` → 401/403/404, o 200 con `[]`. Nunca filas.
- El check existente "clinica-logos privado" debe seguir pasando (la política nueva es `to authenticated`).

### Sampling Rate
- **Per task commit:** `flutter analyze` + el test del archivo tocado.
- **Per wave merge:** `flutter test` completo; se registra ✅/❌ por tarea en `09-VALIDATION.md` (regla del proyecto).
- **Phase gate:** `flutter test` + `flutter analyze` + smoke en vivo con **327 checks** (`RLS SMOKE: PASS (327 checks)`) + `verify_live_schema.sh` → `LIVE_SCHEMA_OK` + `tool/dash04_gates.sh` sobre las pantallas nuevas → `DASH04_GATES: PASS` + QA en el emulador (`vetapp-qa`).

### Wave 0 Gaps
- [ ] `test/helpers/fake_directorio.dart` (`FakeDirectorioRepository`) y `test/helpers/fake_portal_cliente.dart`.
- [ ] Ampliar `test/helpers/fake_citas.dart` con `solicitudes`, `aceptarSolicitud` y `rechazarSolicitud`.
- [ ] `test/texto_test.dart`, `test/filtro_directorio_test.dart`, `test/supabase_directorio_repository_test.dart`, `test/supabase_portal_cliente_repository_test.dart`.
- [ ] `test/router_cliente_shell_test.dart`.
- [ ] Bloque T41..T66 en el smoke y la cabecera con el nuevo total.
- [ ] Framework install: ninguno.

## Security Domain

### Applicable ASVS Categories
| ASVS Category | Applies | Standard Control |
|---------------|---------|-----------------|
| V2 Authentication | parcial | Sesión Supabase existente; ninguna RPC nueva para `anon` |
| V3 Session Management | no | — |
| V4 Access Control | **sí** | `es_cliente()` / `es_veterinario()` + `mi_clinica_id()`; RLS de `resenas`; privilegios por columna; RPC definer con identidad desde `auth.uid()`, nunca desde parámetros |
| V5 Input Validation | **sí** | checks en BD (estrellas, 500, 200, franja, formato 6 dígitos); rangos de fecha en la RPC; validación espejo en los formularios |
| V6 Cryptography | no | Códigos de 6 dígitos ya generados por `gen_random_uuid` (Fase 2) |
| V11 Business Logic (abuso) | **sí** | límite de vinculación (5/h), tope de solicitudes abiertas (3), una reseña por clínica |

### Known Threat Patterns
| Pattern | STRIDE | Standard Mitigation |
|---------|--------|---------------------|
| Enumeración de clínicas ocultas o datos privados (NIT, plan, miembros) | Information disclosure | Lista blanca de columnas; `_clinica_en_directorio`; `directorio_clinica` devuelve el mismo null para oculta e inexistente; solo `authenticated` (T42, T43) |
| Enumeración de clientes vía vinculación | Information disclosure | Respuesta idéntica para inexistente, vencido, usado o ya vinculado; el éxito revela solo la clínica y el conteo de mascotas del registro reclamado (T53, T54) |
| Fuerza bruta de códigos (10^6 combinaciones, 24 h de vigencia) | Spoofing | 5 fallos por hora por perfil con lock consultivo contra peticiones paralelas (T55). Riesgo residual: muchas cuentas falsas (el registro es libre), con éxito ≈ códigos_activos / 10^6 por intento. Aceptado en v1; si crece el uso, añadir límite global por hora o pedir también el teléfono del dueño |
| Spam de reseñas | Tampering / Repudiation | Una por (clínica, autor) (REV-02); solo CLIENTE; solo clínicas del directorio. Riesgo residual: cuentas falsas (sybil). La regla "solo con cita real" queda diferida (ROADMAP) |
| PII en reseñas | Information disclosure | El autor sale como "Nombre I." (`_nombre_corto`), nunca email ni `autor_id` en la RPC; comentario ≤ 500 y texto de ayuda; Open Question 3 sobre filtrar `@` y teléfonos. El SELECT directo de la tabla expone `autor_id` (uuid): riesgo bajo aceptado por D-13 |
| Spam de solicitudes a una clínica | Denial of service (operativo) | Solo dueños vinculados a esa clínica; máximo 3 abiertas; ventana de 60 días (T59) |
| Fuga entre dueños por RPC definer | Information disclosure | Filtro `perfiles_id = auth.uid()` en cada consulta; smoke con dos dueños (T57, T66) |
| Escalada: el CLIENTE escribe en `citas` | Elevation | Sin policies CLIENTE en `citas` ni `cita_mascotas`; solo por `solicitar_cita` (T60) |
| Logo de clínica oculta o ruta vieja | Information disclosure | Igualdad exacta con `clinicas.logo_path` + plan + visibilidad o vínculo (T52) |
| `search_path` hijack en definer | Tampering | `set search_path = public` (convención del proyecto). La documentación de Supabase recomienda `''` + nombres calificados; divergencia ya aceptada en todo el schema [CITED: supabase.com/docs/guides/database/postgres/row-level-security] |

## Project Constraints (from CLAUDE.md)
- Flutter + Supabase con backend real, sin mocks en la app. Diseño del mockup aprobado (terracota/crema, Caprasimo + Figtree), con widgets de `lib/core` y modo oscuro con `ColoresTema`.
- Colombia: COP, `dd/mm/aaaa`, zona `America/Bogota`; teléfonos normalizados `57XXXXXXXXXX`.
- Dominio en español y sin sufijo `UseCase`. Cada feature tiene su `*Failure` en español con doble catch (específico + genérico); la UI captura solo su `Failure`.
- `///` solo en entidades, interfaces y widgets reutilizables. Imports relativos, sin barrel files. `flutter_lints` sin desactivar reglas.
- `schema.sql` es idempotente y la única fuente. Los cambios se aplican con paso humano o MCP con OK explícito. Smoke y `verify_live_schema.sh` crecen con cada cambio, y nunca se escriben URLs ni claves.
- Sin dependencias nuevas sin justificar; sin freezed, mocktail ni generadores.
- Todo cambio de archivos pasa por GSD (`/gsd-execute-phase`).
- Memoria del proyecto:
  - verificar y documentar cada plan (✅/❌ en VALIDATION.md);
  - la marca "Rondavet" no se usa aún (los textos visibles al cliente evitan nombrar la app);
  - `.planning/business/` es local;
  - autonomía: tomar la opción recomendada.

## Sources

### Primary (HIGH confidence)
- `supabase/schema.sql`:
  - 11-200 (tablas base y RLS);
  - 205-220 (vinculación);
  - 361-416 (`generar_codigo_vinculacion`);
  - 548-760 (citas);
  - 1059-1131 (helpers 4.1);
  - 1347-1412 (`retirar_miembro`);
  - 1541-1790 (`crear_cita` / `actualizar_cita` / trigger);
  - 2050 (`_nombre_corto`);
  - 3170-3240 (logo);
  - 3357-3500 (plan);
  - 3746-3800 (`guard_solo_lectura`);
  - 4002-4075 (`carne_de_mascota`);
  - 5513-5580 (`actualizar_clinica`);
  - 5655 (`inicio_resumen`).
- `lib/core/router/app_router.dart`, `supabase_cita_repository.dart`, `cita.dart`, `recordatorios_plan.dart`, `carne_screen.dart`, `plan_providers.dart`, `lanzador_externo.dart`, `telefono_co.dart`, `clinica_logo_datasource.dart`.
- `go_router-17.3.0/lib/src/match.dart:255-282` (pub cache): lógica de descarte de rutas padre.
- `supabase/tests/rls_smoke_test.sql` (cabecera, total 301, estilo de bloques) y `verify_live_schema.sh`.
- `.planning/phases/02-clientes-y-pacientes/02-RESEARCH.md:537-567` (diseño previo de `reclamar_codigo_cliente`).

### Secondary (MEDIUM confidence)
- supabase.com/docs/reference/dart/storage-from-createsignedurl: `createSignedUrl` requiere `objects: select`.
- supabase.com/docs/guides/storage/security/access-control: Storage controlado por políticas en `storage.objects`.
- supabase.com/docs/guides/database/postgres/row-level-security: definer como `postgres` → bypassrls; recomendación de `search_path`.

### Tertiary (LOW confidence)
- Ninguna.

## Metadata

**Confidence breakdown:**
- Standard stack: HIGH, sin paquetes nuevos.
- Architecture: HIGH, todo anclado en código y schema leídos; el ruteo está verificado en la fuente de go_router.
- Pitfalls: HIGH para el filtro de `solicitada` y los helpers de rol; MEDIUM para el comportamiento de privilegios por columna con upsert (A2) y Storage con helper definer (A3). El smoke los cubre.

**Research date:** 2026-11-30
**Valid until:** 2026-12-30 (stack estable; revalidar si cambia `schema.sql` en citas, clínicas o plan antes de planear)
