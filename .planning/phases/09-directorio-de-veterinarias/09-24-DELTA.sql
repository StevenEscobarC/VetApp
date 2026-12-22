-- 09-24 delta (brechas Fase 9, revisión post-merge): candado global en vincular_cliente y solicitudes vencidas en mis_mascotas. Idempotente; pegar en SQL Editor -> New query.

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

  -- Serializa el conteo global: sin este candado, cuentas distintas en paralelo leen el mismo conteo y pasan de 20.
  perform pg_advisory_xact_lock(hashtextextended('vincular:global', 0));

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

revoke all on function public.vincular_cliente(text) from public, anon;
grant execute on function public.vincular_cliente(text) to authenticated;
revoke all on function public.mis_mascotas() from public, anon;
grant execute on function public.mis_mascotas() to authenticated;

notify pgrst, 'reload schema';
