-- ===== Backend de lanzamiento (quick 261222-y6f, delta idempotente) =====
-- Va al final: sus políticas, privilegios y funciones ganan en cada re-pegado del archivo completo.
-- Códigos propios: RE001 no atendido, RE002 reseña moderada, RE003 reseña no disponible, RE004 tope de reportes.

-- ----- Historia clínica: un cliente o una mascota no se borran desde la app (VET-131) -----
-- Las FK arrastran en cascada consultas, citas, dosis y pesos, así que un DELETE directo borraba la historia que las
-- demás tablas protegen por ser solo-append. Ninguna pantalla ni RPC lo usa; soporte lo hace desde el SQL Editor.
drop policy if exists clientes_delete on public.clientes;
drop policy if exists mascotas_delete on public.mascotas;
revoke delete, truncate on public.clientes from anon, authenticated;
revoke delete, truncate on public.mascotas from anon, authenticated;

-- ----- Constancia de aceptación de términos y política de datos -----
-- Una fila por cuenta y versión, con hora del servidor. Solo-append: authenticated solo lee la suya; escriben la RPC
-- y el trigger de registro. origen distingue la aceptación en el registro (correo aún sin confirmar) de la de la app.
create table if not exists public.consentimientos (
  id uuid primary key default gen_random_uuid(),
  perfil_id uuid not null references public.perfiles(id) on delete cascade,
  version text not null constraint consentimientos_version_formato check (version ~ '^[A-Za-z0-9._-]{1,40}$'),
  origen text not null constraint consentimientos_origen_valido check (origen in ('registro', 'app')),
  aceptado_at timestamptz not null default now(),
  constraint consentimientos_perfil_version_key unique (perfil_id, version)
);
alter table public.consentimientos enable row level security;
drop policy if exists consentimientos_select on public.consentimientos;
create policy consentimientos_select on public.consentimientos for select to authenticated
  using (perfil_id = auth.uid());
revoke all on public.consentimientos from public, anon, authenticated;
grant select on public.consentimientos to authenticated;

-- Repetir la misma versión devuelve la fecha de la primera aceptación.
create or replace function public.aceptar_terminos(p_version text)
returns timestamptz
language plpgsql
volatile
security definer set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
begin
  if v_uid is null or not exists (select 1 from public.perfiles where id = v_uid) then
    raise exception 'Inicia sesión para aceptar los términos.' using errcode = 'insufficient_privilege';
  end if;
  if p_version is null or p_version !~ '^[A-Za-z0-9._-]{1,40}$' then
    raise exception 'La versión de los términos no es válida.' using errcode = 'check_violation';
  end if;
  insert into public.consentimientos (perfil_id, version, origen) values (v_uid, p_version, 'app')
  on conflict (perfil_id, version) do nothing;
  return (select aceptado_at from public.consentimientos where perfil_id = v_uid and version = p_version);
end;
$$;
revoke all on function public.aceptar_terminos(text) from public, anon;
grant execute on function public.aceptar_terminos(text) to authenticated;

-- Trigger de registro: el mismo cuerpo de la Fase 4.1 más la clave opcional terminos_version de la metadata. Un valor
-- ausente o con otra forma se ignora (la cuenta se crea sin constancia y la app la pide al entrar); la hora y el
-- origen nunca salen de la metadata.
create or replace function public.crear_perfil_nuevo_usuario()
returns trigger
language plpgsql
security definer set search_path = public
as $$
declare
  metadata jsonb := coalesce(new.raw_user_meta_data, '{}'::jsonb);
  v_rol public.rol_perfil := coalesce(metadata->>'rol', 'CLIENTE')::public.rol_perfil;
  v_codigo text := nullif(trim(coalesce(metadata->>'codigo_invitacion', '')), '');
  v_clinica uuid;
  v_rol_clinica text;
begin
  if v_rol = 'VETERINARIO' then
    if v_codigo is not null then
      v_clinica := public.consumir_invitacion(v_codigo, new.id);
      v_rol_clinica := 'veterinario';
    else
      insert into public.clinicas(nombre, ciudad, direccion, telefono)
      values (
        coalesce(nullif(trim(metadata->>'clinica_nombre'), ''), 'Clínica sin nombre'),
        coalesce(metadata->>'clinica_ciudad', ''),
        coalesce(metadata->>'clinica_direccion', ''),
        coalesce(metadata->>'clinica_telefono', '')
      ) returning id into v_clinica;
      v_rol_clinica := 'admin';
    end if;
  end if;

  insert into public.perfiles(id, nombre, rol, clinica_id, telefono, rol_clinica, activo)
  values (
    new.id,
    coalesce(metadata->>'nombre', ''),
    v_rol,
    v_clinica,
    coalesce(metadata->>'telefono', ''),
    v_rol_clinica,
    true
  );

  if metadata->>'terminos_version' ~ '^[A-Za-z0-9._-]{1,40}$' then
    insert into public.consentimientos (perfil_id, version, origen)
    values (new.id, metadata->>'terminos_version', 'registro');
  end if;
  return new;
end;
$$;
revoke execute on function public.crear_perfil_nuevo_usuario() from public, anon, authenticated;

-- ----- Reseñas: solo quien fue atendido, moderación, reportes y bloqueo de autores -----

-- 1. Atendido = el veterinario vinculó la cuenta del dueño (clientes.perfiles_id) Y hay al menos una visita:
-- cita completada, consulta, o dosis aplicada en esa clínica (ni externa ni anulada). El dueño no puede fabricar
-- ninguna de las tres: la vinculación exige un código del veterinario y solo un veterinario escribe esas filas.
create or replace function public._cliente_atendido(p_clinica uuid, p_perfil uuid)
returns boolean language sql stable security definer set search_path = public
as $$ select exists (
  select 1 from public.clientes cl
  where cl.clinica_id = p_clinica and cl.perfiles_id = p_perfil
    and (
      exists (select 1 from public.citas ci
               where ci.clinica_id = cl.clinica_id and ci.cliente_id = cl.id and ci.estado = 'completada')
      or exists (select 1 from public.mascotas m join public.consultas co on co.mascota_id = m.id
                  where m.clinica_id = cl.clinica_id and m.dueno_id = cl.id)
      or exists (select 1 from public.mascotas m join public.dosis_aplicadas d on d.mascota_id = m.id
                  where m.clinica_id = cl.clinica_id and m.dueno_id = cl.id and not d.externa and not d.anulada)
    )
) $$;
revoke all on function public._cliente_atendido(uuid, uuid) from public, anon, authenticated;

-- Versión para políticas y RPC: solo responde sobre el llamador (no sirve para averiguar por otra persona).
create or replace function public.fui_atendido(p_clinica uuid)
returns boolean language sql stable security definer set search_path = public
as $$ select auth.uid() is not null and public._cliente_atendido(p_clinica, auth.uid()) $$;
revoke all on function public.fui_atendido(uuid) from public, anon;
grant execute on function public.fui_atendido(uuid) to authenticated;

-- Ocultar o mostrar no cambia la fecha de la reseña (updated_at ordena la lista y marca "editada").
drop trigger if exists resenas_tocar_updated_at on public.resenas;
create trigger resenas_tocar_updated_at before update of estrellas, comentario on public.resenas
for each row execute procedure public.tocar_updated_at();

-- 2. Ocultar sin borrar. 'sin_atencion' = reseña anterior a la regla; los demás motivos son moderación.
-- El ocultamiento de las reseñas previas corre UNA sola vez, junto con la creación de la columna: si se repitiera
-- en cada re-pegado, una clínica podría hacer desaparecer una mala reseña borrando el registro del cliente.
do $$ begin
  if not exists (select 1 from information_schema.columns
                  where table_schema = 'public' and table_name = 'resenas' and column_name = 'oculta_at') then
    alter table public.resenas add column oculta_at timestamptz;
    alter table public.resenas add column oculta_motivo text;
    update public.resenas set oculta_at = now(), oculta_motivo = 'sin_atencion'
     where not public._cliente_atendido(clinica_id, autor_id);
  end if;
end $$;
alter table public.resenas drop constraint if exists resenas_oculta_consistente;
alter table public.resenas add constraint resenas_oculta_consistente check (
  (oculta_at is null) = (oculta_motivo is null)
  and (oculta_motivo is null
       or oculta_motivo in ('sin_atencion', 'ofensiva', 'falsa', 'spam', 'datos_personales', 'otro'))
);

-- 3. Políticas. La tabla solo entrega las reseñas propias: las ajenas se leen por RPC, que nunca devuelve autor_id y
-- aplica ocultas y bloqueos (antes cualquier cuenta leía autor_id por la API y podía seguir a una persona entre
-- clínicas). Crear exige haber sido atendido; se evalúa al crear, así la clínica no quita una reseña desvinculando al
-- dueño. Una moderada no se edita ni se borra para volver a publicarla (la excepción es 'sin_atencion', que el autor
-- reemplaza cuando ya fue atendido).
drop policy if exists resenas_select on public.resenas;
create policy resenas_select on public.resenas for select to authenticated
  using (autor_id = auth.uid());
drop policy if exists resenas_insert on public.resenas;
create policy resenas_insert on public.resenas for insert to authenticated
  with check (autor_id = auth.uid() and public.es_cliente()
              and public._clinica_en_directorio(clinica_id) and public.fui_atendido(clinica_id));
drop policy if exists resenas_update on public.resenas;
create policy resenas_update on public.resenas for update to authenticated
  using (autor_id = auth.uid() and public.es_cliente() and oculta_at is null)
  with check (autor_id = auth.uid() and public.es_cliente() and oculta_at is null);
drop policy if exists resenas_delete on public.resenas;
create policy resenas_delete on public.resenas for delete to authenticated
  using (autor_id = auth.uid() and public.es_cliente()
         and (oculta_at is null or oculta_motivo = 'sin_atencion'));

-- Insert por columna: antes el autor podía escribir updated_at en el futuro y dejar su reseña fija arriba.
revoke insert on public.resenas from authenticated;
grant insert (clinica_id, autor_id, estrellas, comentario) on public.resenas to authenticated;

-- 4. Guardar: primero actualiza la propia, si no hay crea. Sigue siendo security invoker: la RLS decide.
create or replace function public.guardar_resena(p_clinica_id uuid, p_estrellas int, p_comentario text)
returns uuid
language plpgsql
volatile
security invoker
set search_path = public
as $$
declare
  v_id uuid;
begin
  -- Reseña anterior a la regla: se reemplaza por una nueva si el autor ya fue atendido (si no, todo se revierte).
  delete from public.resenas
   where clinica_id = p_clinica_id and autor_id = auth.uid() and oculta_motivo = 'sin_atencion';

  update public.resenas
     set estrellas = p_estrellas, comentario = nullif(btrim(p_comentario), '')
   where clinica_id = p_clinica_id and autor_id = auth.uid() and oculta_at is null
  returning id into v_id;
  if v_id is not null then
    return v_id;
  end if;

  if exists (select 1 from public.resenas
              where clinica_id = p_clinica_id and autor_id = auth.uid() and oculta_at is not null) then
    raise exception 'Tu reseña fue ocultada por incumplir las normas y no se puede cambiar.' using errcode = 'RE002';
  end if;
  if public.es_cliente() and public._clinica_en_directorio(p_clinica_id) and not public.fui_atendido(p_clinica_id) then
    raise exception 'Podrás calificar esta veterinaria después de tu primera visita.' using errcode = 'RE001';
  end if;

  insert into public.resenas (clinica_id, autor_id, estrellas, comentario)
  values (p_clinica_id, auth.uid(), p_estrellas, nullif(btrim(p_comentario), ''))
  on conflict (clinica_id, autor_id) do update
     set estrellas = excluded.estrellas, comentario = excluded.comentario
  returning id into v_id;
  return v_id;
end;
$$;
revoke all on function public.guardar_resena(uuid, int, text) from public, anon;
grant execute on function public.guardar_resena(uuid, int, text) to authenticated;

-- 5. Autores bloqueados por cada persona. Se bloquea por id de reseña: el id del autor nunca sale. Solo cambia las
-- listas de quien bloquea; promedios y conteos son iguales para todos, y ni el autor ni la clínica se enteran.
create table if not exists public.resena_bloqueos (
  id uuid primary key default gen_random_uuid(),
  usuario_id uuid not null references public.perfiles(id) on delete cascade,
  autor_id uuid not null references public.perfiles(id) on delete cascade,
  created_at timestamptz not null default now(),
  constraint resena_bloqueos_uno_por_autor unique (usuario_id, autor_id)
);
create index if not exists resena_bloqueos_autor_idx on public.resena_bloqueos (autor_id);
alter table public.resena_bloqueos enable row level security;
revoke all on public.resena_bloqueos from public, anon, authenticated;

-- 6. Lecturas: mismas firmas y grants; las ocultas no cuentan ni salen, y las de autores bloqueados no salen en las
-- listas del llamador. directorio_clinica agrega puede_resenar y mi_resena.oculta. resenas_clinica también le sirve
-- al veterinario para ver las de su propia clínica aunque esté fuera del directorio.
create or replace function public.directorio_clinicas()
returns table (id uuid, nombre text, ciudad text, direccion text, telefono text,
               horario text, logo_path text, calificacion numeric, num_resenas int)
language sql
stable
security definer set search_path = public
as $$
  select c.id, c.nombre, c.ciudad, c.direccion, c.telefono, nullif(btrim(c.horario), ''),
         case when coalesce((select e.logo_permitido from public._plan_efectivo(c.id) e), false)
              then c.logo_path end,
         r.promedio, coalesce(r.n, 0)
  from public.clinicas c
  left join lateral (
    select round(avg(x.estrellas)::numeric, 1) as promedio, count(*)::int as n
    from public.resenas x where x.clinica_id = c.id and x.oculta_at is null
  ) r on true
  where auth.uid() is not null and public._clinica_en_directorio(c.id)
  order by r.promedio desc nulls last, c.nombre, c.id
$$;

create or replace function public.resenas_clinica(
  p_clinica uuid,
  p_antes timestamptz default null,
  p_antes_id uuid default null,
  p_limite int default 20
)
returns table (id uuid, autor text, estrellas smallint, comentario text,
               created_at timestamptz, updated_at timestamptz, es_mia boolean)
language sql
stable
security definer set search_path = public
as $$
  select r.id,
         coalesce(nullif(public._nombre_corto(p.nombre), ''), 'Cliente'),
         r.estrellas,
         r.comentario,
         r.created_at,
         r.updated_at,
         coalesce(r.autor_id = auth.uid(), false)
  from public.resenas r
  left join public.perfiles p on p.id = r.autor_id
  where auth.uid() is not null
    and r.clinica_id = p_clinica
    and r.oculta_at is null
    and (public._clinica_en_directorio(p_clinica)
         or (public.es_veterinario() and p_clinica = public.mi_clinica_id()))
    and not exists (select 1 from public.resena_bloqueos b where b.usuario_id = auth.uid() and b.autor_id = r.autor_id)
    and (
      p_antes is null
      or (p_antes_id is null and r.updated_at < p_antes)
      or (p_antes_id is not null and (r.updated_at, r.id) < (p_antes, p_antes_id))
    )
  order by r.updated_at desc, r.id desc
  limit least(greatest(coalesce(p_limite, 20), 1), 50)
$$;

-- 7. Reportes. Nadie de la app lee esta tabla: sin políticas y sin privilegios. La clínica no sabe quién reportó,
-- cuántos reportes hay ni que existe uno.
create table if not exists public.resena_reportes (
  id uuid primary key default gen_random_uuid(),
  resena_id uuid not null references public.resenas(id) on delete cascade,
  reportante_id uuid not null references public.perfiles(id) on delete cascade,
  motivo text not null check (motivo in ('ofensiva', 'falsa', 'spam', 'datos_personales', 'otro')),
  detalle text check (detalle is null or char_length(detalle) <= 300),
  created_at timestamptz not null default now(),
  resuelto_at timestamptz,
  constraint resena_reportes_uno_por_persona unique (resena_id, reportante_id)
);
create index if not exists resena_reportes_reportante_idx on public.resena_reportes (reportante_id, created_at desc);
create index if not exists resena_reportes_pendientes_idx on public.resena_reportes (resena_id) where resuelto_at is null;
alter table public.resena_reportes enable row level security;
revoke all on public.resena_reportes from public, anon, authenticated;

-- Autor de una reseña ajena que el llamador puede ver; null si no existe, está oculta, es propia o no la ve (la misma
-- respuesta para todas). Interna: devuelve un id de persona.
create or replace function public._autor_resena_visible(p_resena uuid)
returns uuid
language sql stable security definer set search_path = public
as $$
  select r.autor_id from public.resenas r
   where r.id = p_resena and r.oculta_at is null and r.autor_id <> auth.uid()
     and (public._clinica_en_directorio(r.clinica_id)
          or (public.es_veterinario() and r.clinica_id = public.mi_clinica_id()))
$$;
revoke all on function public._autor_resena_visible(uuid) from public, anon, authenticated;

create or replace function public.reportar_resena(p_resena uuid, p_motivo text, p_detalle text default null)
returns jsonb
language plpgsql
volatile
security definer set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_detalle text := nullif(btrim(coalesce(p_detalle, '')), '');
begin
  if v_uid is null or not (public.es_cliente() or public.es_veterinario()) then
    raise exception 'Inicia sesión para reportar una reseña.' using errcode = 'insufficient_privilege';
  end if;
  if p_motivo is null or p_motivo not in ('ofensiva', 'falsa', 'spam', 'datos_personales', 'otro')
     or char_length(v_detalle) > 300 then
    raise exception 'Revisa el motivo del reporte.' using errcode = 'check_violation';
  end if;

  -- Serializa los reportes de la misma persona: dos toques a la vez no se saltan el tope.
  perform pg_advisory_xact_lock(hashtextextended('reportar:' || v_uid::text, 0));

  if exists (select 1 from public.resena_reportes where resena_id = p_resena and reportante_id = v_uid) then
    return jsonb_build_object('ok', true, 'ya_reportada', true);
  end if;

  if public._autor_resena_visible(p_resena) is null then
    raise exception 'Esa reseña ya no está disponible.' using errcode = 'RE003';
  end if;

  if (select count(*) from public.resena_reportes
       where reportante_id = v_uid and created_at > now() - interval '24 hours') >= 10 then
    raise exception 'Llegaste al máximo de reportes por hoy. Inténtalo mañana.' using errcode = 'RE004';
  end if;

  insert into public.resena_reportes (resena_id, reportante_id, motivo, detalle)
  values (p_resena, v_uid, p_motivo, v_detalle);
  return jsonb_build_object('ok', true, 'ya_reportada', false);
end;
$$;
revoke all on function public.reportar_resena(uuid, text, text) from public, anon;
grant execute on function public.reportar_resena(uuid, text, text) to authenticated;

create or replace function public.bloquear_autor_resena(p_resena uuid)
returns jsonb
language plpgsql
volatile
security definer set search_path = public
as $$
declare
  v_autor uuid;
begin
  if auth.uid() is null or not (public.es_cliente() or public.es_veterinario()) then
    raise exception 'Inicia sesión para bloquear a un autor.' using errcode = 'insufficient_privilege';
  end if;
  v_autor := public._autor_resena_visible(p_resena);
  if v_autor is null then
    raise exception 'Esa reseña ya no está disponible.' using errcode = 'RE003';
  end if;
  insert into public.resena_bloqueos (usuario_id, autor_id) values (auth.uid(), v_autor)
  on conflict (usuario_id, autor_id) do nothing;
  return jsonb_build_object('ok', true, 'ya_bloqueado', not found);
end;
$$;
revoke all on function public.bloquear_autor_resena(uuid) from public, anon;
grant execute on function public.bloquear_autor_resena(uuid) to authenticated;

-- id es el del bloqueo, no el de la persona; autor es el mismo "Nombre I." de las reseñas.
create or replace function public.autores_bloqueados()
returns table (id uuid, autor text, bloqueado_at timestamptz)
language sql
stable
security definer set search_path = public
as $$
  select b.id, coalesce(nullif(public._nombre_corto(p.nombre), ''), 'Cliente'), b.created_at
  from public.resena_bloqueos b join public.perfiles p on p.id = b.autor_id
  where b.usuario_id = auth.uid()
  order by b.created_at desc, b.id
$$;
revoke all on function public.autores_bloqueados() from public, anon;
grant execute on function public.autores_bloqueados() to authenticated;

-- false si el bloqueo no existe o es de otra persona.
create or replace function public.desbloquear_autor(p_bloqueo uuid)
returns boolean
language plpgsql
volatile
security definer set search_path = public
as $$
begin
  delete from public.resena_bloqueos where id = p_bloqueo and usuario_id = auth.uid();
  return found;
end;
$$;
revoke all on function public.desbloquear_autor(uuid) from public, anon;
grant execute on function public.desbloquear_autor(uuid) to authenticated;

-- 8. Operador (solo SQL Editor o service_role, como asignar_plan). No muestra quién reportó; reportes_de_la_clinica
-- avisa si los reportes vienen de la propia clínica reseñada.
--   select * from public.resenas_reportadas();
--   select public.moderar_resena('<resena_id>', true, 'ofensiva');   -- ocultar
--   select public.moderar_resena('<resena_id>', false);              -- dejarla (o volver a mostrarla)
drop function if exists public.resenas_reportadas();
create or replace function public.resenas_reportadas()
returns table (resena_id uuid, clinica text, estrellas smallint, comentario text, publicada timestamptz, oculta boolean,
               reportes int, reportes_de_la_clinica int, motivos text[], detalles text[], ultimo_reporte timestamptz)
language sql
stable
security definer set search_path = public
as $$
  select r.id, c.nombre, r.estrellas, r.comentario, r.updated_at, r.oculta_at is not null,
         count(*)::int,
         (count(*) filter (where p.rol = 'VETERINARIO' and p.clinica_id = r.clinica_id))::int,
         array_agg(distinct x.motivo),
         array_agg(x.detalle order by x.created_at) filter (where x.detalle is not null),
         max(x.created_at)
  from public.resena_reportes x
  join public.resenas r on r.id = x.resena_id
  join public.clinicas c on c.id = r.clinica_id
  left join public.perfiles p on p.id = x.reportante_id
  where x.resuelto_at is null and auth.uid() is null
  group by r.id, c.nombre
  order by count(*) desc, max(x.created_at) desc
$$;
revoke all on function public.resenas_reportadas() from public, anon, authenticated;
grant execute on function public.resenas_reportadas() to service_role;

create or replace function public.moderar_resena(p_resena uuid, p_ocultar boolean, p_motivo text default 'otro')
returns text
language plpgsql
volatile
security definer set search_path = public
as $$
begin
  if auth.uid() is not null then
    raise exception 'Operación reservada a soporte.' using errcode = '42501';
  end if;
  if p_ocultar is null or (p_ocultar and coalesce(p_motivo, '') not in ('ofensiva', 'falsa', 'spam', 'datos_personales', 'otro')) then
    raise exception 'Motivo no válido: usa ofensiva, falsa, spam, datos_personales u otro.' using errcode = 'check_violation';
  end if;

  update public.resenas
     set oculta_at = case when p_ocultar then coalesce(oculta_at, now()) end,
         oculta_motivo = case when p_ocultar then p_motivo end
   where id = p_resena;
  if not found then
    raise exception 'La reseña no existe.' using errcode = 'no_data_found';
  end if;
  update public.resena_reportes set resuelto_at = now() where resena_id = p_resena and resuelto_at is null;
  return case when p_ocultar then 'oculta' else 'visible' end;
end;
$$;
revoke all on function public.moderar_resena(uuid, boolean, text) from public, anon, authenticated;
grant execute on function public.moderar_resena(uuid, boolean, text) to service_role;

-- ----- Solicitudes de cita del dueño vinculado aunque la clínica no esté en el directorio -----
-- El directorio decide quién descubre la clínica, no quién ya es su cliente. Solo cuenta que haya un veterinario
-- activo que reciba la solicitud. El dueño no vinculado sigue bloqueado: la mascota debe ser suya.
create or replace function public._clinica_atiende(p_clinica uuid)
returns boolean language sql stable security definer set search_path = public
as $$ select exists (
  select 1 from public.perfiles p
  where p.clinica_id = p_clinica and p.rol = 'VETERINARIO' and p.activo
) $$;
revoke all on function public._clinica_atiende(uuid) from public, anon, authenticated;

-- El mismo cuerpo de la Fase 9; solo cambia la condición de la clínica.
create or replace function public.solicitar_cita(p_mascota_id uuid, p_fecha date, p_franja text, p_motivo text default null)
returns uuid
language plpgsql
volatile
security definer set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_hoy date := public._hoy_bogota();
  v_ini_hoy timestamptz := (v_hoy::timestamp) at time zone 'America/Bogota';
  v_mascota public.mascotas;
  v_motivo text := nullif(btrim(coalesce(p_motivo, '')), '');
  v_abiertas int;
  v_vet uuid;
  v_id uuid;
begin
  if v_uid is null or not public.es_cliente() then
    raise exception 'Solo una cuenta de dueño puede solicitar citas.' using errcode = 'insufficient_privilege';
  end if;

  select m.* into v_mascota from public.mascotas m
    join public.clientes cl on cl.id = m.dueno_id and cl.clinica_id = m.clinica_id
   where m.id = p_mascota_id and cl.perfiles_id = v_uid;
  if not found then
    raise exception 'Esa mascota no está vinculada a tu cuenta.' using errcode = 'insufficient_privilege';
  end if;

  if p_fecha is null or p_fecha < v_hoy or p_fecha > v_hoy + 60 then
    raise exception 'La fecha preferida debe estar entre hoy y los próximos 60 días.' using errcode = 'check_violation';
  end if;
  if p_franja is null or p_franja not in ('manana', 'tarde') then
    raise exception 'La franja debe ser mañana o tarde.' using errcode = 'check_violation';
  end if;
  if v_motivo is not null and char_length(v_motivo) > 200 then
    raise exception 'El motivo admite máximo 200 caracteres.' using errcode = 'check_violation';
  end if;
  if not public._clinica_atiende(v_mascota.clinica_id) then
    raise exception 'Esta veterinaria no está recibiendo solicitudes.' using errcode = 'check_violation';
  end if;

  -- Anti-spam: máximo 3 solicitudes abiertas por dueño y clínica (serializado por dueño y clínica). Solo cuentan
  -- las vivas, con día preferido desde hoy en Bogotá: las vencidas que nadie atendió no bloquean (WR-03).
  perform pg_advisory_xact_lock(hashtextextended('solicitar:' || v_uid::text || ':' || v_mascota.clinica_id::text, 0));
  select count(*) into v_abiertas from public.citas
   where clinica_id = v_mascota.clinica_id and solicitada_por = v_uid and estado = 'solicitada'
     and fecha_hora >= v_ini_hoy;
  if v_abiertas >= 3 then
    raise exception 'Ya tienes 3 solicitudes pendientes en esta veterinaria.' using errcode = 'check_violation';
  end if;

  -- Veterinario provisional: el admin activo más antiguo (como retirar_miembro), si no, un veterinario activo.
  select p.id into v_vet from public.perfiles p
   where p.clinica_id = v_mascota.clinica_id and p.rol = 'VETERINARIO' and p.activo and p.rol_clinica = 'admin'
   order by p.created_at, p.id
   limit 1;
  if v_vet is null then
    select p.id into v_vet from public.perfiles p
     where p.clinica_id = v_mascota.clinica_id and p.rol = 'VETERINARIO' and p.activo
     order by p.created_at, p.id
     limit 1;
  end if;

  insert into public.citas (clinica_id, cliente_id, veterinario_id, fecha_hora, estado, solicitada_por, franja_preferida, motivo)
  values (
    v_mascota.clinica_id,
    v_mascota.dueno_id,
    v_vet,
    (p_fecha + case when p_franja = 'manana' then time '09:00' else time '14:00' end) at time zone 'America/Bogota',
    'solicitada',
    v_uid,
    p_franja,
    coalesce(v_motivo, 'Consulta general')
  )
  returning id into v_id;

  insert into public.cita_mascotas (cita_id, mascota_id, clinica_id)
  values (v_id, v_mascota.id, v_mascota.clinica_id);

  return v_id;
end;
$$;

-- El mismo cuerpo de la Fase 9 más clinica.acepta_solicitudes, para que la app muestre "Agendar cita".
create or replace function public.mis_mascotas()
returns jsonb
language plpgsql
stable
security definer set search_path = public
as $$
#variable_conflict use_column
declare
  v_uid uuid := auth.uid();
  v_ini_hoy timestamptz := (public._hoy_bogota()::timestamp) at time zone 'America/Bogota';
begin
  if v_uid is null or not public.es_cliente() then
    raise exception 'Solo una cuenta de dueño puede ver sus mascotas.' using errcode = 'insufficient_privilege';
  end if;

  return coalesce((
    select jsonb_agg(g.grupo order by g.nombre, g.id)
    from (
      select c.id, c.nombre, jsonb_build_object(
        'clinica', jsonb_build_object(
          'id', c.id,
          'nombre', c.nombre,
          'ciudad', c.ciudad,
          'telefono', c.telefono,
          'logo_path', case when coalesce((select e.logo_permitido from public._plan_efectivo(c.id) e), false) then c.logo_path end,
          'en_directorio', public._clinica_en_directorio(c.id),
          'acepta_solicitudes', public._clinica_atiende(c.id)
        ),
        'mascotas', coalesce((
          select jsonb_agg(
            jsonb_build_object(
              'id', m.id,
              'nombre', m.nombre,
              'especie', m.especie,
              'raza', m.raza,
              'fecha_nacimiento', m.fecha_nacimiento
            )
            order by m.nombre, m.id
          )
          from public.mascotas m
          join public.clientes cl on cl.id = m.dueno_id and cl.clinica_id = m.clinica_id
          where cl.perfiles_id = v_uid and m.clinica_id = c.id
        ), '[]'::jsonb),
        'citas', coalesce((
          select jsonb_agg(
            jsonb_build_object(
              'id', t.id,
              'fecha_hora', t.fecha_hora,
              'estado', t.estado,
              'franja_preferida', t.franja_preferida,
              'motivo', t.motivo,
              'motivo_rechazo', t.motivo_rechazo,
              'rechazada', (t.estado = 'cancelada' and t.rechazada_at is not null),
              'vencida', (t.estado = 'solicitada' and t.fecha_hora < v_ini_hoy),
              'es_solicitud', t.solicitada_por is not null,
              'mascotas', coalesce((
                select jsonb_agg(m.nombre order by m.nombre)
                from public.cita_mascotas cm
                join public.mascotas m on m.id = cm.mascota_id and m.clinica_id = cm.clinica_id
                where cm.cita_id = t.id
              ), '[]'::jsonb)
            )
            order by (t.estado = 'cancelada' or (t.estado = 'solicitada' and t.fecha_hora < v_ini_hoy)), t.fecha_hora, t.id
          )
          from (
            select ci.id, ci.fecha_hora, ci.estado, ci.franja_preferida, ci.motivo, ci.motivo_rechazo, ci.solicitada_por,
                   ci.rechazada_at
            from public.citas ci
            join public.clientes cl on cl.id = ci.cliente_id and cl.clinica_id = ci.clinica_id
            where cl.perfiles_id = v_uid
              and ci.clinica_id = c.id
              and (
                (ci.estado = 'solicitada' and ci.fecha_hora >= v_ini_hoy - interval '7 days')
                or (ci.estado in ('pendiente', 'confirmada') and ci.fecha_hora >= now())
                or (ci.estado = 'cancelada' and ci.rechazada_at >= now() - interval '7 days')
                or (ci.estado = 'cancelada' and ci.solicitada_por is not null and ci.rechazada_at is null
                    and ci.fecha_hora >= now() and ci.updated_at >= now() - interval '7 days')
              )
            order by (ci.estado = 'cancelada' or (ci.estado = 'solicitada' and ci.fecha_hora < v_ini_hoy)), ci.fecha_hora, ci.id
            limit 5
          ) t
        ), '[]'::jsonb)
      ) as grupo
      from public.clinicas c
      where exists (select 1 from public.clientes cl where cl.clinica_id = c.id and cl.perfiles_id = v_uid)
    ) g
  ), '[]'::jsonb);
end;
$$;

-- El formulario de solicitud lee la clínica de aquí. El dueño vinculado recibe el detalle aunque la clínica esté
-- oculta, pero sin reseñas ni promedio (la clínica eligió no mostrarlos); en_directorio se lo dice a la app.
create or replace function public.directorio_clinica(p_id uuid)
returns jsonb
language plpgsql
stable
security definer set search_path = public
as $$
#variable_conflict use_column
declare
  v_uid uuid := auth.uid();
  v_publica boolean := public._clinica_en_directorio(p_id);
  v_vinculado boolean := exists (select 1 from public.clientes cl where cl.clinica_id = p_id and cl.perfiles_id = auth.uid());
  v_res jsonb;
begin
  if v_uid is null or p_id is null or not (v_publica or (v_vinculado and public._clinica_atiende(p_id))) then
    return null;
  end if;

  select jsonb_build_object(
    'id', c.id,
    'nombre', c.nombre,
    'ciudad', c.ciudad,
    'direccion', c.direccion,
    'telefono', c.telefono,
    'horario', nullif(btrim(c.horario), ''),
    'logo_path', case when coalesce((select e.logo_permitido from public._plan_efectivo(c.id) e), false) then c.logo_path end,
    'calificacion', (select round(avg(x.estrellas)::numeric, 1) from public.resenas x where x.clinica_id = c.id and x.oculta_at is null and v_publica),
    'num_resenas', (select count(*)::int from public.resenas x where x.clinica_id = c.id and x.oculta_at is null and v_publica),
    'total_resenas', (select count(*)::int from public.resenas x where x.clinica_id = c.id and x.oculta_at is null and v_publica),
    'vinculado', v_vinculado,
    'en_directorio', v_publica,
    'puede_resenar', public.es_cliente() and coalesce(
      (select r.oculta_at is null or (r.oculta_motivo = 'sin_atencion' and v_publica and public.fui_atendido(c.id))
         from public.resenas r where r.clinica_id = c.id and r.autor_id = v_uid),
      v_publica and public.fui_atendido(c.id)),
    'mi_resena', (
      select jsonb_build_object(
        'id', r.id,
        'autor', coalesce(nullif(public._nombre_corto(p.nombre), ''), 'Cliente'),
        'estrellas', r.estrellas,
        'comentario', r.comentario,
        'created_at', r.created_at,
        'updated_at', r.updated_at,
        'es_mia', true,
        'oculta', r.oculta_at is not null
      )
      from public.resenas r
      left join public.perfiles p on p.id = r.autor_id
      where r.clinica_id = c.id and r.autor_id = v_uid
    ),
    'resenas_recientes', coalesce((
      select jsonb_agg(
        jsonb_build_object(
          'id', t.id,
          'autor', t.autor,
          'estrellas', t.estrellas,
          'comentario', t.comentario,
          'created_at', t.created_at,
          'updated_at', t.updated_at,
          'es_mia', false
        )
        order by t.updated_at desc, t.id desc
      )
      from (
        select r.id, coalesce(nullif(public._nombre_corto(p.nombre), ''), 'Cliente') as autor,
               r.estrellas, r.comentario, r.created_at, r.updated_at
        from public.resenas r
        left join public.perfiles p on p.id = r.autor_id
        where r.clinica_id = c.id and r.autor_id <> v_uid and r.oculta_at is null and v_publica
          and not exists (select 1 from public.resena_bloqueos b where b.usuario_id = auth.uid() and b.autor_id = r.autor_id)
        order by r.updated_at desc, r.id desc
        limit 3
      ) t
    ), '[]'::jsonb)
  )
  into v_res
  from public.clinicas c
  where c.id = p_id;

  return v_res;
end;
$$;

notify pgrst, 'reload schema';
