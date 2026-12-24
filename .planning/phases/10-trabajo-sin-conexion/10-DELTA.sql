-- Pegar completo en el SQL Editor. Transaccional: si algo falla no queda nada aplicado. Se puede repetir.
begin;

-- =====================================================================================================================
-- ===== Fase 10: Trabajo sin conexión (delta idempotente) =====
-- =====================================================================================================================
-- La app guarda en el celular lo que el veterinario registra sin señal y lo sube después. Cada alta lleva el id que
-- generó el celular: si la respuesta se perdió y la app reintenta, el servidor devuelve la fila ya guardada.
--  * Sin los parámetros nuevos todo sigue igual: la app instalada hoy no los envía.
--  * Es reintento solo si la fila la creó quien llama, en su clínica y para la misma mascota o dueño. Si el id existe y
--    no cumple eso, 23505 con un mensaje genérico, sin datos de la fila.
--  * El candado por id hace esperar a la segunda llamada simultánea: cuando pasa, ya ve la fila de la primera. Por eso
--    la clave primaria solo puede chocar con una fila que el llamador no puede ver.
--  * p_fecha es la hora real de la visita: hasta 10 minutos en el futuro y 30 días atrás (23514). created_at conserva
--    la hora de subida. registrar_dosis ya recibía p_fecha_aplicacion.
-- Se elimina la firma anterior: con dos versiones, PostgREST no sabría cuál llamar.

-- Autor del alta: consultas y dosis ya lo tenían (veterinario_id). Null en las filas anteriores a esta fase. Sin FK a
-- propósito: con cascada o set null, borrar una cuenta escribiría aquí y guard_solo_lectura lo rechazaría (LP004).
alter table public.clientes add column if not exists creado_por uuid;
alter table public.mascotas add column if not exists creado_por uuid;

drop function if exists public.registrar_consulta(
  uuid, text, text, text, text, numeric, numeric, integer, integer, text, uuid
);
create or replace function public.registrar_consulta(
  p_mascota_id uuid,
  p_diagnostico text,
  p_tratamiento text,
  p_anamnesis text default null,
  p_evolucion text default null,
  p_peso_kg numeric default null,
  p_temperatura_c numeric default null,
  p_frecuencia_cardiaca integer default null,
  p_frecuencia_respiratoria integer default null,
  p_mucosas text default null,
  p_cita_id uuid default null,
  p_id uuid default null,
  p_fecha timestamptz default null
)
returns uuid
language plpgsql
security invoker
set search_path = public
as $$
declare
  v_clinica_id uuid := public.mi_clinica_id();
  v_consulta_id uuid;
  v_fecha timestamptz := coalesce(p_fecha, now());
  v_restriccion text;
begin
  if not public.es_veterinario() or v_clinica_id is null then
    raise exception 'Solo un veterinario con clínica asignada puede registrar consultas.'
      using errcode = 'insufficient_privilege';
  end if;

  -- Reintento: va antes de toda validación que pudo cambiar desde que se guardó.
  if p_id is not null then
    perform pg_advisory_xact_lock(hashtextextended('alta:' || p_id::text, 0));
    select co.id into v_consulta_id from public.consultas co
     where co.id = p_id and co.mascota_id = p_mascota_id and co.veterinario_id = auth.uid();
    if found then
      return v_consulta_id;
    end if;
    if exists (select 1 from public.consultas co where co.id = p_id) then
      raise exception 'Este registro ya existe y no se puede volver a guardar.' using errcode = 'unique_violation';
    end if;
  end if;

  if p_fecha > now() + interval '10 minutes' then
    raise exception 'La fecha de la consulta no puede ser futura.' using errcode = 'check_violation';
  end if;
  if p_fecha < now() - interval '30 days' then
    raise exception 'La fecha de la consulta no puede tener más de 30 días.' using errcode = 'check_violation';
  end if;

  if not exists (
    select 1 from public.mascotas m where m.id = p_mascota_id and m.clinica_id = v_clinica_id
  ) then
    raise exception 'La mascota no existe en tu clínica.' using errcode = 'foreign_key_violation';
  end if;

  if p_cita_id is not null and not exists (
    select 1
    from public.cita_mascotas cm
    join public.citas c on c.id = cm.cita_id
    where cm.cita_id = p_cita_id
      and cm.mascota_id = p_mascota_id
      and c.clinica_id = v_clinica_id
  ) then
    raise exception 'La mascota no pertenece a esta cita.' using errcode = 'foreign_key_violation';
  end if;

  -- ME-04: solo citas pendientes, confirmadas o completadas admiten consultas.
  if p_cita_id is not null and exists (
    select 1 from public.citas c
    where c.id = p_cita_id
      and c.estado not in ('pendiente', 'confirmada', 'completada')
  ) then
    raise exception 'Esta cita no admite consultas (está cancelada, no asistió o es solo una solicitud).'
      using errcode = 'check_violation';
  end if;

  begin
    insert into public.consultas (
      id, fecha, mascota_id, veterinario_id, anamnesis, peso_kg, temperatura_c,
      frecuencia_cardiaca, frecuencia_respiratoria, mucosas, diagnostico, tratamiento,
      evolucion, cita_id
    ) values (
      coalesce(p_id, gen_random_uuid()), v_fecha, p_mascota_id, auth.uid(), nullif(trim(p_anamnesis), ''), p_peso_kg, p_temperatura_c,
      p_frecuencia_cardiaca, p_frecuencia_respiratoria, nullif(trim(p_mucosas), ''),
      trim(p_diagnostico), trim(p_tratamiento), nullif(trim(p_evolucion), ''), p_cita_id
    ) returning id into v_consulta_id;
  exception when unique_violation then
    get stacked diagnostics v_restriccion = constraint_name;
    if v_restriccion is distinct from 'consultas_pkey' then
      raise;
    end if;
    raise exception 'Este registro ya existe y no se puede volver a guardar.' using errcode = 'unique_violation';
  end;

  if p_peso_kg is not null then
    insert into public.mascota_pesos (mascota_id, peso_kg, registrado_en) values (p_mascota_id, p_peso_kg, v_fecha);
  end if;

  return v_consulta_id;
end;
$$;

revoke all on function public.registrar_consulta(
  uuid, text, text, text, text, numeric, numeric, integer, integer, text, uuid, uuid, timestamptz
) from public, anon;
grant execute on function public.registrar_consulta(
  uuid, text, text, text, text, numeric, numeric, integer, integer, text, uuid, uuid, timestamptz
) to authenticated;

drop function if exists public.registrar_dosis(
  uuid, text, text, date, int, boolean, boolean, boolean, boolean, text, text, text, text, uuid, boolean
);
create or replace function public.registrar_dosis(
  p_mascota_id uuid,
  p_codigo_protocolo text,
  p_biologico_nombre text,
  p_fecha_aplicacion date,
  p_duracion_elegida_dias int default null,
  p_sin_refuerzo boolean default false,
  p_es_refuerzo boolean default false,
  p_inicia_serie boolean default false,
  p_externa boolean default false,
  p_clinica_externa text default null,
  p_producto text default null,
  p_lote text default null,
  p_observaciones text default null,
  p_cita_id uuid default null,
  p_guardar_en_catalogo boolean default false,
  p_id uuid default null
)
returns uuid
language plpgsql security definer set search_path = public
as $$
declare
  v_clinica uuid := public.mi_clinica_id();
  v_hoy date := public._hoy_bogota();
  v_mascota public.mascotas;
  v_proto public.protocolos_vacunacion;
  v_codigo text := trim(coalesce(p_codigo_protocolo, ''));
  v_nombre text;
  v_tipo text;
  v_opciones int[];
  v_slug text;
  v_id uuid;
  v_restriccion text;
begin
  if not public.es_veterinario() or v_clinica is null then
    raise exception 'Solo un veterinario puede registrar dosis.' using errcode = 'insufficient_privilege';
  end if;

  -- Reintento: va antes de toda validación que pudo cambiar desde que se guardó. Es security definer, así que
  -- clínica y autor se comparan aquí. Una dosis anulada después sigue siendo la misma dosis.
  if p_id is not null then
    perform pg_advisory_xact_lock(hashtextextended('alta:' || p_id::text, 0));
    select da.id into v_id from public.dosis_aplicadas da
     where da.id = p_id and da.clinica_id = v_clinica and da.mascota_id = p_mascota_id and da.veterinario_id = auth.uid();
    if found then
      return v_id;
    end if;
    if exists (select 1 from public.dosis_aplicadas da where da.id = p_id) then
      raise exception 'Este registro ya existe y no se puede volver a guardar.' using errcode = 'unique_violation';
    end if;
  end if;

  select * into v_mascota from public.mascotas
  where id = p_mascota_id and clinica_id = v_clinica;
  if not found then
    raise exception 'La mascota no pertenece a tu clínica.' using errcode = 'insufficient_privilege';
  end if;

  if p_fecha_aplicacion is null or p_fecha_aplicacion > v_hoy then
    raise exception 'La fecha de aplicación no puede ser futura.' using errcode = 'check_violation';
  end if;
  if v_mascota.fecha_nacimiento is not null and p_fecha_aplicacion < v_mascota.fecha_nacimiento then
    raise exception 'La fecha de aplicación es anterior al nacimiento de la mascota.' using errcode = 'check_violation';
  end if;

  if v_codigo = '' or char_length(v_codigo) > 64 then
    raise exception 'Código de protocolo inválido.' using errcode = 'check_violation';
  end if;

  if v_codigo like 'otro:%' then
    v_nombre := nullif(trim(coalesce(p_biologico_nombre, '')), '');
    if v_nombre is null or char_length(v_nombre) > 80 then
      raise exception 'El nombre del biológico es obligatorio (máx. 80 caracteres).' using errcode = 'check_violation';
    end if;
    v_tipo := 'vacuna';
    v_opciones := array[21, 30, 90, 180, 365];
  else
    select * into v_proto from public.protocolos_vacunacion pv
    where pv.codigo = v_codigo
      and (pv.clinica_id = v_clinica or pv.clinica_id is null)
      and pv.activo
    order by (pv.clinica_id is null)
    limit 1;
    if not found then
      raise exception 'El protocolo no existe en el catálogo.' using errcode = 'foreign_key_violation';
    end if;
    v_nombre := v_proto.nombre;
    v_tipo := v_proto.tipo;
    v_opciones := v_proto.opciones_duracion_dias;
  end if;

  if p_duracion_elegida_dias is not null and not (p_duracion_elegida_dias = any (v_opciones)) then
    raise exception 'Duración no permitida para este protocolo.' using errcode = 'check_violation';
  end if;

  -- D-04/D-24: guardar un "Otro" como protocolo propio exige ser admin de la clínica.
  if p_guardar_en_catalogo and v_codigo like 'otro:%' then
    if not public.es_admin_clinica() then
      raise exception 'Solo el administrador de la clínica puede guardar protocolos en el catálogo.' using errcode = 'insufficient_privilege';
    end if;
    v_slug := trim(both '-' from regexp_replace(lower(v_nombre), '[^a-z0-9]+', '-', 'g'));
    if v_slug = '' then
      raise exception 'El nombre debe tener letras o números.' using errcode = 'check_violation';
    end if;
    v_codigo := 'custom:' || left(v_slug, 50);
    insert into public.protocolos_vacunacion
      (clinica_id, codigo, nombre, tipo, especies, dosis_serie, intervalo_refuerzo_dias)
    values
      (v_clinica, v_codigo, v_nombre, 'vacuna', array[v_mascota.especie], 1,
       case when p_sin_refuerzo then null else p_duracion_elegida_dias end)
    on conflict do nothing;
  end if;

  -- D-22: la cita debe ser de la clínica y cubrir a esta mascota.
  if p_cita_id is not null and not exists (
    select 1
    from public.citas c
    join public.cita_mascotas cm on cm.cita_id = c.id and cm.clinica_id = c.clinica_id
    where c.id = p_cita_id and c.clinica_id = v_clinica and cm.mascota_id = p_mascota_id
  ) then
    raise exception 'La cita no corresponde a esta mascota.' using errcode = 'foreign_key_violation';
  end if;

  begin
    insert into public.dosis_aplicadas (
      id, mascota_id, clinica_id, veterinario_id, cita_id, codigo_protocolo, biologico_nombre, tipo,
      fecha_aplicacion, duracion_elegida_dias, sin_refuerzo, es_refuerzo, inicia_serie, externa,
      clinica_externa, producto, lote, observaciones
    ) values (
      coalesce(p_id, gen_random_uuid()), p_mascota_id, v_clinica, auth.uid(), p_cita_id, v_codigo, v_nombre, v_tipo,
      p_fecha_aplicacion, p_duracion_elegida_dias, coalesce(p_sin_refuerzo, false),
      coalesce(p_es_refuerzo, false), coalesce(p_inicia_serie, false), coalesce(p_externa, false),
      nullif(trim(coalesce(p_clinica_externa, '')), ''), nullif(trim(coalesce(p_producto, '')), ''),
      nullif(trim(coalesce(p_lote, '')), ''), nullif(trim(coalesce(p_observaciones, '')), '')
    )
    returning id into v_id;
  exception when unique_violation then
    get stacked diagnostics v_restriccion = constraint_name;
    if v_restriccion is distinct from 'dosis_aplicadas_pkey' then
      raise;
    end if;
    raise exception 'Este registro ya existe y no se puede volver a guardar.' using errcode = 'unique_violation';
  end;

  -- No se toca vacuna_alertas: la nueva última dosis no tiene fila de gestión, así que un
  -- descartar/posponer previo deja de aplicar solo.
  return v_id;
end;
$$;

revoke all on function public.registrar_dosis(
  uuid, text, text, date, int, boolean, boolean, boolean, boolean, text, text, text, text, uuid, boolean, uuid
) from public, anon;
grant execute on function public.registrar_dosis(
  uuid, text, text, date, int, boolean, boolean, boolean, boolean, text, text, text, text, uuid, boolean, uuid
) to authenticated;

drop function if exists public.registrar_mascota(
  uuid, text, text, text, date, numeric
);
create or replace function public.registrar_mascota(
  mascota_dueno_id uuid,
  mascota_nombre text,
  mascota_especie text,
  mascota_raza text default '',
  mascota_fecha_nacimiento date default null,
  mascota_peso_kg numeric default null,
  p_id uuid default null
)
returns uuid
language plpgsql
security invoker
set search_path = public
as $$
declare
  v_clinica_id uuid := public.mi_clinica_id();
  v_mascota_id uuid;
  v_restriccion text;
begin
  if not public.es_veterinario() or v_clinica_id is null then
    raise exception 'Solo un veterinario con clínica asignada puede registrar mascotas.' using errcode = 'insufficient_privilege';
  end if;

  -- Reintento: responde igual aunque el plan ya no tenga cupo.
  if p_id is not null then
    perform pg_advisory_xact_lock(hashtextextended('alta:' || p_id::text, 0));
    select ma.id into v_mascota_id from public.mascotas ma
     where ma.id = p_id and ma.dueno_id = mascota_dueno_id and ma.creado_por = auth.uid();
    if found then
      return v_mascota_id;
    end if;
    if exists (select 1 from public.mascotas ma where ma.id = p_id) then
      raise exception 'Este registro ya existe y no se puede volver a guardar.' using errcode = 'unique_violation';
    end if;
  end if;

  begin
    insert into public.mascotas (id, creado_por, dueno_id, clinica_id, nombre, especie, raza, fecha_nacimiento)
    values (coalesce(p_id, gen_random_uuid()), auth.uid(), mascota_dueno_id, v_clinica_id, trim(mascota_nombre), mascota_especie,
            coalesce(trim(mascota_raza), ''), mascota_fecha_nacimiento)
    returning id into v_mascota_id;
  exception when unique_violation then
    get stacked diagnostics v_restriccion = constraint_name;
    if v_restriccion is distinct from 'mascotas_pkey' then
      raise;
    end if;
    raise exception 'Este registro ya existe y no se puede volver a guardar.' using errcode = 'unique_violation';
  end;

  if mascota_peso_kg is not null then
    insert into public.mascota_pesos (mascota_id, peso_kg) values (v_mascota_id, mascota_peso_kg);
  end if;

  return v_mascota_id;
end;
$$;

revoke all on function public.registrar_mascota(
  uuid, text, text, text, date, numeric, uuid
) from public, anon;
grant execute on function public.registrar_mascota(
  uuid, text, text, text, date, numeric, uuid
) to authenticated;

drop function if exists public.registrar_cliente_con_mascota(
  text, text, text, text, text, date, numeric
);
create or replace function public.registrar_cliente_con_mascota(
  cliente_nombre text,
  cliente_telefono text,
  mascota_nombre text,
  mascota_especie text,
  mascota_raza text default '',
  mascota_fecha_nacimiento date default null,
  mascota_peso_kg numeric default null,
  p_cliente_id uuid default null,
  p_mascota_id uuid default null
)
returns table (cliente_id uuid, mascota_id uuid)
language plpgsql
security invoker
set search_path = public
as $$
declare
  v_clinica_id uuid := public.mi_clinica_id();
  v_cliente_id uuid;
  v_mascota_id uuid;
  v_restriccion text;
begin
  if not public.es_veterinario() or v_clinica_id is null then
    raise exception 'Solo un veterinario con clínica asignada puede registrar clientes.' using errcode = 'insufficient_privilege';
  end if;

  -- Con uno solo no se podría reconocer el reintento de los dos.
  if (p_cliente_id is null) <> (p_mascota_id is null) then
    raise exception 'Envía los identificadores del cliente y de la mascota, o ninguno.' using errcode = 'invalid_parameter_value';
  end if;

  -- Reintento: responde igual aunque el plan ya no tenga cupo.
  if p_cliente_id is not null then
    perform pg_advisory_xact_lock(hashtextextended('alta:' || p_cliente_id::text, 0));
    select cl.id, ma.id into v_cliente_id, v_mascota_id
      from public.clientes cl
      join public.mascotas ma on ma.dueno_id = cl.id and ma.id = p_mascota_id and ma.creado_por = auth.uid()
     where cl.id = p_cliente_id and cl.creado_por = auth.uid();
    if found then
      return query select v_cliente_id, v_mascota_id;
      return;
    end if;
    if exists (select 1 from public.clientes cl where cl.id = p_cliente_id)
       or exists (select 1 from public.mascotas ma where ma.id = p_mascota_id) then
      raise exception 'Este registro ya existe y no se puede volver a guardar.' using errcode = 'unique_violation';
    end if;
  end if;

  begin
    insert into public.clientes (id, creado_por, clinica_id, nombre, telefono)
    values (coalesce(p_cliente_id, gen_random_uuid()), auth.uid(), v_clinica_id, trim(cliente_nombre), trim(cliente_telefono))
    returning id into v_cliente_id;

    insert into public.mascotas (id, creado_por, dueno_id, clinica_id, nombre, especie, raza, fecha_nacimiento)
    values (coalesce(p_mascota_id, gen_random_uuid()), auth.uid(), v_cliente_id, v_clinica_id, trim(mascota_nombre), mascota_especie,
            coalesce(trim(mascota_raza), ''), mascota_fecha_nacimiento)
    returning id into v_mascota_id;
  exception when unique_violation then
    get stacked diagnostics v_restriccion = constraint_name;
    if v_restriccion is null or v_restriccion not in ('clientes_pkey', 'mascotas_pkey') then
      raise;
    end if;
    raise exception 'Este registro ya existe y no se puede volver a guardar.' using errcode = 'unique_violation';
  end;

  if mascota_peso_kg is not null then
    insert into public.mascota_pesos (mascota_id, peso_kg) values (v_mascota_id, mascota_peso_kg);
  end if;

  return query select v_cliente_id, v_mascota_id;
end;
$$;

revoke all on function public.registrar_cliente_con_mascota(
  text, text, text, text, text, date, numeric, uuid, uuid
) from public, anon;
grant execute on function public.registrar_cliente_con_mascota(
  text, text, text, text, text, date, numeric, uuid, uuid
) to authenticated;

notify pgrst, 'reload schema';

commit;
