-- Pegar completo en el SQL Editor. Transaccional: si algo falla no queda nada aplicado. Se puede repetir.
begin;

-- =====================================================================================================================
-- ===== Fase 11: Mejoras de valor (delta idempotente) =====
-- =====================================================================================================================
-- 1. Mascota fallecida. La historia y las dosis se conservan; se apagan los avisos de vacunas y no entran citas nuevas.
alter table public.mascotas add column if not exists fallecida_en date;

create or replace function public.mascotas_validar_fallecida()
returns trigger
language plpgsql
set search_path = public
as $$
begin
  if new.fallecida_en > public._hoy_bogota() or new.fallecida_en < new.fecha_nacimiento then
    raise exception 'La fecha de fallecimiento no es válida.' using errcode = 'check_violation';
  end if;
  return new;
end;
$$;
revoke all on function public.mascotas_validar_fallecida() from public, anon, authenticated;
drop trigger if exists mascotas_validar_fallecida on public.mascotas;
create trigger mascotas_validar_fallecida before insert or update of fallecida_en on public.mascotas
for each row when (new.fallecida_en is not null) execute function public.mascotas_validar_fallecida();

-- Una mascota que ya estaba en la cita no bloquea su edición: actualizar_cita la vuelve a insertar con on conflict.
create or replace function public.cita_mascotas_validar_viva()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  if exists (select 1 from public.mascotas m where m.id = new.mascota_id and m.fallecida_en is not null)
     and not exists (select 1 from public.cita_mascotas cm where cm.cita_id = new.cita_id and cm.mascota_id = new.mascota_id) then
    raise exception 'Esta mascota está marcada como fallecida.' using errcode = 'check_violation';
  end if;
  return new;
end;
$$;
revoke all on function public.cita_mascotas_validar_viva() from public, anon, authenticated;
drop trigger if exists cita_mascotas_validar_viva on public.cita_mascotas;
create trigger cita_mascotas_validar_viva before insert on public.cita_mascotas
for each row execute function public.cita_mascotas_validar_viva();

-- Igual que antes, salvo que una mascota fallecida no tiene próxima dosis: sale de alertas, resúmenes y carnés.
create or replace function public._carne_filas(p_clinica uuid, p_mascota uuid, p_hoy date)
returns table (
  mascota_id uuid, codigo_protocolo text, biologico_nombre text, tipo text,
  ultima_dosis_id uuid, ultima_fecha date, posicion int, dosis_serie int,
  proxima_fecha date, etiqueta_proxima text, estado text, dias_vencida int,
  ventana_dias int, sugerir_reiniciar boolean
)
language sql stable security definer set search_path = public
as $$
  with u as (
    select po.dosis_id, po.mascota_id, po.codigo_protocolo, po.fecha_aplicacion,
           po.posicion, po.dosis_serie,
           d.biologico_nombre, d.tipo, d.sin_refuerzo, d.duracion_elegida_dias,
           m.fecha_nacimiento, m.fallecida_en, pr.intervalo_serie_dias, pr.intervalo_refuerzo_dias,
           pr.intervalos_por_edad
    from public._dosis_posiciones(p_clinica, p_mascota) po
    join public.dosis_aplicadas d on d.id = po.dosis_id
    join public.mascotas m on m.id = d.mascota_id
    left join lateral (
      select pv.intervalo_serie_dias, pv.intervalo_refuerzo_dias, pv.intervalos_por_edad
      from public.protocolos_vacunacion pv
      where pv.codigo = d.codigo_protocolo
        and (pv.clinica_id = p_clinica or pv.clinica_id is null)
      order by (pv.clinica_id is null)
      limit 1
    ) pr on true
    where po.es_ultima
  ),
  iv as (
    select u.*,
      case
        when u.fallecida_en is not null then null
        when u.posicion < u.dosis_serie then u.intervalo_serie_dias
        when u.sin_refuerzo then null
        else coalesce(
          u.duracion_elegida_dias,
          (select (t.b ->> 'intervalo')::int
             from jsonb_array_elements(u.intervalos_por_edad) with ordinality as t(b, ord)
            where case
                    when u.fecha_nacimiento is null
                      then t.ord = jsonb_array_length(u.intervalos_por_edad)
                    else (t.b ->> 'hasta_dias') is null
                         or (u.fecha_aplicacion - u.fecha_nacimiento) <= (t.b ->> 'hasta_dias')::int
                  end
            order by t.ord
            limit 1),
          u.intervalo_refuerzo_dias
        )
      end as intervalo
    from u
  ),
  c as (
    select iv.*,
      case when iv.intervalo is null then null else iv.fecha_aplicacion + iv.intervalo end as prox,
      case
        when iv.tipo like 'desparasitacion%' then 5
        when iv.posicion < iv.dosis_serie then 3
        else 14
      end as ventana
    from iv
  )
  select
    c.mascota_id,
    c.codigo_protocolo,
    c.biologico_nombre,
    c.tipo,
    c.dosis_id,
    c.fecha_aplicacion,
    c.posicion,
    c.dosis_serie,
    c.prox,
    case
      when c.posicion < c.dosis_serie then 'Dosis ' || (c.posicion + 1) || ' de ' || c.dosis_serie
      else 'Refuerzo'
    end,
    case
      when c.prox is null then 'completo'
      when p_hoy > c.prox then 'vencida'
      when p_hoy >= c.prox - c.ventana then 'proxima'
      else 'al_dia'
    end,
    case when c.prox is null then 0 else greatest(p_hoy - c.prox, 0) end,
    c.ventana,
    (c.fallecida_en is null and c.posicion < c.dosis_serie and p_hoy - c.fecha_aplicacion > 42)
  from c
$$;

-- Igual que antes, más fallecida_en.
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
              'fecha_nacimiento', m.fecha_nacimiento,
              'fallecida_en', m.fallecida_en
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

-- 2. Cómo pagar: texto libre de la clínica que sale en la cuenta de cobro pendiente.
alter table public.clinicas add column if not exists como_pagar text;
alter table public.clinicas drop constraint if exists clinicas_como_pagar_longitud;
alter table public.clinicas add constraint clinicas_como_pagar_longitud
  check (como_pagar is null or char_length(como_pagar) <= 300);

-- Se elimina la firma anterior: con dos versiones, PostgREST no sabría cuál llamar. Omitir p_como_pagar lo conserva.
drop function if exists public.actualizar_clinica(text, text, text, text, text, text, boolean, text);
create or replace function public.actualizar_clinica(
  p_nombre text,
  p_ciudad text,
  p_direccion text,
  p_telefono text,
  p_logo_path text,
  p_nit text default '__sin_cambio__',
  p_visible_en_directorio boolean default null,
  p_horario text default '__sin_cambio__',
  p_como_pagar text default '__sin_cambio__'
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
  v_como_pagar_sin_cambio boolean := coalesce(p_como_pagar = '__sin_cambio__', false);
  v_como_pagar text := case when coalesce(p_como_pagar = '__sin_cambio__', false) then null
                            else nullif(btrim(coalesce(p_como_pagar, '')), '') end;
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
         horario = case when v_horario_sin_cambio then clinicas.horario else v_horario end,
         como_pagar = case when v_como_pagar_sin_cambio then clinicas.como_pagar else v_como_pagar end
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
    'como_pagar', v_row.como_pagar,
    'visible_en_directorio', v_row.visible_en_directorio,
    'horario', v_row.horario
  );
end;
$$;

revoke all on function public.actualizar_clinica(text, text, text, text, text, text, boolean, text, text) from public, anon;
grant execute on function public.actualizar_clinica(text, text, text, text, text, text, boolean, text, text) to authenticated;

-- Igual que antes, más como_pagar en los datos de la clínica.
create or replace function public.cobro_para_pdf(p_id uuid)
returns jsonb
language plpgsql
stable
security definer set search_path = public
as $$
#variable_conflict use_column
declare
  v_clinica uuid := public.mi_clinica_id();
  v_c public.cobros%rowtype;
begin
  if not public.es_veterinario() or v_clinica is null then
    raise exception 'Solo un veterinario de una clínica puede ver el documento.' using errcode = 'insufficient_privilege';
  end if;

  select * into v_c from public.cobros c where c.id = p_id and c.clinica_id = v_clinica;
  if not found then
    raise exception 'El documento no existe.' using errcode = 'BC001';
  end if;

  return jsonb_build_object(
    'cobro', (to_jsonb(v_c) - 'clave_idempotencia') || jsonb_build_object(
      'autor_nombre', (select pf.nombre from public.perfiles pf where pf.id = v_c.creado_por),
      'anulada_por_nombre', (select pf.nombre from public.perfiles pf where pf.id = v_c.anulada_por),
      'convertida_en_numero', (select o.numero from public.cobros o where o.id = v_c.convertida_en_id and o.clinica_id = v_clinica),
      'cotizacion_origen_numero', (select o.numero from public.cobros o where o.id = v_c.cotizacion_origen_id and o.clinica_id = v_clinica)
    ),
    'items', coalesce((
      select jsonb_agg(to_jsonb(i) order by i.orden)
        from public.cobro_items i
       where i.cobro_id = v_c.id and i.clinica_id = v_clinica
    ), '[]'::jsonb),
    'clinica', (
      select jsonb_build_object(
        'nombre', k.nombre, 'ciudad', k.ciudad, 'direccion', k.direccion, 'telefono', k.telefono, 'nit', k.nit, 'como_pagar', k.como_pagar,
        'logo_path', case when coalesce((select e.logo_permitido from public._plan_efectivo(k.id) e), false) then k.logo_path end
      )
      from public.clinicas k where k.id = v_clinica
    )
  );
end;
$$;

notify pgrst, 'reload schema';

commit;
