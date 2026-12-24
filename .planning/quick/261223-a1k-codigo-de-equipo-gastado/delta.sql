-- =====================================================================================================================
-- Un código de equipo gastado no revive (quick 261223-a1k)
-- =====================================================================================================================
-- clinica_invitaciones.usada_por se vacía cuando se borra la cuenta que usó el código (on delete set null). Las dos
-- funciones miraban esa columna, así que el código volvía a servir hasta vencer (72 h). Ahora miran usada_en.

create or replace function public.revocar_invitacion(p_id uuid)
returns void
language plpgsql
security definer set search_path = public
as $$
declare
  v_inv public.clinica_invitaciones;
begin
  if not public.es_admin_clinica() then
    raise exception 'Solo un administrador puede hacer esto.' using errcode = '42501';
  end if;

  select * into v_inv from public.clinica_invitaciones where id = p_id for update;

  if not found or v_inv.clinica_id is distinct from public.mi_clinica_id() then
    raise exception 'La invitación no existe en tu clínica.' using errcode = '23503';
  end if;

  -- usada_en y no usada_por: borrar la cuenta que lo usó vacía usada_por y el código reviviría.
  if v_inv.usada_en is not null then
    raise exception 'Esa invitación ya fue utilizada.' using errcode = 'check_violation';
  end if;

  update public.clinica_invitaciones set revocada = true where id = p_id;
end;
$$;

create or replace function public.consumir_invitacion(p_codigo text, p_usuario uuid)
returns uuid
language plpgsql
security definer set search_path = public
as $$
declare
  v_codigo text := upper(regexp_replace(coalesce(p_codigo, ''), '[^A-Za-z0-9]', '', 'g'));
  v_inv public.clinica_invitaciones;
  v_e record;
  v_activos int;
begin
  select * into v_inv from public.clinica_invitaciones where codigo = v_codigo for update;

  if not found or v_inv.revocada then
    raise exception 'Ese código no es válido. Revísalo e inténtalo de nuevo.' using errcode = 'P0001';
  end if;

  -- usada_en y no usada_por: borrar la cuenta que lo usó vacía usada_por y el código reviviría.
  if v_inv.usada_en is not null then
    raise exception 'Ese código ya fue utilizado. Pídele al administrador uno nuevo.' using errcode = 'P0001';
  end if;

  if v_inv.expira_en <= now() then
    raise exception 'Ese código ya venció. Pídele al administrador uno nuevo.' using errcode = 'P0001';
  end if;

  -- Cupo (Fase 5.1): se re-verifica al consumir. Pitfall 6: en el signup este LP002 llega al
  -- usuario como el 500 genérico de Auth; el administrador ve el error claro al generar el código.
  insert into public.clinica_planes (clinica_id) values (v_inv.clinica_id) on conflict (clinica_id) do nothing;
  perform 1 from public.clinica_planes cp where cp.clinica_id = v_inv.clinica_id for update;
  select * into v_e from public._plan_efectivo(v_inv.clinica_id);
  select count(*) into v_activos
    from public.perfiles p
   where p.clinica_id = v_inv.clinica_id and p.rol = 'VETERINARIO' and p.activo;
  if v_activos >= v_e.miembros_max then
    raise exception 'La clínica no tiene cupo para más veterinarios. Pídele al administrador que active un plan con más cupos.'
      using errcode = 'LP002', hint = 'LP002';
  end if;

  update public.clinica_invitaciones
  set usada_por = p_usuario, usada_en = now()
  where id = v_inv.id;

  return v_inv.clinica_id;
end;
$$;

revoke execute on function public.consumir_invitacion(text, uuid) from public, anon, authenticated;
