-- ===== Fase 9: Directorio (delta idempotente) =====
-- El CLIENTE explora el directorio, reseña, se vincula con un código y solicita citas. Decisiones:
--  D-03 directorio por RPC security definer en lista blanca (las RLS de clinicas siguen privadas; nunca nit,
--       plan ni datos de clientes). D-04 logo solo si el plan lo permite (_plan_efectivo.logo_permitido), también
--       en Storage. D-05 clinicas.visible_en_directorio y clinicas.horario (200), editables por el admin.
--  D-08/D-09 solicitudes de cita: estado 'solicitada' creado solo por solicitar_cita; aceptar/rechazar es el
--       update directo del veterinario (citas_update + citas_validar_update endurecido + guard_solo_lectura).
--  D-10 vinculación de un solo uso con límite de 5 fallos por hora (vinculacion_intentos), sin raise en fallos.
--  D-11 Mis mascotas y carné del dueño en solo lectura. D-12..D-14 resenas: una por (clínica, autor), 1..5
--       estrellas, 500 caracteres, lectura para authenticated, escritura solo del autor CLIENTE, borrable.
--  D-15 sin límite de plan para directorio, reseñas y solicitudes. D-16 smoke T41..T66.
-- Regla futura (diferida, no se aplica en v1): reseñar "solo con cita real" en la clínica.
-- Toda función definer valida el rol y filtra por auth.uid(); el CLIENTE sigue sin políticas en las tablas de
-- la clínica (clinicas, clientes, mascotas, citas, cita_mascotas, dosis_aplicadas).

-- 1. Columnas del directorio (D-05).
alter table public.clinicas add column if not exists visible_en_directorio boolean not null default true;
alter table public.clinicas add column if not exists horario text;
alter table public.clinicas drop constraint if exists clinicas_horario_longitud;
alter table public.clinicas add constraint clinicas_horario_longitud
  check (horario is null or char_length(horario) <= 200);

-- 2. Helpers de rol y de directorio. es_cliente() mira rol = 'CLIENTE' (no "not es_veterinario()", que sería
-- verdadero para un veterinario retirado, Pitfall 3). Las políticas los llaman: execute para authenticated.
create or replace function public.es_cliente()
returns boolean language sql stable security definer set search_path = public
as $$ select exists (
  select 1 from public.perfiles
  where id = auth.uid() and rol = 'CLIENTE'
) $$;

-- Clínica listable: visible y con al menos un veterinario activo.
create or replace function public._clinica_en_directorio(p_clinica uuid)
returns boolean language sql stable security definer set search_path = public
as $$ select exists (
  select 1 from public.clinicas c
  where c.id = p_clinica and c.visible_en_directorio
    and exists (select 1 from public.perfiles p
                where p.clinica_id = c.id and p.rol = 'VETERINARIO' and p.activo)
) $$;

-- 3. Reseñas (REV-01..04).
create table if not exists public.resenas (
  id uuid primary key default gen_random_uuid(),
  clinica_id uuid not null references public.clinicas(id) on delete cascade,
  autor_id uuid not null references public.perfiles(id) on delete cascade,
  estrellas smallint not null,
  comentario text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
alter table public.resenas drop constraint if exists resenas_estrellas_rango;
alter table public.resenas add constraint resenas_estrellas_rango check (estrellas between 1 and 5);
alter table public.resenas drop constraint if exists resenas_comentario_longitud;
alter table public.resenas add constraint resenas_comentario_longitud
  check (comentario is null or char_length(comentario) <= 500);
-- REV-02: una reseña por cliente y clínica.
alter table public.resenas drop constraint if exists resenas_clinica_autor_key;
alter table public.resenas add constraint resenas_clinica_autor_key unique (clinica_id, autor_id);
create index if not exists resenas_clinica_reciente_idx on public.resenas (clinica_id, updated_at desc, id desc);
create index if not exists resenas_autor_idx on public.resenas (autor_id);

drop trigger if exists resenas_tocar_updated_at on public.resenas;
create trigger resenas_tocar_updated_at before update on public.resenas
for each row execute procedure public.tocar_updated_at();

alter table public.resenas enable row level security;

-- D-13: cualquier usuario autenticado lee; solo el autor CLIENTE escribe, y solo en clínicas del directorio.
drop policy if exists resenas_select on public.resenas;
create policy resenas_select on public.resenas for select to authenticated using (true);
drop policy if exists resenas_insert on public.resenas;
create policy resenas_insert on public.resenas for insert to authenticated
  with check (autor_id = auth.uid() and public.es_cliente() and public._clinica_en_directorio(clinica_id));
drop policy if exists resenas_update on public.resenas;
create policy resenas_update on public.resenas for update to authenticated
  using (autor_id = auth.uid() and public.es_cliente())
  with check (autor_id = auth.uid() and public.es_cliente());
-- D-14: el cliente borra su reseña; la clínica no borra ni responde en v1.
drop policy if exists resenas_delete on public.resenas;
create policy resenas_delete on public.resenas for delete to authenticated
  using (autor_id = auth.uid() and public.es_cliente());

-- Privilegios por columna: el autor no mueve su reseña de clínica ni cambia el autor. La lectura directa
-- expone autor_id (uuid, no PII; riesgo aceptado T-09-03): la app usa las RPC, que nunca lo devuelven.
revoke all on public.resenas from public, anon;
revoke all on public.resenas from authenticated;
grant select, insert, delete on public.resenas to authenticated;
revoke update on public.resenas from authenticated;
grant update (estrellas, comentario) on public.resenas to authenticated;

-- 4. Lecturas del directorio (lista blanca explícita: nunca la fila completa de clinicas).
-- calificacion = round(avg(estrellas), 1) en un solo lugar (REV-05); la app no recalcula promedios.
drop function if exists public.directorio_clinicas();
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
    from public.resenas x where x.clinica_id = c.id
  ) r on true
  where auth.uid() is not null and public._clinica_en_directorio(c.id)
  order by r.promedio desc nulls last, c.nombre, c.id
$$;

-- Detalle: los mismos campos más vinculado, mi_resena, 3 reseñas recientes ajenas y el total. Devuelve null
-- tanto para una clínica oculta como para un id inexistente (sin oráculo).
drop function if exists public.directorio_clinica(uuid);
create or replace function public.directorio_clinica(p_id uuid)
returns jsonb
language plpgsql
stable
security definer set search_path = public
as $$
#variable_conflict use_column
declare
  v_uid uuid := auth.uid();
  v_res jsonb;
begin
  if v_uid is null or p_id is null or not public._clinica_en_directorio(p_id) then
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
    'calificacion', (select round(avg(x.estrellas)::numeric, 1) from public.resenas x where x.clinica_id = c.id),
    'num_resenas', (select count(*)::int from public.resenas x where x.clinica_id = c.id),
    'total_resenas', (select count(*)::int from public.resenas x where x.clinica_id = c.id),
    'vinculado', exists (select 1 from public.clientes cl where cl.clinica_id = c.id and cl.perfiles_id = v_uid),
    'mi_resena', (
      select jsonb_build_object(
        'id', r.id,
        'autor', coalesce(nullif(public._nombre_corto(p.nombre), ''), 'Cliente'),
        'estrellas', r.estrellas,
        'comentario', r.comentario,
        'created_at', r.created_at,
        'updated_at', r.updated_at,
        'es_mia', true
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
        where r.clinica_id = c.id and r.autor_id <> v_uid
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

-- Reseñas paginadas por cursor (updated_at desc, id desc). Vacío si la clínica no está en el directorio.
drop function if exists public.resenas_clinica(uuid, timestamptz, uuid, int);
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
    and public._clinica_en_directorio(p_clinica)
    and (
      p_antes is null
      or (p_antes_id is null and r.updated_at < p_antes)
      or (p_antes_id is not null and (r.updated_at, r.id) < (p_antes, p_antes_id))
    )
  order by r.updated_at desc, r.id desc
  limit least(greatest(coalesce(p_limite, 20), 1), 50)
$$;

-- 5. Upsert de la reseña del llamador. security invoker: la RLS de resenas aplica adentro (solo CLIENTE,
-- solo clínicas del directorio para crear, solo estrellas y comentario para actualizar).
drop function if exists public.guardar_resena(uuid, int, text);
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
  insert into public.resenas (clinica_id, autor_id, estrellas, comentario)
  values (p_clinica_id, auth.uid(), p_estrellas, nullif(btrim(p_comentario), ''))
  on conflict (clinica_id, autor_id) do update
     set estrellas = excluded.estrellas, comentario = excluded.comentario
  returning id into v_id;
  return v_id;
end;
$$;

-- 6. Logo para el CLIENTE (D-04): true solo si p_name es EXACTAMENTE el logo vigente de una clínica cuyo plan
-- permite logo y que está en el directorio o vinculada al llamador. El bucket sigue privado; la política de
-- veterinarios (clinica_logos_select) no cambia y las permisivas se combinan con OR.
create or replace function public.logo_visible_para_mi(p_name text)
returns boolean language sql stable security definer set search_path = public
as $$ select auth.uid() is not null and exists (
  select 1 from public.clinicas c
  where c.logo_path = p_name
    and coalesce((select e.logo_permitido from public._plan_efectivo(c.id) e), false)
    and (public._clinica_en_directorio(c.id)
         or exists (select 1 from public.clientes cl where cl.clinica_id = c.id and cl.perfiles_id = auth.uid()))
) $$;

drop policy if exists clinica_logos_directorio_select on storage.objects;
create policy clinica_logos_directorio_select on storage.objects
  for select to authenticated
  using (bucket_id = 'clinica-logos' and public.logo_visible_para_mi(name));

-- 7. Grants de la parte A: nada para anon; authenticated ejecuta todas (los helpers los usan las políticas).
revoke all on function public.es_cliente() from public, anon;
grant execute on function public.es_cliente() to authenticated;
revoke all on function public._clinica_en_directorio(uuid) from public, anon;
grant execute on function public._clinica_en_directorio(uuid) to authenticated;
revoke all on function public.directorio_clinicas() from public, anon;
grant execute on function public.directorio_clinicas() to authenticated;
revoke all on function public.directorio_clinica(uuid) from public, anon;
grant execute on function public.directorio_clinica(uuid) to authenticated;
revoke all on function public.resenas_clinica(uuid, timestamptz, uuid, int) from public, anon;
grant execute on function public.resenas_clinica(uuid, timestamptz, uuid, int) to authenticated;
revoke all on function public.guardar_resena(uuid, int, text) from public, anon;
grant execute on function public.guardar_resena(uuid, int, text) to authenticated;
revoke all on function public.logo_visible_para_mi(text) from public, anon;
grant execute on function public.logo_visible_para_mi(text) to authenticated;

-- 8. Vinculación (DIR-06, D-10). Cada intento queda registrado; 5 fallos en la última hora bloquean incluso
-- un código válido. Los fallos esperados devuelven jsonb y nunca hacen raise (un raise revertiría el registro
-- del intento, Pitfall 1). Vencido, usado, inexistente y ya vinculado dan el mismo 'invalido' (sin oráculo).
create table if not exists public.vinculacion_intentos (
  id bigint generated always as identity primary key,
  perfil_id uuid not null references public.perfiles(id) on delete cascade,
  exito boolean not null,
  created_at timestamptz not null default now()
);
create index if not exists vinculacion_intentos_perfil_idx
  on public.vinculacion_intentos (perfil_id, created_at desc);
-- Sin políticas: solo la RPC (definer) lee y escribe.
alter table public.vinculacion_intentos enable row level security;
revoke all on public.vinculacion_intentos from public, anon, authenticated;

drop function if exists public.vincular_cliente(text);
create or replace function public.vincular_cliente(p_codigo text)
returns jsonb
language plpgsql
volatile
security definer set search_path = public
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

  -- Serializa los intentos del mismo perfil (peticiones en paralelo no se saltan el límite).
  perform pg_advisory_xact_lock(hashtextextended('vincular:' || v_uid::text, 0));

  -- Limpieza barata, sin cron.
  delete from public.vinculacion_intentos where created_at < now() - interval '7 days';

  select count(*) into v_fallos from public.vinculacion_intentos
   where perfil_id = v_uid and not exito and created_at > now() - interval '1 hour';

  if v_fallos >= 5 then
    insert into public.vinculacion_intentos (perfil_id, exito) values (v_uid, false);
    return jsonb_build_object('ok', false, 'motivo', 'bloqueado', 'intentos_restantes', 0);
  end if;

  -- Un solo uso: la misma sentencia vincula y borra el código.
  update public.clientes
     set perfiles_id = v_uid, codigo_vinculacion = null, codigo_expira_en = null
   where v_codigo ~ '^[0-9]{6}$'
     and codigo_vinculacion = v_codigo
     and codigo_expira_en > now()
     and perfiles_id is null
  returning * into v_cliente;

  insert into public.vinculacion_intentos (perfil_id, exito) values (v_uid, v_cliente.id is not null);

  if v_cliente.id is null then
    return jsonb_build_object('ok', false, 'motivo', 'invalido', 'intentos_restantes', greatest(0, 4 - v_fallos));
  end if;

  return jsonb_build_object(
    'ok', true,
    'clinica', (select jsonb_build_object('id', c.id, 'nombre', c.nombre)
                  from public.clinicas c where c.id = v_cliente.clinica_id),
    'mascotas', (select count(*)::int from public.mascotas m
                  where m.dueno_id = v_cliente.id and m.clinica_id = v_cliente.clinica_id)
  );
end;
$$;

-- 9. Columnas de solicitud en citas (todas nulas en las citas creadas por el veterinario).
alter table public.citas add column if not exists solicitada_por uuid references public.perfiles(id) on delete set null;
alter table public.citas add column if not exists franja_preferida text;
alter table public.citas add column if not exists motivo_rechazo text;
alter table public.citas drop constraint if exists citas_franja_preferida_check;
alter table public.citas add constraint citas_franja_preferida_check
  check (franja_preferida is null or franja_preferida in ('manana', 'tarde'));
alter table public.citas drop constraint if exists citas_motivo_rechazo_longitud;
alter table public.citas add constraint citas_motivo_rechazo_longitud
  check (motivo_rechazo is null or char_length(motivo_rechazo) <= 200);
create index if not exists citas_solicitadas_idx on public.citas (clinica_id, created_at) where estado = 'solicitada';

-- 10. Mis mascotas (D-11): agrupado por clínica vinculada, en lista blanca. Cada subconsulta filtra por
-- clientes.perfiles_id = auth.uid() (la función salta la RLS, Pitfall 4). Sin notas, email, cédula, consultas
-- ni cobros. Citas: futuras solicitada|pendiente|confirmada y solicitudes rechazadas de los últimos 7 días,
-- hasta 5 por clínica.
drop function if exists public.mis_mascotas();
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
          'en_directorio', public._clinica_en_directorio(c.id)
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
              'es_solicitud', t.solicitada_por is not null,
              'mascotas', coalesce((
                select jsonb_agg(m.nombre order by m.nombre)
                from public.cita_mascotas cm
                join public.mascotas m on m.id = cm.mascota_id and m.clinica_id = cm.clinica_id
                where cm.cita_id = t.id
              ), '[]'::jsonb)
            )
            order by t.fecha_hora, t.id
          )
          from (
            select ci.id, ci.fecha_hora, ci.estado, ci.franja_preferida, ci.motivo, ci.motivo_rechazo, ci.solicitada_por
            from public.citas ci
            join public.clientes cl on cl.id = ci.cliente_id and cl.clinica_id = ci.clinica_id
            where cl.perfiles_id = v_uid
              and ci.clinica_id = c.id
              and (
                (ci.estado = 'solicitada' and ci.fecha_hora >= v_ini_hoy)
                or (ci.estado in ('pendiente', 'confirmada') and ci.fecha_hora >= now())
                or (ci.estado = 'cancelada' and ci.solicitada_por is not null
                    and ci.updated_at >= now() - interval '7 days')
              )
            order by ci.fecha_hora, ci.id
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

-- 11. Carné (D-11): rama del dueño. El veterinario conserva exactamente la salida anterior; el dueño solo ve
-- mascotas de sus registros vinculados, sin foto_path (no hay política de Storage de fotos para el CLIENTE)
-- y con motivo_anulacion vacío.
create or replace function public.carne_de_mascota(p_mascota_id uuid)
returns jsonb
language plpgsql stable security definer set search_path = public
as $$
declare
  v_clinica uuid := public.mi_clinica_id();
  v_hoy date := public._hoy_bogota();
  v_mascota public.mascotas;
  v_cliente public.clientes;
  v_es_dueno boolean := false;
begin
  if public.es_veterinario() and v_clinica is not null then
    select * into v_mascota from public.mascotas
    where id = p_mascota_id and clinica_id = v_clinica;
    if not found then
      raise exception 'La mascota no pertenece a tu clínica.' using errcode = 'insufficient_privilege';
    end if;
  elsif public.es_cliente() then
    select m.* into v_mascota from public.mascotas m
      join public.clientes cl on cl.id = m.dueno_id and cl.clinica_id = m.clinica_id
     where m.id = p_mascota_id and cl.perfiles_id = auth.uid();
    if not found then
      raise exception 'No tienes acceso a este carné.' using errcode = 'insufficient_privilege';
    end if;
    v_clinica := v_mascota.clinica_id;
    v_es_dueno := true;
  else
    raise exception 'Solo un veterinario puede ver el carné.' using errcode = 'insufficient_privilege';
  end if;
  select * into v_cliente from public.clientes where id = v_mascota.dueno_id;

  return jsonb_build_object(
    'hoy', v_hoy,
    'mascota', jsonb_build_object(
      'id', v_mascota.id, 'nombre', v_mascota.nombre, 'especie', v_mascota.especie,
      'raza', v_mascota.raza, 'fecha_nacimiento', v_mascota.fecha_nacimiento,
      'foto_path', case when v_es_dueno then null else v_mascota.foto_path end
    ),
    'dueno', jsonb_build_object('nombre', v_cliente.nombre, 'telefono', v_cliente.telefono),
    'clinica', (
      select jsonb_build_object(
        'nombre', cl.nombre, 'ciudad', cl.ciudad, 'direccion', cl.direccion, 'telefono', cl.telefono, 'logo_path', case when coalesce((select e.logo_permitido from public._plan_efectivo(cl.id) e), false) then cl.logo_path end
      )
      from public.clinicas cl where cl.id = v_clinica
    ),
    'biologicos', coalesce((
      select jsonb_agg(to_jsonb(f) - 'mascota_id' order by f.biologico_nombre)
      from public._carne_filas(v_clinica, p_mascota_id, v_hoy) f
    ), '[]'::jsonb),
    'dosis', coalesce((
      select jsonb_agg(
        jsonb_build_object(
          'id', d.id,
          'codigo_protocolo', d.codigo_protocolo,
          'biologico_nombre', d.biologico_nombre,
          'tipo', d.tipo,
          'fecha_aplicacion', d.fecha_aplicacion,
          'etiqueta_dosis', po.etiqueta_dosis,
          'es_ultima', coalesce(po.es_ultima, false),
          'producto', d.producto,
          'lote', d.lote,
          'observaciones', d.observaciones,
          'externa', d.externa,
          'clinica_externa', d.clinica_externa,
          'es_refuerzo', d.es_refuerzo,
          'cita_id', d.cita_id,
          'anulada', d.anulada,
          'motivo_anulacion', case when v_es_dueno then '' else d.motivo_anulacion end,
          'anulada_at', d.anulada_at,
          'veterinario', jsonb_build_object(
            'nombre', pf.nombre, 'matricula', pf.matricula, 'activo', pf.activo
          )
        )
        order by d.fecha_aplicacion desc, d.created_at desc
      )
      from public.dosis_aplicadas d
      left join public._dosis_posiciones(v_clinica, p_mascota_id) po on po.dosis_id = d.id
      left join public.perfiles pf on pf.id = d.veterinario_id
      where d.mascota_id = p_mascota_id and d.clinica_id = v_clinica
    ), '[]'::jsonb)
  );
end;
$$;

-- 12. Solicitar cita (DIR-05, D-08). La clínica y el cliente salen de la mascota del llamador, nunca de un
-- parámetro (la función salta las políticas de citas y cita_mascotas, Pitfall 4). fecha_hora es un marcador
-- en Bogotá (09:00 mañana, 14:00 tarde); la hora real la fija el veterinario al aceptar. Sin límite de plan
-- (D-15): guard_solo_lectura deja pasar al CLIENTE.
drop function if exists public.solicitar_cita(uuid, date, text, text);
create or replace function public.solicitar_cita(p_mascota_id uuid, p_fecha date, p_franja text, p_motivo text default null)
returns uuid
language plpgsql
volatile
security definer set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_hoy date := public._hoy_bogota();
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
  if not public._clinica_en_directorio(v_mascota.clinica_id) then
    raise exception 'Esta veterinaria no está recibiendo solicitudes.' using errcode = 'check_violation';
  end if;

  -- Anti-spam: máximo 3 solicitudes abiertas por dueño y clínica (serializado por dueño y clínica).
  perform pg_advisory_xact_lock(hashtextextended('solicitar:' || v_uid::text || ':' || v_mascota.clinica_id::text, 0));
  select count(*) into v_abiertas from public.citas
   where clinica_id = v_mascota.clinica_id and solicitada_por = v_uid and estado = 'solicitada';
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

-- 13. citas_validar_update endurecido (D-09): el mismo cuerpo de la Fase 4.1 más dos reglas de solicitudes.
--  * solicitada_por y franja_preferida son inmutables (la acción on delete set null de la FK, que corre como
--    trigger anidado, sí puede poner solicitada_por en null al borrar el perfil).
--  * motivo_rechazo solo se registra en la transición solicitada -> cancelada.
-- El trigger citas_validar_update ya apunta a esta función por nombre; no hace falta recrearlo.
create or replace function public.citas_validar_update()
returns trigger
language plpgsql
set search_path = public
as $$
declare
  v_en_ventana boolean;
begin
  v_en_ventana := old.updated_at >= now() - interval '10 minutes';

  if new.cliente_id is distinct from old.cliente_id
     or new.clinica_id is distinct from old.clinica_id then
    raise exception 'No se puede cambiar el cliente ni la clínica de una cita.'
      using errcode = 'check_violation';
  end if;

  if (new.solicitada_por is distinct from old.solicitada_por
      and not (new.solicitada_por is null and pg_trigger_depth() > 1))
     or new.franja_preferida is distinct from old.franja_preferida then
    raise exception 'La solicitud original no se puede modificar.'
      using errcode = 'check_violation';
  end if;

  if new.motivo_rechazo is distinct from old.motivo_rechazo
     and not (old.estado = 'solicitada' and new.estado = 'cancelada') then
    raise exception 'El motivo de rechazo solo se registra al rechazar una solicitud.'
      using errcode = 'check_violation';
  end if;

  if new.veterinario_id is distinct from old.veterinario_id then
    if old.estado not in ('solicitada', 'pendiente', 'confirmada') then
      raise exception 'Solo se pueden reasignar citas pendientes o confirmadas.'
        using errcode = 'check_violation';
    end if;
    if not public.es_miembro_activo(new.veterinario_id) then
      raise exception 'Ese veterinario ya no está en tu clínica.'
        using errcode = 'check_violation';
    end if;
  end if;

  if old.estado not in ('solicitada', 'pendiente', 'confirmada') and (
       new.fecha_hora is distinct from old.fecha_hora
       or new.duracion_min is distinct from old.duracion_min
       or new.modalidad is distinct from old.modalidad
       or new.direccion is distinct from old.direccion
       or new.motivo is distinct from old.motivo
       or new.notas is distinct from old.notas
     ) then
    raise exception 'Solo se pueden editar citas pendientes o confirmadas.'
      using errcode = 'check_violation';
  end if;

  if new.estado is distinct from old.estado and not (
       (old.estado = 'solicitada' and new.estado in ('pendiente', 'confirmada', 'cancelada'))
    or (old.estado = 'pendiente' and new.estado in ('confirmada', 'completada', 'cancelada', 'no_asistio'))
    or (old.estado = 'confirmada' and new.estado in ('pendiente', 'completada', 'cancelada', 'no_asistio'))
    or (old.estado in ('cancelada', 'no_asistio') and new.estado = 'pendiente')
    or (old.estado in ('cancelada', 'no_asistio') and new.estado = 'confirmada' and v_en_ventana)
    or (old.estado = 'completada' and new.estado in ('pendiente', 'confirmada') and v_en_ventana)
  ) then
    raise exception 'Cambio de estado no permitido: % -> %.', old.estado, new.estado
      using errcode = 'check_violation';
  end if;

  return new;
end;
$$;

-- 14. retirar_miembro: el mismo cuerpo de la Fase 4.1, y las solicitudes ('solicitada') del retirado también
-- pasan al destino.
create or replace function public.retirar_miembro(p_miembro uuid, p_reasignar_a uuid default null)
returns integer
language plpgsql
security definer set search_path = public
as $$
declare
  v_clinica uuid := public.mi_clinica_id();
  v_target public.perfiles;
  v_otros_admins integer;
  v_dest uuid;
  v_movidas integer;
begin
  if not public.es_admin_clinica() or v_clinica is null then
    raise exception 'Solo un administrador puede hacer esto.' using errcode = '42501';
  end if;

  perform 1 from public.perfiles
  where clinica_id = v_clinica and rol = 'VETERINARIO' and activo
  order by id
  for update;

  select * into v_target from public.perfiles
  where id = p_miembro and rol = 'VETERINARIO' and activo and clinica_id = v_clinica;

  if not found then
    raise exception 'Ese veterinario ya no está en tu clínica.' using errcode = '23503';
  end if;

  select count(*) into v_otros_admins from public.perfiles
  where clinica_id = v_clinica and rol = 'VETERINARIO' and activo
    and rol_clinica = 'admin' and id <> p_miembro;

  if v_target.rol_clinica = 'admin' and v_otros_admins = 0 then
    raise exception 'La clínica debe tener al menos un administrador.' using errcode = 'P0001';
  end if;

  v_dest := p_reasignar_a;
  if v_dest is null then
    if p_miembro = auth.uid() then
      select p.id into v_dest from public.perfiles p
      where p.clinica_id = v_clinica and p.rol = 'VETERINARIO' and p.activo
        and p.rol_clinica = 'admin' and p.id <> p_miembro
      order by p.created_at, p.id
      limit 1;
    else
      v_dest := auth.uid();
    end if;
  end if;

  if v_dest is null or v_dest = p_miembro or not public.es_miembro_activo(v_dest) then
    raise exception 'Ese veterinario ya no está en tu clínica.' using errcode = '23503';
  end if;

  update public.citas
  set veterinario_id = v_dest
  where clinica_id = v_clinica
    and veterinario_id = p_miembro
    and estado in ('solicitada', 'pendiente', 'confirmada')
    and fecha_hora >= now();
  get diagnostics v_movidas = row_count;

  update public.perfiles set activo = false where id = p_miembro;

  return v_movidas;
end;
$$;

-- 15. actualizar_clinica con visibilidad y horario (D-05). Una sola firma (8 argumentos): se quita la de 6 para
-- que PostgREST no vea sobrecargas ambiguas (PGRST203, Pitfall 8). En una re-ejecución completa la Fase 7
-- recrea la de 6 y este bloque, que va después, la vuelve a quitar. Mismo cuerpo que la Fase 7; los dos
-- parámetros nuevos tienen default "sin cambio": p_visible_en_directorio null conserva el valor y p_horario
-- '__sin_cambio__' conserva el horario (cualquier otro valor se recorta; vacío -> null; > 200 lo rechaza el
-- check clinicas_horario_longitud).
drop function if exists public.actualizar_clinica(text, text, text, text, text, text);
create or replace function public.actualizar_clinica(
  p_nombre text,
  p_ciudad text,
  p_direccion text,
  p_telefono text,
  p_logo_path text,
  p_nit text default '__sin_cambio__',
  p_visible_en_directorio boolean default null,
  p_horario text default '__sin_cambio__'
)
returns jsonb
language plpgsql
volatile
security definer
set search_path = public
as $$
declare
  v_clinica uuid := public.mi_clinica_id();
  v_nombre text := trim(coalesce(p_nombre, ''));
  v_ciudad text := trim(coalesce(p_ciudad, ''));
  v_direccion text := trim(coalesce(p_direccion, ''));
  v_telefono text := trim(coalesce(p_telefono, ''));
  v_nit_sin_cambio boolean := coalesce(p_nit = '__sin_cambio__', false);
  v_nit text := case when coalesce(p_nit = '__sin_cambio__', false) then null
                     else nullif(regexp_replace(btrim(coalesce(p_nit, '')), '[.[:space:]]', '', 'g'), '') end;
  v_horario_sin_cambio boolean := coalesce(p_horario = '__sin_cambio__', false);
  v_horario text := case when coalesce(p_horario = '__sin_cambio__', false) then null
                         else nullif(btrim(coalesce(p_horario, '')), '') end;
  v_row public.clinicas;
begin
  if not public.es_admin_clinica() or v_clinica is null then
    raise exception 'Solo los administradores pueden cambiar los datos de la clínica.'
      using errcode = 'insufficient_privilege';
  end if;

  if v_nombre = '' or length(v_nombre) > 120
     or length(v_ciudad) > 80
     or length(v_direccion) > 160
     or length(v_telefono) > 30 then
    raise exception 'Revisa los datos de la clínica.' using errcode = 'check_violation';
  end if;

  if v_nit is not null and v_nit !~ '^[0-9]{5,12}(-[0-9])?$' then
    raise exception 'Revisa el NIT o la cédula.' using errcode = 'check_violation';
  end if;

  if p_logo_path is not null then
    if p_logo_path !~ ('^' || v_clinica::text || '/logo-[0-9]{10,16}\.jpg$')
       or not exists (
         select 1 from storage.objects
         where bucket_id = 'clinica-logos' and name = p_logo_path
       ) then
      raise exception 'El logo no es válido. Súbelo de nuevo.' using errcode = 'check_violation';
    end if;
  end if;

  update public.clinicas
     set nombre = v_nombre,
         ciudad = v_ciudad,
         direccion = v_direccion,
         telefono = v_telefono,
         logo_path = p_logo_path,
         nit = case when v_nit_sin_cambio then clinicas.nit else v_nit end,
         visible_en_directorio = coalesce(p_visible_en_directorio, clinicas.visible_en_directorio),
         horario = case when v_horario_sin_cambio then clinicas.horario else v_horario end
   where id = v_clinica
   returning * into v_row;

  return jsonb_build_object(
    'id', v_row.id,
    'nombre', v_row.nombre,
    'ciudad', v_row.ciudad,
    'direccion', v_row.direccion,
    'telefono', v_row.telefono,
    'logo_path', v_row.logo_path,
    'nit', v_row.nit,
    'visible_en_directorio', v_row.visible_en_directorio,
    'horario', v_row.horario
  );
end;
$$;

-- 16. clínicas de prueba QA fuera del directorio (aprobado por el usuario al aplicar el delta).
update public.clinicas set visible_en_directorio = false where nombre like 'QA %' and visible_en_directorio;

-- 17. Grants de la parte B (solo authenticated; nada para anon).
revoke all on function public.vincular_cliente(text) from public, anon;
grant execute on function public.vincular_cliente(text) to authenticated;
revoke all on function public.mis_mascotas() from public, anon;
grant execute on function public.mis_mascotas() to authenticated;
revoke all on function public.carne_de_mascota(uuid) from public, anon;
grant execute on function public.carne_de_mascota(uuid) to authenticated;
revoke all on function public.solicitar_cita(uuid, date, text, text) from public, anon;
grant execute on function public.solicitar_cita(uuid, date, text, text) to authenticated;
revoke all on function public.retirar_miembro(uuid, uuid) from public, anon;
grant execute on function public.retirar_miembro(uuid, uuid) to authenticated;
revoke all on function public.actualizar_clinica(text, text, text, text, text, text, boolean, text) from public, anon;
grant execute on function public.actualizar_clinica(text, text, text, text, text, text, boolean, text) to authenticated;

notify pgrst, 'reload schema';
