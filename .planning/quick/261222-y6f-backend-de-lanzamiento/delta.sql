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

notify pgrst, 'reload schema';
