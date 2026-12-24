-- Solo los checks de la Fase 11 (T125..T130). Pegar DESPUÉS de 11-DELTA.sql. Termina en error a propósito para revertir.
-- Esperado: RLS SMOKE: PASS (6 checks). Copia del bloque de supabase/tests/rls_smoke_test.sql.
do $$
declare
  failures text[] := '{}';
  checks int := 0;
begin
  -------------------------------------------------------------------------
  -- Fase 11 (T125..T130): mascota fallecida y cómo pagar. No usa datos de los bloques anteriores.
  -------------------------------------------------------------------------
  declare
    v_adm uuid := gen_random_uuid(); v_col uuid := gen_random_uuid(); v_x uuid := gen_random_uuid(); v_due uuid := gen_random_uuid();
    v_j_adm text; v_j_col text; v_j_x text; v_j_due text;
    v_c uuid; v_cl uuid; v_m uuid; v_viva uuid; v_cita uuid;
    v_hoy date := public._hoy_bogota();
    v_n int; v_paso text; v_json jsonb;
  begin
    begin
      perform set_config('role', 'postgres', true);
      perform set_config('request.jwt.claims', '', true);
      v_j_adm := json_build_object('sub', v_adm, 'role', 'authenticated')::text;
      v_j_col := json_build_object('sub', v_col, 'role', 'authenticated')::text;
      v_j_x := json_build_object('sub', v_x, 'role', 'authenticated')::text;
      v_j_due := json_build_object('sub', v_due, 'role', 'authenticated')::text;
      insert into auth.users (id, instance_id, aud, role, email, raw_user_meta_data, created_at, updated_at) values
        (v_adm, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'smoke-t125-admin@vetapp.invalid',
         jsonb_build_object('rol', 'VETERINARIO', 'nombre', 'Smoke V Admin', 'clinica_nombre', 'Smoke V'), now(), now()),
        (v_x, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'smoke-t125-otra@vetapp.invalid',
         jsonb_build_object('rol', 'VETERINARIO', 'nombre', 'Smoke V Ajeno', 'clinica_nombre', 'Smoke V Otra'), now(), now()),
        (v_due, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'smoke-t125-dueno@vetapp.invalid',
         jsonb_build_object('rol', 'CLIENTE', 'nombre', 'Smoke V Dueno'), now(), now());
      select clinica_id into v_c from public.perfiles where id = v_adm;
      insert into public.clinica_planes (clinica_id) values (v_c) on conflict (clinica_id) do nothing;
      update public.clinica_planes set plan = 'beta', beta_hasta = null where clinica_id = v_c;
      insert into public.clinica_invitaciones (clinica_id, codigo, creada_por, expira_en)
        values (v_c, 'SMKVAAAA', v_adm, now() + interval '1 day');
      insert into auth.users (id, instance_id, aud, role, email, raw_user_meta_data, created_at, updated_at)
        values (v_col, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'smoke-t125-colega@vetapp.invalid',
                jsonb_build_object('rol', 'VETERINARIO', 'nombre', 'Smoke V Colega', 'codigo_invitacion', 'SMKVAAAA'), now(), now());
      insert into public.clientes (clinica_id, nombre, telefono, perfiles_id) values (v_c, 'Smoke V Cliente', '3000000021', v_due) returning id into v_cl;
      insert into public.mascotas (dueno_id, clinica_id, nombre, especie, fecha_nacimiento)
        values (v_cl, v_c, 'Smoke V Pet', 'perro', v_hoy - 1000) returning id into v_m;
      insert into public.mascotas (dueno_id, clinica_id, nombre, especie) values (v_cl, v_c, 'Smoke V Viva', 'perro') returning id into v_viva;
      perform set_config('request.jwt.claims', v_j_adm, true);
      perform set_config('role', 'authenticated', true);
      perform public.registrar_dosis(v_m, 'polivalente', null, v_hoy - 400);
      v_cita := public.crear_cita(v_cl, array[v_m], now() + interval '2 days');
    exception when others then
      failures := failures || ('SETUP T125 error inesperado: ' || sqlstate || ' ' || sqlerrm);
    end;

    -- T125 marcar fallecida apaga alertas y próximas dosis sin borrar la dosis; se puede deshacer.
    checks := checks + 1;
    begin
      perform set_config('request.jwt.claims', v_j_adm, true);
      perform set_config('role', 'authenticated', true);
      select count(*) into v_n from public._hoy_bogota();
      v_json := public.carne_de_mascota(v_m);
      if v_json -> 'biologicos' -> 0 ->> 'estado' is distinct from 'vencida' then
        failures := failures || ('T125 la dosis de prueba no estaba vencida: ' || coalesce(v_json ->> 'biologicos', 'null'));
      end if;
      update public.mascotas set fallecida_en = v_hoy where id = v_m;
      v_json := public.carne_de_mascota(v_m);
      if v_json -> 'biologicos' -> 0 ->> 'estado' is distinct from 'completo' or v_json -> 'biologicos' -> 0 ->> 'proxima_fecha' is not null
         or (v_json -> 'biologicos' -> 0 ->> 'sugerir_reiniciar')::boolean or jsonb_array_length(v_json -> 'dosis') <> 1 then
        failures := failures || ('T125 carné de la fallecida: ' || coalesce(v_json ->> 'biologicos', 'null'));
      end if;
      if exists (select 1 from public.vacunas_pendientes() p where p.mascota_id = v_m) then failures := failures || 'T125 sigue en alertas'::text; end if;
      if (select r.vencidas + r.proximas from public.vacunas_resumen() r) <> 0 then failures := failures || 'T125 sigue en el resumen'::text; end if;
      update public.mascotas set fallecida_en = null where id = v_m;
      if public.carne_de_mascota(v_m) -> 'biologicos' -> 0 ->> 'estado' is distinct from 'vencida' then failures := failures || 'T125 deshacer no restauró el estado'::text; end if;
      update public.mascotas set fallecida_en = v_hoy where id = v_m;
    exception when others then
      failures := failures || ('T125 error inesperado: ' || sqlstate || ' ' || sqlerrm);
    end;

    -- T126 fecha futura o anterior al nacimiento.
    checks := checks + 1;
    begin
      perform set_config('role', 'authenticated', true);
      for v_n in 0..1 loop
        begin
          update public.mascotas set fallecida_en = case v_n when 0 then v_hoy + 1 else v_hoy - 1001 end where id = v_m;
          failures := failures || format('T126 aceptó la fecha inválida %s', v_n);
        exception when check_violation then null; end;
      end loop;
    exception when others then
      failures := failures || ('T126 error inesperado: ' || sqlstate || ' ' || sqlerrm);
    end;

    -- T127 sin citas nuevas (ni sumándola a otra cita); la que ya tenía se puede editar.
    checks := checks + 1;
    begin
      perform set_config('request.jwt.claims', v_j_adm, true);
      perform set_config('role', 'authenticated', true);
      begin
        perform public.crear_cita(v_cl, array[v_viva, v_m], now() + interval '3 days');
        failures := failures || 'T127 agendó a la fallecida'::text;
      exception when check_violation then
        if sqlerrm not like '%fallecida%' then failures := failures || ('T127 otro motivo: ' || sqlerrm); end if;
      end;
      perform public.actualizar_cita(v_cita, array[v_m, v_viva], now() + interval '4 days');
      select count(*) into v_n from public.cita_mascotas where cita_id = v_cita;
      if v_n <> 2 then failures := failures || format('T127 la cita existente quedó con %s mascotas', v_n); end if;
      perform public.crear_cita(v_cl, array[v_viva], now() + interval '5 days');
    exception when others then
      failures := failures || ('T127 error inesperado: ' || sqlstate || ' ' || sqlerrm);
    end;

    -- T128 ni otra clínica ni el dueño la cambian; el dueño ve la fecha y no puede pedirle cita.
    checks := checks + 1;
    begin
      foreach v_paso in array array[v_j_x, v_j_due] loop
        perform set_config('request.jwt.claims', v_paso, true);
        perform set_config('role', 'authenticated', true);
        update public.mascotas set fallecida_en = null where id = v_m;
        get diagnostics v_n = row_count;
        if v_n <> 0 then failures := failures || 'T128 un ajeno cambió la fecha'::text; end if;
      end loop;
      select e into v_json from jsonb_array_elements(public.mis_mascotas() -> 0 -> 'mascotas') e where e ->> 'id' = v_m::text;
      if v_json ->> 'fallecida_en' is distinct from v_hoy::text then failures := failures || ('T128 mis_mascotas: ' || coalesce(v_json::text, 'null')); end if;
      begin
        perform public.solicitar_cita(v_m, v_hoy + 3, 'manana');
        failures := failures || 'T128 el dueño pidió cita'::text;
      exception when check_violation then
        if sqlerrm not like '%fallecida%' then failures := failures || ('T128 otro motivo: ' || sqlerrm); end if;
      end;
    exception when others then
      failures := failures || ('T128 error inesperado: ' || sqlstate || ' ' || sqlerrm);
    end;

    -- T129 cómo pagar: guarda recortado, omitirlo lo conserva, vacío lo borra y más de 300 se rechaza.
    checks := checks + 1;
    begin
      perform set_config('request.jwt.claims', v_j_adm, true);
      perform set_config('role', 'authenticated', true);
      v_json := public.actualizar_clinica('Smoke V', '', '', '', null, p_como_pagar => '  Llave de prueba ');
      if v_json ->> 'como_pagar' is distinct from 'Llave de prueba' then failures := failures || ('T129 guardó ' || coalesce(v_json ->> 'como_pagar', 'null')); end if;
      v_json := public.actualizar_clinica('Smoke V', '', '', '', null);
      if v_json ->> 'como_pagar' is distinct from 'Llave de prueba' then failures := failures || 'T129 omitirlo lo borró'::text; end if;
      begin
        perform public.actualizar_clinica('Smoke V', '', '', '', null, p_como_pagar => repeat('x', 301));
        failures := failures || 'T129 aceptó 301 caracteres'::text;
      exception when check_violation then null; end;
      v_json := public.actualizar_clinica('Smoke V', '', '', '', null, p_como_pagar => ' ');
      if v_json ->> 'como_pagar' is not null then failures := failures || 'T129 vacío no lo borró'::text; end if;
    exception when others then
      failures := failures || ('T129 error inesperado: ' || sqlstate || ' ' || sqlerrm);
    end;

    -- T130 un colega no administrador no cambia cómo pagar: así nadie desvía los pagos de la clínica.
    checks := checks + 1;
    begin
      perform set_config('request.jwt.claims', v_j_col, true);
      perform set_config('role', 'authenticated', true);
      begin
        perform public.actualizar_clinica('Smoke V', '', '', '', null, p_como_pagar => 'Otra llave');
        failures := failures || 'T130 un colega cambió cómo pagar'::text;
      exception when insufficient_privilege then null; end;
      begin
        update public.clinicas set como_pagar = 'Otra llave' where id = v_c;
        get diagnostics v_n = row_count;
        if v_n <> 0 then failures := failures || 'T130 update directo'::text; end if;
      exception when insufficient_privilege then null; end;
    exception when others then
      failures := failures || ('T130 error inesperado: ' || sqlstate || ' ' || sqlerrm);
    end;
    perform set_config('role', 'postgres', true);
    perform set_config('request.jwt.claims', '', true);
  end;

  -------------------------------------------------------------------------
  -- Volver a postgres y reportar. SIEMPRE se lanza una excepción para
  -- revertir todo lo insertado (auth.users incluido) -- cero residuo.
  -------------------------------------------------------------------------
  perform set_config('role', 'postgres', true);

  if array_length(failures, 1) > 0 then
    raise exception 'RLS SMOKE: FAIL (% de % checks) -> %',
      array_length(failures, 1), checks, array_to_string(failures, ' | ');
  else
    raise exception 'RLS SMOKE: PASS (% checks) - cambios revertidos', checks;
  end if;
end $$;
