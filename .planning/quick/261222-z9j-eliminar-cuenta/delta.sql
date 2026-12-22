-- =====================================================================================================================
-- Eliminar la cuenta desde la app (quick 261222-z9j)
-- =====================================================================================================================
-- Regla: la historia clínica es de la clínica y no se borra con la cuenta de quien la
-- escribió (las FK restrict de citas, consultas, dosis, inventario y cobros siguen igual). Por eso:
--  * quien no dejó registros (todo dueño, y el veterinario sin autoría) se borra del todo, aquí mismo;
--  * el veterinario con registros queda como autor (nombre y matrícula), sin acceso, y la Edge Function
--    borrar-acceso elimina su correo, contraseña y sesiones con el borrado suave oficial de Supabase Auth;
--  * la clínica que se queda sin veterinarios se congela 30 días y después la purga soporte (SOPORTE.md).
-- Datos de la cuenta que se conservan en ese segundo caso, y ninguno más: nombre, matrícula y la constancia de
-- términos (versión y fecha), porque la constancia respalda los datos que se siguen tratando. Teléfono, reportes y
-- bloqueos de reseñas se borran (y, si alguna vez se retiene a un dueño, sus vínculos y reseñas). En el primer caso no queda nada de la persona, tampoco la constancia (cascada).
-- Códigos: CU001 contraseña reciente, CU002 último admin con equipo, CU003 confirmar cierre, CU004 cuenta cerrada.

-- 1. Marcas de cierre. authenticated no puede escribirlas (perfiles tiene update por columna; clinicas no tiene policy).
alter table public.perfiles add column if not exists cerrada_at timestamptz;
alter table public.clinicas add column if not exists cerrada_at timestamptz;

-- es_cliente es la entrada de todas las funciones y políticas del dueño: una cuenta cerrada deja de ser dueño.
create or replace function public.es_cliente()
returns boolean language sql stable security definer set search_path = public
as $$ select exists (
  select 1 from public.perfiles
  where id = auth.uid() and rol = 'CLIENTE' and cerrada_at is null
) $$;

-- Un veterinario sin acceso puede quedar sin clínica (al purgar la suya). El activo sigue obligado a tener una.
alter table public.perfiles drop constraint if exists veterinario_requiere_clinica;
alter table public.perfiles add constraint veterinario_requiere_clinica
  check (rol = 'CLIENTE' or clinica_id is not null or not activo);

-- Una cuenta cerrada no se reactiva ni se edita desde la app (su token vive hasta 1 hora, y puede volver a entrar
-- mientras borrar-acceso no termine): bloquea crear_mi_clinica, unirse_a_clinica y el update directo del nombre. La
-- acción on delete set null de clinica_id corre como trigger anidado y sí pasa.
-- Y nadie queda activo en una clínica cerrada, sin importar el camino (código, registro o soporte): para reabrirla,
-- soporte limpia primero clinicas.cerrada_at.
create or replace function public.perfiles_proteger_cierre()
returns trigger
language plpgsql
security definer set search_path = public
as $$
begin
  if tg_op = 'UPDATE' then
    if old.cerrada_at is not null and auth.uid() is not null and pg_trigger_depth() = 1 then
      raise exception 'Esta cuenta fue eliminada.' using errcode = 'CU004';
    end if;
  end if;
  if new.activo and new.rol = 'VETERINARIO'
     and exists (select 1 from public.clinicas c where c.id = new.clinica_id and c.cerrada_at is not null) then
    raise exception 'Esa clínica está cerrada.' using errcode = 'P0001';
  end if;
  return new;
end;
$$;
revoke all on function public.perfiles_proteger_cierre() from public, anon, authenticated;
drop trigger if exists perfiles_proteger_cierre on public.perfiles;
create trigger perfiles_proteger_cierre before insert or update on public.perfiles
for each row execute function public.perfiles_proteger_cierre();

-- 2. citas_validar_update: el mismo cuerpo de la Fase 9; solo cambia cómo valida al veterinario destino. Mira la
-- clínica de la cita (inmutable) en vez de la del llamador, porque quien elimina su cuenta ya quedó inactivo cuando
-- sus citas pasan a otro. Para el resto de llamadores el resultado es el mismo.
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
    if not exists (select 1 from public.perfiles p
                    where p.id = new.veterinario_id and p.clinica_id = new.clinica_id
                      and p.rol = 'VETERINARIO' and p.activo) then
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

-- 3. Clínica cerrada: sin veterinarios activos ya quedan negados el directorio, solicitar_cita, las invitaciones y
-- mi_plan. Estas tres funciones no dependían de eso; cada una es la versión vigente más una condición.
--  * vincular_cliente: un código vivo de una clínica cerrada responde 'invalido'.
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
     and not exists (select 1 from public.clinicas c where c.id = clientes.clinica_id and c.cerrada_at is not null)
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

--  * carne_publico: el enlace compartido deja de abrir (el mismo null de un token desconocido). El dueño vinculado
--    conserva el carné dentro de la app (mis_mascotas, carne_de_mascota) hasta la purga.
create or replace function public.carne_publico(p_token text)
returns jsonb
language plpgsql stable security definer set search_path = public
as $$
declare
  v_hoy date := public._hoy_bogota();
  v_enlace public.carne_enlaces;
  v_mascota public.mascotas;
  v_cliente public.clientes;
begin
  if p_token is null or p_token !~ '^[0-9a-f]{64}$' then
    return null;
  end if;

  select * into v_enlace from public.carne_enlaces where token = p_token and activo
    and not exists (select 1 from public.clinicas c where c.id = carne_enlaces.clinica_id and c.cerrada_at is not null);
  if not found then
    return null;
  end if;

  select * into v_mascota from public.mascotas
  where id = v_enlace.mascota_id and clinica_id = v_enlace.clinica_id;
  if not found then
    return null;
  end if;
  select * into v_cliente from public.clientes where id = v_mascota.dueno_id;

  return jsonb_build_object(
    'hoy', v_hoy,
    'mascota', jsonb_build_object(
      'nombre', v_mascota.nombre, 'especie', v_mascota.especie, 'raza', v_mascota.raza,
      'fecha_nacimiento', v_mascota.fecha_nacimiento, 'foto_path', v_mascota.foto_path
    ),
    'propietario', public._nombre_corto(v_cliente.nombre),
    'clinica', (
      select jsonb_build_object(
        'nombre', cl.nombre, 'ciudad', cl.ciudad, 'direccion', cl.direccion, 'telefono', cl.telefono, 'logo_path', case when coalesce((select e.logo_permitido from public._plan_efectivo(cl.id) e), false) then cl.logo_path end
      )
      from public.clinicas cl where cl.id = v_enlace.clinica_id
    ),
    'biologicos', coalesce((
      select jsonb_agg(
        jsonb_build_object(
          'biologico_nombre', f.biologico_nombre,
          'tipo', f.tipo,
          'ultima_fecha', f.ultima_fecha,
          'posicion', f.posicion,
          'dosis_serie', f.dosis_serie,
          'proxima_fecha', f.proxima_fecha,
          'etiqueta_proxima', f.etiqueta_proxima,
          'estado', f.estado
        )
        order by f.biologico_nombre
      )
      from public._carne_filas(v_enlace.clinica_id, v_enlace.mascota_id, v_hoy) f
    ), '[]'::jsonb),
    'dosis', coalesce((
      select jsonb_agg(
        jsonb_build_object(
          'biologico_nombre', d.biologico_nombre,
          'tipo', d.tipo,
          'fecha_aplicacion', d.fecha_aplicacion,
          'etiqueta_dosis', po.etiqueta_dosis,
          'es_ultima', po.es_ultima,
          'producto', d.producto,
          'lote', d.lote,
          'externa', d.externa,
          'clinica_externa', d.clinica_externa,
          'veterinario', case
            when d.externa then null
            else jsonb_build_object('nombre', pf.nombre, 'matricula', pf.matricula)
          end
        )
        order by d.fecha_aplicacion desc, d.created_at desc
      )
      from public.dosis_aplicadas d
      join public._dosis_posiciones(v_enlace.clinica_id, v_enlace.mascota_id) po on po.dosis_id = d.id
      left join public.perfiles pf on pf.id = d.veterinario_id
      where d.mascota_id = v_enlace.mascota_id
        and d.clinica_id = v_enlace.clinica_id
        and not d.anulada
    ), '[]'::jsonb)
  );
end;
$$;

--  * asignar_plan: no se le asigna plan a una clínica cerrada.
create or replace function public.asignar_plan(
  p_clinica uuid,
  p_plan text,
  p_miembros_max int default null,
  p_pagado_hasta date default null,
  p_fundador boolean default null,
  p_beta_hasta date default null
)
returns jsonb
language plpgsql
security definer set search_path = public
as $$
declare
  v_fundador boolean := coalesce(p_fundador, false);
  v_miembros int;
  v_pagado date;
  v_beta date;
  v_activos int;
  v_resultado jsonb;
begin
  if auth.uid() is not null then
    raise exception 'Operación reservada a soporte.' using errcode = '42501';
  end if;

  if p_plan is null or p_plan not in ('gratis', 'pro', 'clinica', 'beta') then
    raise exception 'Plan no válido: usa gratis, pro, clinica o beta.' using errcode = 'check_violation';
  end if;

  if not exists (select 1 from public.clinicas c where c.id = p_clinica) then
    raise exception 'La clínica no existe.' using errcode = 'foreign_key_violation';
  end if;
  if exists (select 1 from public.clinicas c where c.id = p_clinica and c.cerrada_at is not null) then
    raise exception 'La clínica está cerrada.' using errcode = 'check_violation';
  end if;

  if p_plan = 'pro' then
    if p_pagado_hasta is null then
      raise exception 'Pro requiere pagado_hasta.' using errcode = 'check_violation';
    end if;
    v_miembros := 1;
    v_pagado := p_pagado_hasta;
  elsif p_plan = 'clinica' then
    if p_miembros_max is null or p_miembros_max not in (2, 3, 5) then
      raise exception 'El plan Clínica solo admite tramos de 2, 3 o 5 veterinarios.' using errcode = 'check_violation';
    end if;
    if p_pagado_hasta is null then
      raise exception 'Clínica requiere pagado_hasta.' using errcode = 'check_violation';
    end if;
    v_miembros := p_miembros_max;
    v_pagado := p_pagado_hasta;
  elsif p_plan = 'beta' then
    v_miembros := 5;
    v_beta := p_beta_hasta;
  else
    v_miembros := coalesce(p_miembros_max, 1);
  end if;

  insert into public.clinica_planes as cp (clinica_id, plan, miembros_max, fundador, pagado_hasta, beta_hasta, updated_at)
  values (p_clinica, p_plan, v_miembros, v_fundador, v_pagado, v_beta, now())
  on conflict (clinica_id) do update
    set plan = excluded.plan,
        miembros_max = excluded.miembros_max,
        fundador = coalesce(p_fundador, cp.fundador),
        pagado_hasta = excluded.pagado_hasta,
        beta_hasta = excluded.beta_hasta,
        updated_at = now();

  select to_jsonb(e) into v_resultado from public._plan_efectivo(p_clinica) e;

  -- Pitfall 10: avisar si el nuevo plan deja a la clínica con más veterinarios activos que cupos.
  select count(*) into v_activos
    from public.perfiles p
   where p.clinica_id = p_clinica and p.rol = 'VETERINARIO' and p.activo;
  if v_activos > coalesce((v_resultado->>'miembros_max')::int, 999) then
    raise notice 'La clínica tiene % veterinarios activos y el plan resultante solo incluye %.',
      v_activos, v_resultado->>'miembros_max';
  end if;

  return v_resultado;
end;
$$;

-- 4. En qué caso está una cuenta. Interna: la usan el resumen y el borrado, así los dos dicen lo mismo.
create or replace function public._caso_cierre(p_uid uuid)
returns text
language sql stable security definer set search_path = public
as $$
  select case
    when p.cerrada_at is not null then 'cerrada'
    when p.rol = 'CLIENTE' then 'dueno'
    when not p.activo then 'retirado'
    when not exists (select 1 from public.perfiles o where o.clinica_id = p.clinica_id and o.id <> p.id
                       and o.rol = 'VETERINARIO' and o.activo) then 'cierra_clinica'
    when p.rol_clinica = 'admin'
     and not exists (select 1 from public.perfiles o where o.clinica_id = p.clinica_id and o.id <> p.id
                       and o.rol = 'VETERINARIO' and o.activo and o.rol_clinica = 'admin') then 'admin_unico'
    else 'colega'
  end
  from public.perfiles p where p.id = p_uid
$$;
revoke all on function public._caso_cierre(uuid) from public, anon, authenticated;

-- 5. Resumen para la pantalla de confirmación: solo conteos del propio llamador o de su clínica.
create or replace function public.mi_cuenta_resumen()
returns jsonb
language plpgsql stable security definer set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_caso text := public._caso_cierre(auth.uid());
  v_clinica uuid := public.mi_clinica_id();
begin
  if v_uid is null or v_caso is null then
    raise exception 'No hay una cuenta activa.' using errcode = 'insufficient_privilege';
  end if;
  return jsonb_build_object(
    'caso', v_caso,
    'dias_conservacion', 30,
    'clinica', (select c.nombre from public.clinicas c where c.id = v_clinica),
    'pacientes', (select count(*)::int from public.mascotas m where m.clinica_id = v_clinica),
    'colegas', (select count(*)::int from public.perfiles p
                 where p.clinica_id = v_clinica and p.rol = 'VETERINARIO' and p.activo and p.id <> v_uid),
    'mis_citas_futuras', (select count(*)::int from public.citas ci
                           where ci.clinica_id = v_clinica and ci.veterinario_id = v_uid and ci.fecha_hora >= now()
                             and ci.estado in ('solicitada', 'pendiente', 'confirmada')),
    'resenas', (select count(*)::int from public.resenas r where r.autor_id = v_uid),
    'veterinarias_vinculadas', (select count(distinct cl.clinica_id)::int from public.clientes cl where cl.perfiles_id = v_uid)
  );
end;
$$;
revoke all on function public.mi_cuenta_resumen() from public, anon;
grant execute on function public.mi_cuenta_resumen() to authenticated;

-- 6. Eliminar la cuenta del llamador. Nunca recibe un id: solo actúa sobre auth.uid(). Una sola transacción.
create or replace function public.eliminar_mi_cuenta(p_cerrar_clinica boolean default false)
returns jsonb
language plpgsql
volatile
security definer set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_amr jsonb := auth.jwt()->'amr';
  v_clave timestamptz;
  v_perfil public.perfiles;
  v_caso text;
  v_dest uuid;
  v_clinica_cerrada boolean := false;
  v_resultado text;
begin
  if v_uid is null then
    raise exception 'No hay una sesión activa.' using errcode = 'insufficient_privilege';
  end if;

  -- Contraseña escrita hace menos de 10 minutos. El token firmado trae en amr el método y la hora real del ingreso:
  -- refrescarlo no cambia esa hora, y el código de recuperación entra como 'otp', que no cuenta. Un teléfono
  -- desbloqueado no basta para borrar una clínica.
  select to_timestamp(max((a->>'timestamp')::bigint)) into v_clave
    from jsonb_array_elements(case when jsonb_typeof(v_amr) = 'array' then v_amr else '[]'::jsonb end) a
   where a->>'method' = 'password';
  if v_clave is null or v_clave < now() - interval '10 minutes' then
    raise exception 'Escribe de nuevo tu contraseña para eliminar la cuenta.' using errcode = 'CU001';
  end if;

  select * into v_perfil from public.perfiles where id = v_uid for update;
  if not found then
    raise exception 'No hay una cuenta activa.' using errcode = 'insufficient_privilege';
  end if;

  if v_perfil.rol = 'VETERINARIO' and v_perfil.activo then
    -- Los códigos vivos se bloquean antes de contar colegas: quien esté entrando con uno termina primero y se
    -- cuenta, o espera y encuentra el código revocado. Después, el mismo orden de retirar_miembro.
    perform 1 from public.clinica_invitaciones
     where clinica_id = v_perfil.clinica_id and usada_por is null and not revocada
     order by id for update;
    perform 1 from public.perfiles
     where clinica_id = v_perfil.clinica_id and rol = 'VETERINARIO' and activo
     order by id for update;
  end if;
  v_caso := public._caso_cierre(v_uid);

  if v_caso = 'cerrada' then
    return jsonb_build_object('resultado', 'pendiente', 'clinica_cerrada', false);
  elsif v_caso = 'admin_unico' then
    raise exception 'Antes de eliminar tu cuenta, nombra a otro administrador en Equipo.' using errcode = 'CU002';
  elsif v_caso = 'cierra_clinica' and not coalesce(p_cerrar_clinica, false) then
    raise exception 'Eres el único veterinario: eliminar tu cuenta cierra la clínica.' using errcode = 'CU003';
  end if;

  if v_caso = 'dueno' then
    -- El dueño ya no podrá ver la respuesta: sus solicitudes abiertas se cierran. Las citas aceptadas siguen.
    update public.citas
       set estado = 'cancelada', motivo_rechazo = 'El dueño eliminó su cuenta.'
     where solicitada_por = v_uid and estado = 'solicitada';
  else
    if v_caso = 'colega' then
      select p.id into v_dest from public.perfiles p
       where p.clinica_id = v_perfil.clinica_id and p.rol = 'VETERINARIO' and p.activo and p.id <> v_uid
       order by (p.rol_clinica = 'admin') desc, p.created_at, p.id
       limit 1;
    end if;

    -- Un código generado por quien se va sería una puerta de regreso.
    update public.clinica_invitaciones set revocada = true
     where clinica_id = v_perfil.clinica_id and usada_por is null and not revocada
       and (creada_por = v_uid or v_caso = 'cierra_clinica');

    -- Primero queda sin acceso: así el modo solo lectura (LP004) no le impide irse.
    update public.perfiles set activo = false, telefono = '', cerrada_at = now() where id = v_uid;
    delete from public.resena_reportes where reportante_id = v_uid;
    delete from public.resena_bloqueos where usuario_id = v_uid;

    if v_caso = 'colega' then
      update public.citas set veterinario_id = v_dest
       where clinica_id = v_perfil.clinica_id and veterinario_id = v_uid
         and estado in ('solicitada', 'pendiente', 'confirmada') and fecha_hora >= now();
    elsif v_caso = 'cierra_clinica' then
      v_clinica_cerrada := true;
      if not exists (select 1 from public.clientes where clinica_id = v_perfil.clinica_id)
         and not exists (select 1 from public.productos where clinica_id = v_perfil.clinica_id)
         and not exists (select 1 from public.cobros where clinica_id = v_perfil.clinica_id)
         and not exists (select 1 from public.perfiles where clinica_id = v_perfil.clinica_id and id <> v_uid)
         and not exists (select 1 from storage.objects
                          where bucket_id in ('mascota-fotos', 'clinica-logos')
                            and (storage.foldername(name))[1] = v_perfil.clinica_id::text) then
        -- Clínica vacía: sin clientes, equipo, inventario, cobros ni archivos no hay nada que conservar.
        delete from public.clinicas where id = v_perfil.clinica_id;
      else
        update public.clinicas set cerrada_at = now(), visible_en_directorio = false where id = v_perfil.clinica_id;
        update public.clientes set codigo_vinculacion = null, codigo_expira_en = null
         where clinica_id = v_perfil.clinica_id and codigo_vinculacion is not null;
        update public.citas
           set estado = 'cancelada',
               motivo_rechazo = case when estado = 'solicitada' then 'La veterinaria cerró su cuenta.' else motivo_rechazo end
         where clinica_id = v_perfil.clinica_id and estado in ('solicitada', 'pendiente', 'confirmada')
           and (fecha_hora >= now() or estado = 'solicitada');
      end if;
    end if;
  end if;

  -- Borrado completo si nada lo retiene. Las FK restrict deciden (también las de tablas futuras): si es autor de
  -- algún registro, el perfil se conserva y falta quitar el acceso con la Edge Function. Desde Postgres 18 el
  -- código de RESTRICT es restrict_violation.
  begin
    delete from auth.users where id = v_uid;
    v_resultado := 'eliminada';
  exception when foreign_key_violation or restrict_violation then
    -- 'pendiente' siempre significa cerrada y en cuentas_por_borrar. El veterinario ya quedó cerrado arriba; el dueño
    -- solo llega aquí si una tabla futura lo retiene, y entonces se quita a mano lo que la cascada habría borrado.
    if v_caso = 'dueno' then
      update public.perfiles set activo = false, telefono = '', cerrada_at = now() where id = v_uid;
      update public.clientes set perfiles_id = null where perfiles_id = v_uid;
      delete from public.resenas where autor_id = v_uid;
      delete from public.resena_reportes where reportante_id = v_uid;
      delete from public.resena_bloqueos where v_uid in (usuario_id, autor_id);
      delete from public.vinculacion_intentos where perfil_id = v_uid;
    end if;
    v_resultado := 'pendiente';
  end;

  return jsonb_build_object('resultado', v_resultado, 'clinica_cerrada', v_clinica_cerrada);
end;
$$;
revoke all on function public.eliminar_mi_cuenta(boolean) from public, anon;
grant execute on function public.eliminar_mi_cuenta(boolean) to authenticated;

-- 7. Cuentas cerradas que aún conservan su acceso en Supabase Auth: la lista de trabajo de borrar-acceso.
create or replace function public.cuentas_por_borrar()
returns setof uuid
language sql stable security definer set search_path = public
as $$
  select p.id from public.perfiles p join auth.users u on u.id = p.id
   where p.cerrada_at is not null and u.deleted_at is null
   order by p.cerrada_at, p.id limit 20
$$;
revoke all on function public.cuentas_por_borrar() from public, anon, authenticated;
grant execute on function public.cuentas_por_borrar() to service_role;

-- 8. Purga definitiva de una clínica cerrada hace 30 días o más. IRREVERSIBLE. Solo SQL Editor o service_role.
-- Antes: vaciar en Storage la carpeta <clinica_id> de mascota-fotos y clinica-logos (SQL no borra archivos).
--   select id, nombre, cerrada_at from public.clinicas where cerrada_at < now() - interval '30 days';
--   select public.purgar_clinica('<clinica_id>', '<nombre exacto>');
create or replace function public.purgar_clinica(p_clinica uuid, p_nombre text)
returns jsonb
language plpgsql
volatile
security definer set search_path = public
as $$
declare
  v_c public.clinicas;
  v_pacientes int;
  v_id uuid;
  v_cuentas int := 0;
begin
  if auth.uid() is not null then
    raise exception 'Operación reservada a soporte.' using errcode = '42501';
  end if;
  select * into v_c from public.clinicas where id = p_clinica for update;
  if not found or v_c.nombre is distinct from p_nombre then
    raise exception 'No hay una clínica con ese id y ese nombre.' using errcode = 'no_data_found';
  end if;
  if v_c.cerrada_at is null or v_c.cerrada_at > now() - interval '30 days'
     or exists (select 1 from public.perfiles where clinica_id = p_clinica and activo) then
    raise exception 'La clínica no está cerrada hace 30 días o todavía tiene veterinarios activos.' using errcode = 'check_violation';
  end if;
  if exists (select 1 from storage.objects
              where bucket_id in ('mascota-fotos', 'clinica-logos')
                and (storage.foldername(name))[1] = p_clinica::text) then
    raise exception 'Quedan archivos en Storage: vacía la carpeta de la clínica en los dos buckets.' using errcode = 'check_violation';
  end if;

  select count(*) into v_pacientes from public.mascotas where clinica_id = p_clinica;
  delete from public.clinicas where id = p_clinica;

  -- Cuentas cerradas que ya no son autoras de nada: se borran del todo.
  for v_id in select id from public.perfiles where cerrada_at is not null and clinica_id is null loop
    begin
      delete from auth.users where id = v_id;
      v_cuentas := v_cuentas + 1;
    exception when foreign_key_violation or restrict_violation then null;
    end;
  end loop;
  return jsonb_build_object('clinica', v_c.nombre, 'pacientes_borrados', v_pacientes, 'cuentas_borradas', v_cuentas);
end;
$$;
revoke all on function public.purgar_clinica(uuid, text) from public, anon, authenticated;
grant execute on function public.purgar_clinica(uuid, text) to service_role;

notify pgrst, 'reload schema';
