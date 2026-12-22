-- 09-23 delta (brechas Fase 9): WR-02..WR-06. Idempotente; pegar en SQL Editor -> New query.
-- Objetos: vinculacion_intentos_fallos_idx, citas.rechazada_at, vincular_cliente, citas_validar_update, mis_mascotas y solicitar_cita (sin cambios de firma).

create index if not exists vinculacion_intentos_fallos_idx
  on public.vinculacion_intentos (created_at) where not exito;

alter table public.citas add column if not exists rechazada_at timestamptz;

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

  -- Bloqueado: no se registra el intento (WR-06), así el bloqueo no se alarga con cada toque.
  if v_fallos >= 5 then
    return jsonb_build_object('ok', false, 'motivo', 'bloqueado', 'intentos_restantes', 0);
  end if;

  -- Límite global de fallos de todos los perfiles (WR-05); tampoco se registra.
  if (select count(*) from public.vinculacion_intentos
       where not exito and created_at > now() - interval '1 hour') >= 20 then
    return jsonb_build_object('ok', false, 'motivo', 'saturado', 'intentos_restantes', 0);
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

  if new.rechazada_at is distinct from old.rechazada_at then
    raise exception 'La fecha de rechazo la registra el sistema.'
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

  -- WR-02: el rechazo queda registrado explícitamente; reabrir lo limpia.
  if old.estado = 'solicitada' and new.estado = 'cancelada' then
    new.rechazada_at := now();
  elsif old.estado = 'cancelada' and new.estado is distinct from 'cancelada' then
    new.rechazada_at := null;
  end if;

  return new;
end;
$$;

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
              'rechazada', (t.estado = 'cancelada' and t.rechazada_at is not null),
              'es_solicitud', t.solicitada_por is not null,
              'mascotas', coalesce((
                select jsonb_agg(m.nombre order by m.nombre)
                from public.cita_mascotas cm
                join public.mascotas m on m.id = cm.mascota_id and m.clinica_id = cm.clinica_id
                where cm.cita_id = t.id
              ), '[]'::jsonb)
            )
            order by (t.estado = 'cancelada'), t.fecha_hora, t.id
          )
          from (
            select ci.id, ci.fecha_hora, ci.estado, ci.franja_preferida, ci.motivo, ci.motivo_rechazo, ci.solicitada_por,
                   ci.rechazada_at
            from public.citas ci
            join public.clientes cl on cl.id = ci.cliente_id and cl.clinica_id = ci.clinica_id
            where cl.perfiles_id = v_uid
              and ci.clinica_id = c.id
              and (
                (ci.estado = 'solicitada' and ci.fecha_hora >= v_ini_hoy)
                or (ci.estado in ('pendiente', 'confirmada') and ci.fecha_hora >= now())
                or (ci.estado = 'cancelada' and ci.rechazada_at >= now() - interval '7 days')
                or (ci.estado = 'cancelada' and ci.solicitada_por is not null and ci.rechazada_at is null
                    and ci.fecha_hora >= now() and ci.updated_at >= now() - interval '7 days')
              )
            order by (ci.estado = 'cancelada'), ci.fecha_hora, ci.id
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
  if not public._clinica_en_directorio(v_mascota.clinica_id) then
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

revoke all on function public.vincular_cliente(text) from public, anon;
grant execute on function public.vincular_cliente(text) to authenticated;
revoke all on function public.mis_mascotas() from public, anon;
grant execute on function public.mis_mascotas() to authenticated;
revoke all on function public.solicitar_cita(uuid, date, text, text) from public, anon;
grant execute on function public.solicitar_cita(uuid, date, text, text) to authenticated;

notify pgrst, 'reload schema';
