-- Solo los checks de la Fase 10 (T110..T124). Pegar completo en el SQL Editor DESPUÉS de 10-DELTA.sql.
-- Termina siempre en error a propósito para revertir los datos de prueba. Esperado: RLS SMOKE: PASS (15 checks).
-- Copia del bloque T110..T124 de supabase/tests/rls_smoke_test.sql; si cambia allá, cambiar aquí.
do $$
declare
  failures text[] := '{}';
  checks int := 0;
begin
  -------------------------------------------------------------------------
  -- Fase 10 (T110..T124): trabajo sin conexión. Este bloque no usa datos de los anteriores: 10-SMOKE-AISLADO.sql lo copia tal cual.
  -------------------------------------------------------------------------
  declare
    o_generico constant text := 'Este registro ya existe y no se puede volver a guardar.';
    o_adm uuid := gen_random_uuid();   -- admin de la clínica O
    o_col uuid := gen_random_uuid();   -- colega de la clínica O
    o_x uuid := gen_random_uuid();     -- veterinario de otra clínica
    o_due uuid := gen_random_uuid();   -- cuenta CLIENTE
    o_j_adm text; o_j_col text; o_j_x text; o_j_due text;
    o_c uuid; o_cx uuid;
    o_cl uuid := gen_random_uuid(); o_m uuid := gen_random_uuid(); o_m2 uuid := gen_random_uuid();
    o_con uuid := gen_random_uuid(); o_dos uuid := gen_random_uuid(); o_dos_col uuid := gen_random_uuid();
    o_cl2 uuid; o_clx uuid; o_mx uuid; o_cita uuid; o_prod uuid; o_id uuid; o_id2 uuid; o_nuevo uuid;
    o_visita timestamptz := now() - interval '3 days';
    o_dia date := public._hoy_bogota() - 3;
    o_n int; o_antes text; o_despues text; o_det text; o_paso text; o_r record;
    o_listo boolean := false;
  begin
    -- Preparación (no cuenta en checks).
    begin
      perform set_config('role', 'postgres', true);
      perform set_config('request.jwt.claims', '', true);
      o_j_adm := json_build_object('sub', o_adm, 'role', 'authenticated')::text;
      o_j_col := json_build_object('sub', o_col, 'role', 'authenticated')::text;
      o_j_x := json_build_object('sub', o_x, 'role', 'authenticated')::text;
      o_j_due := json_build_object('sub', o_due, 'role', 'authenticated')::text;
      insert into auth.users (id, instance_id, aud, role, email, raw_user_meta_data, created_at, updated_at) values
        (o_adm, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'smoke-t110-admin@vetapp.invalid',
         jsonb_build_object('rol', 'VETERINARIO', 'nombre', 'Smoke O Admin', 'clinica_nombre', 'Smoke O'), now(), now()),
        (o_x, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'smoke-t110-otra@vetapp.invalid',
         jsonb_build_object('rol', 'VETERINARIO', 'nombre', 'Smoke O Ajeno', 'clinica_nombre', 'Smoke O Otra'), now(), now()),
        (o_due, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'smoke-t110-dueno@vetapp.invalid',
         jsonb_build_object('rol', 'CLIENTE', 'nombre', 'Smoke O Dueno'), now(), now());
      select clinica_id into o_c from public.perfiles where id = o_adm;
      select clinica_id into o_cx from public.perfiles where id = o_x;
      insert into public.clinica_planes (clinica_id) values (o_c) on conflict (clinica_id) do nothing;
      update public.clinica_planes set plan = 'beta', beta_hasta = null where clinica_id = o_c;
      insert into public.clinica_invitaciones (clinica_id, codigo, creada_por, expira_en)
        values (o_c, 'SMKPAAAA', o_adm, now() + interval '1 day');
      insert into auth.users (id, instance_id, aud, role, email, raw_user_meta_data, created_at, updated_at)
        values (o_col, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'smoke-t110-colega@vetapp.invalid',
                jsonb_build_object('rol', 'VETERINARIO', 'nombre', 'Smoke O Colega', 'codigo_invitacion', 'SMKPAAAA'), now(), now());
      insert into public.clientes (clinica_id, nombre, telefono) values (o_cx, 'Smoke O Cliente Ajeno', '3000000011') returning id into o_clx;
      insert into public.mascotas (dueno_id, clinica_id, nombre, especie) values (o_clx, o_cx, 'Smoke O Pet Ajena', 'perro') returning id into o_mx;
      insert into public.clientes (clinica_id, nombre, telefono) values (o_c, 'Smoke O Cliente Dos', '3000000012') returning id into o_cl2;
      o_listo := o_c is not null and o_cx is not null and o_c <> o_cx
                 and exists (select 1 from public.perfiles where id = o_col and clinica_id = o_c and activo);
      if not o_listo then failures := failures || 'SETUP T110 los fixtures quedaron incompletos'::text; end if;
    exception when others then
      failures := failures || ('SETUP T110 error inesperado: ' || sqlstate || ' ' || sqlerrm);
    end;

    -- T110 una sola función por nombre, con su modo de seguridad, search_path y permisos intactos.
    checks := checks + 1;
    begin
      for o_r in select * from (values
        ('registrar_consulta', 'public.registrar_consulta(uuid,text,text,text,text,numeric,numeric,integer,integer,text,uuid,uuid,timestamptz)', false),
        ('registrar_dosis', 'public.registrar_dosis(uuid,text,text,date,int,boolean,boolean,boolean,boolean,text,text,text,text,uuid,boolean,uuid)', true),
        ('registrar_mascota', 'public.registrar_mascota(uuid,text,text,text,date,numeric,uuid)', false),
        ('registrar_cliente_con_mascota', 'public.registrar_cliente_con_mascota(text,text,text,text,text,date,numeric,uuid,uuid)', false)
      ) v(nombre, firma, definer) loop
        select count(*) into o_n from pg_proc p where p.pronamespace = 'public'::regnamespace and p.proname = o_r.nombre;
        if o_n <> 1 or to_regprocedure(o_r.firma) is null then
          failures := failures || format('T110 %s: %s funciones, firma nueva %s', o_r.nombre, o_n, to_regprocedure(o_r.firma));
          continue;
        end if;
        if not exists (select 1 from pg_proc p where p.oid = to_regprocedure(o_r.firma) and p.prosecdef = o_r.definer
                         and 'search_path=public' = any (p.proconfig)) then
          failures := failures || ('T110 cambió security o search_path de ' || o_r.nombre);
        end if;
        if has_function_privilege('anon', o_r.firma, 'execute') or not has_function_privilege('authenticated', o_r.firma, 'execute') then
          failures := failures || ('T110 permisos incorrectos en ' || o_r.nombre);
        end if;
      end loop;
    exception when others then
      failures := failures || ('T110 error inesperado: ' || sqlstate || ' ' || sqlerrm);
    end;

    -- T111 cliente con mascota: alta con ids y reintento sin duplicar cliente, mascota ni peso.
    checks := checks + 1;
    begin
      perform set_config('request.jwt.claims', o_j_adm, true);
      perform set_config('role', 'authenticated', true);
      select * into o_r from public.registrar_cliente_con_mascota('Smoke O Cliente', '3000000010', 'Smoke O Pet', 'perro', mascota_peso_kg => 5, p_cliente_id => o_cl, p_mascota_id => o_m);
      if o_r.cliente_id is distinct from o_cl or o_r.mascota_id is distinct from o_m then failures := failures || 'T111 no respetó los ids'::text; end if;
      select count(*) into o_n from public.registrar_cliente_con_mascota('Otro nombre', '1', 'Otra', 'gato', mascota_peso_kg => 9, p_cliente_id => o_cl, p_mascota_id => o_m) r
       where r.cliente_id = o_cl and r.mascota_id = o_m;
      if o_n <> 1 then failures := failures || 'T111 el reintento respondió distinto'::text; end if;
      begin
        perform public.registrar_cliente_con_mascota('Smoke O Solo', '1', 'Smoke O Solo', 'perro', p_cliente_id => gen_random_uuid());
        failures := failures || 'T111 aceptó un solo identificador'::text;
      exception when sqlstate '22023' then null; end;
      perform set_config('role', 'postgres', true);
      if (select count(*) from public.clientes where clinica_id = o_c) <> 2
         or not exists (select 1 from public.clientes where id = o_cl and nombre = 'Smoke O Cliente' and creado_por = o_adm)
         or (select count(*) from public.mascotas where clinica_id = o_c) <> 1
         or not exists (select 1 from public.mascotas where id = o_m and nombre = 'Smoke O Pet' and creado_por = o_adm)
         or (select count(*) from public.mascota_pesos where mascota_id = o_m) <> 1 then
        failures := failures || 'T111 el reintento duplicó o cambió datos'::text;
      end if;
    exception when others then
      failures := failures || ('T111 error inesperado: ' || sqlstate || ' ' || sqlerrm);
    end;

    -- T112 mascota: alta con id y reintento sin duplicar mascota ni peso.
    checks := checks + 1;
    begin
      perform set_config('request.jwt.claims', o_j_adm, true);
      perform set_config('role', 'authenticated', true);
      o_id := public.registrar_mascota(o_cl, 'Smoke O Luna', 'gato', mascota_peso_kg => 3, p_id => o_m2);
      o_id2 := public.registrar_mascota(o_cl, 'Otro nombre', 'perro', mascota_peso_kg => 8, p_id => o_m2);
      perform set_config('role', 'postgres', true);
      if o_id is distinct from o_m2 or o_id2 is distinct from o_m2
         or (select count(*) from public.mascotas where clinica_id = o_c) <> 2
         or not exists (select 1 from public.mascotas where id = o_m2 and nombre = 'Smoke O Luna' and creado_por = o_adm)
         or (select count(*) from public.mascota_pesos where mascota_id = o_m2) <> 1 then
        failures := failures || format('T112 alta o reintento incorrecto: %s %s', o_id, o_id2);
      end if;
    exception when others then
      failures := failures || ('T112 error inesperado: ' || sqlstate || ' ' || sqlerrm);
    end;

    -- T113 consulta: guarda la hora de la visita en fecha y en el peso; created_at queda con la hora de subida.
    checks := checks + 1;
    begin
      perform set_config('request.jwt.claims', o_j_adm, true);
      perform set_config('role', 'authenticated', true);
      o_cita := public.crear_cita(o_cl, array[o_m], now() + interval '2 days');
      o_prod := public.crear_producto('Smoke O Vacuna', 'frasco', 5);
      o_id := public.registrar_consulta(o_m, 'Smoke O dx', 'Smoke O tx', p_peso_kg => 6.5, p_cita_id => o_cita, p_id => o_con, p_fecha => o_visita);
      perform set_config('role', 'postgres', true);
      if o_id is distinct from o_con
         or not exists (select 1 from public.consultas where id = o_con and mascota_id = o_m and veterinario_id = o_adm
                          and cita_id = o_cita and fecha = o_visita and created_at = now()) then
        failures := failures || 'T113 la consulta no guardó id, cita o fechas'::text;
      end if;
      if (select count(*) from public.mascota_pesos where mascota_id = o_m and peso_kg = 6.5 and registrado_en = o_visita and created_at = now()) <> 1 then
        failures := failures || 'T113 el peso no quedó con la hora de la visita'::text;
      end if;
    exception when others then
      failures := failures || ('T113 error inesperado: ' || sqlstate || ' ' || sqlerrm);
    end;

    -- T114 consulta: reintentar no escribe nada, aunque la cita ya esté cancelada y la fecha haya salido del rango.
    checks := checks + 1;
    begin
      perform set_config('role', 'postgres', true);
      perform set_config('request.jwt.claims', '', true);
      update public.citas set estado = 'cancelada' where id = o_cita;
      select concat_ws('/', (select md5(string_agg(co::text, '|' order by co.id)) from public.consultas co where co.mascota_id = o_m),
        (select md5(string_agg(mp::text, '|' order by mp.id)) from public.mascota_pesos mp where mp.mascota_id = o_m),
        (select md5(ci::text) from public.citas ci where ci.id = o_cita), (select pr.cantidad from public.productos pr where pr.id = o_prod),
        (select count(*) from public.movimientos_inventario mi where mi.clinica_id = o_c)) into o_antes;
      perform set_config('request.jwt.claims', o_j_adm, true);
      perform set_config('role', 'authenticated', true);
      o_id := public.registrar_consulta(o_m, 'Smoke O dx', 'Smoke O tx', p_peso_kg => 6.5, p_cita_id => o_cita, p_id => o_con, p_fecha => o_visita);
      o_id2 := public.registrar_consulta(o_m, 'Otro', 'Otro', p_peso_kg => 7, p_id => o_con, p_fecha => now() - interval '40 days');
      perform set_config('role', 'postgres', true);
      select concat_ws('/', (select md5(string_agg(co::text, '|' order by co.id)) from public.consultas co where co.mascota_id = o_m),
        (select md5(string_agg(mp::text, '|' order by mp.id)) from public.mascota_pesos mp where mp.mascota_id = o_m),
        (select md5(ci::text) from public.citas ci where ci.id = o_cita), (select pr.cantidad from public.productos pr where pr.id = o_prod),
        (select count(*) from public.movimientos_inventario mi where mi.clinica_id = o_c)) into o_despues;
      if o_id is distinct from o_con or o_id2 is distinct from o_con or o_antes is distinct from o_despues then
        failures := failures || format('T114 el reintento respondió distinto o escribió: %s -> %s', o_antes, o_despues);
      end if;
    exception when others then
      failures := failures || ('T114 error inesperado: ' || sqlstate || ' ' || sqlerrm);
    end;

    -- T115 consulta: fecha futura o de más de 30 días rechazada sin escribir; dentro de los márgenes pasa.
    checks := checks + 1;
    begin
      perform set_config('request.jwt.claims', o_j_adm, true);
      perform set_config('role', 'authenticated', true);
      select count(*) into o_n from public.consultas;
      for o_r in select unnest(array[now() + interval '11 minutes', now() - interval '30 days 1 minute', 'infinity', '-infinity']::timestamptz[]) as f loop
        begin
          perform public.registrar_consulta(o_m, 'Smoke O fecha', 'tx', p_id => gen_random_uuid(), p_fecha => o_r.f);
          failures := failures || ('T115 aceptó la fecha ' || o_r.f);
        exception when check_violation then null; end;
      end loop;
      if (select count(*) from public.consultas) <> o_n then failures := failures || 'T115 un rechazo dejó una consulta'::text; end if;
      perform public.registrar_consulta(o_m, 'Smoke O fecha', 'tx', p_id => gen_random_uuid(), p_fecha => now() + interval '9 minutes');
      perform public.registrar_consulta(o_m, 'Smoke O fecha', 'tx', p_fecha => now() - interval '29 days 23 hours');
      if (select count(*) from public.consultas) <> o_n + 2 then failures := failures || 'T115 rechazó una fecha permitida'::text; end if;
    exception when others then
      failures := failures || ('T115 error inesperado: ' || sqlstate || ' ' || sqlerrm);
    end;

    -- T116 dosis: alta con id, reintento sin duplicar ni mover stock (también tras anularla) y fecha futura rechazada.
    checks := checks + 1;
    begin
      perform set_config('request.jwt.claims', o_j_adm, true);
      perform set_config('role', 'authenticated', true);
      o_id := public.registrar_dosis(o_m, 'polivalente', null, o_dia, p_id => o_dos);
      o_id2 := public.registrar_dosis(o_m, 'polivalente', null, o_dia, p_id => o_dos);
      perform public.anular_dosis(o_dos, 'Smoke O');
      if o_id is distinct from o_dos or o_id2 is distinct from o_dos
         or public.registrar_dosis(o_m, 'no-existe', null, public._hoy_bogota() + 1, p_id => o_dos) is distinct from o_dos then
        failures := failures || 'T116 el reintento respondió distinto'::text;
      end if;
      begin
        perform public.registrar_dosis(o_m, 'polivalente', null, public._hoy_bogota() + 1, p_id => gen_random_uuid());
        failures := failures || 'T116 aceptó una fecha futura'::text;
      exception when check_violation then null; end;
      perform set_config('role', 'postgres', true);
      if (select count(*) from public.dosis_aplicadas where clinica_id = o_c) <> 1
         or not exists (select 1 from public.dosis_aplicadas where id = o_dos and fecha_aplicacion = o_dia and veterinario_id = o_adm and anulada)
         or (select cantidad from public.productos where id = o_prod) <> 5
         or (select count(*) from public.movimientos_inventario where clinica_id = o_c) <> 1 then
        failures := failures || 'T116 el reintento duplicó la dosis o movió stock'::text;
      end if;
    exception when others then
      failures := failures || ('T116 error inesperado: ' || sqlstate || ' ' || sqlerrm);
    end;

    -- T117 dosis con protocolo propio: el reintento no crea otra dosis ni otro protocolo, aunque ya esté desactivado.
    checks := checks + 1;
    begin
      perform set_config('request.jwt.claims', o_j_adm, true);
      perform set_config('role', 'authenticated', true);
      o_nuevo := gen_random_uuid();
      o_id := public.registrar_dosis(o_m, 'otro:x', 'Smoke O Propia', o_dia, 30, p_guardar_en_catalogo => true, p_id => o_nuevo);
      perform public.desactivar_protocolo('custom:smoke-o-propia');
      o_id2 := public.registrar_dosis(o_m, 'otro:x', 'Smoke O Propia', o_dia, 30, p_guardar_en_catalogo => true, p_id => o_nuevo);
      perform set_config('role', 'postgres', true);
      if o_id is distinct from o_nuevo or o_id2 is distinct from o_nuevo
         or (select count(*) from public.dosis_aplicadas where clinica_id = o_c) <> 2
         or (select count(*) from public.protocolos_vacunacion where clinica_id = o_c) <> 1
         or exists (select 1 from public.protocolos_vacunacion where clinica_id = o_c and activo) then
        failures := failures || 'T117 el reintento duplicó o reactivó el protocolo'::text;
      end if;
    exception when others then
      failures := failures || ('T117 error inesperado: ' || sqlstate || ' ' || sqlerrm);
    end;

    -- T118 un id usado en otra clínica: 23505 con el mensaje genérico, sin detalle, y sin escribir en ninguna de las dos.
    checks := checks + 1;
    begin
      perform set_config('request.jwt.claims', o_j_x, true);
      foreach o_paso in array array['consulta', 'dosis', 'mascota', 'cliente', 'cliente_mascota'] loop
        begin
          perform set_config('role', 'authenticated', true);
          case o_paso
            when 'consulta' then perform public.registrar_consulta(o_mx, 'dx', 'tx', p_peso_kg => 4, p_id => o_con);
            when 'dosis' then perform public.registrar_dosis(o_mx, 'polivalente', null, o_dia, p_id => o_dos);
            when 'mascota' then perform public.registrar_mascota(o_clx, 'Smoke O Intrusa', 'perro', mascota_peso_kg => 4, p_id => o_m);
            when 'cliente' then perform public.registrar_cliente_con_mascota('Smoke O Intruso', '1', 'x', 'perro', p_cliente_id => o_cl, p_mascota_id => o_m);
            else perform public.registrar_cliente_con_mascota('Smoke O Intruso', '1', 'x', 'perro', p_cliente_id => gen_random_uuid(), p_mascota_id => o_m);
          end case;
          failures := failures || ('T118 aceptó un id ajeno: ' || o_paso);
        exception when unique_violation then
          get stacked diagnostics o_det = pg_exception_detail;
          if sqlerrm <> o_generico or o_det <> '' then failures := failures || format('T118 %s revela: %s %s', o_paso, sqlerrm, o_det); end if;
        end;
      end loop;
      begin
        perform set_config('role', 'authenticated', true);
        perform public.registrar_consulta(o_m, 'dx', 'tx', p_id => o_con);
        failures := failures || 'T118 respondió por la consulta de otra clínica'::text;
      exception when foreign_key_violation then
        if sqlerrm <> 'La mascota no existe en tu clínica.' then failures := failures || ('T118 mensaje inesperado: ' || sqlerrm); end if;
      end;
      perform set_config('role', 'postgres', true);
      if (select count(*) from public.clientes where clinica_id = o_cx) <> 1 or (select count(*) from public.mascotas where clinica_id = o_cx) <> 1
         or exists (select 1 from public.consultas where mascota_id = o_mx) or exists (select 1 from public.mascota_pesos where mascota_id = o_mx)
         or exists (select 1 from public.dosis_aplicadas where clinica_id = o_cx)
         or not exists (select 1 from public.consultas where id = o_con and mascota_id = o_m)
         or not exists (select 1 from public.mascotas where id = o_m and clinica_id = o_c) then
        failures := failures || 'T118 un rechazo dejó datos'::text;
      end if;
    exception when others then
      failures := failures || ('T118 error inesperado: ' || sqlstate || ' ' || sqlerrm);
    end;

    -- T119 mismo id con otra mascota u otro dueño, o enviado por un colega de la misma clínica: 23505 genérico.
    checks := checks + 1;
    begin
      foreach o_paso in array array['adm consulta', 'adm dosis', 'adm mascota', 'adm cliente', 'col consulta', 'col dosis', 'col mascota', 'col cliente'] loop
        perform set_config('request.jwt.claims', case when o_paso like 'adm%' then o_j_adm else o_j_col end, true);
        begin
          perform set_config('role', 'authenticated', true);
          case o_paso
            when 'adm consulta' then perform public.registrar_consulta(o_m2, 'dx', 'tx', p_id => o_con);
            when 'adm dosis' then perform public.registrar_dosis(o_m2, 'desp_interna', null, o_dia, p_id => o_dos);
            when 'adm mascota' then perform public.registrar_mascota(o_cl2, 'x', 'perro', p_id => o_m);
            when 'adm cliente' then perform public.registrar_cliente_con_mascota('x', '1', 'x', 'perro', p_cliente_id => o_cl2, p_mascota_id => o_m);
            when 'col consulta' then perform public.registrar_consulta(o_m, 'dx', 'tx', p_id => o_con);
            when 'col dosis' then perform public.registrar_dosis(o_m, 'polivalente', null, o_dia, p_id => o_dos);
            when 'col mascota' then perform public.registrar_mascota(o_cl, 'x', 'perro', p_id => o_m);
            else perform public.registrar_cliente_con_mascota('x', '1', 'x', 'perro', p_cliente_id => o_cl, p_mascota_id => o_m);
          end case;
          failures := failures || ('T119 aceptó: ' || o_paso);
        exception when unique_violation then
          if sqlerrm <> o_generico then failures := failures || format('T119 %s: %s', o_paso, sqlerrm); end if;
        end;
      end loop;
    exception when others then
      failures := failures || ('T119 error inesperado: ' || sqlstate || ' ' || sqlerrm);
    end;

    -- T120 la app instalada hoy: sin los parámetros nuevos, por posición y por nombre, cada llamada crea una fila.
    checks := checks + 1;
    begin
      perform set_config('request.jwt.claims', o_j_col, true);
      perform set_config('role', 'authenticated', true);
      select * into o_r from public.registrar_cliente_con_mascota('Smoke O Vieja', '3000000013', 'Smoke O Vieja', 'perro', '', null, 4.5);
      o_nuevo := o_r.cliente_id;
      o_id := public.registrar_mascota(o_nuevo, 'Smoke O Vieja 2', 'gato', '', null, 3.2);
      o_id2 := public.registrar_mascota(mascota_dueno_id => o_nuevo, mascota_nombre => 'Smoke O Vieja 2', mascota_especie => 'gato', mascota_raza => '', mascota_fecha_nacimiento => null, mascota_peso_kg => null);
      if o_r.mascota_id is null or o_id is null or o_id2 is null or o_id = o_id2 then failures := failures || 'T120 las altas sin id fallaron'::text; end if;
      o_id2 := public.registrar_consulta(o_id, 'dx', 'tx', null, null, 4.1, null, null, null, null, null);
      if public.registrar_consulta(p_mascota_id => o_id, p_diagnostico => 'dx', p_tratamiento => 'tx') = o_id2 then failures := failures || 'T120 dos consultas sin id quedaron en una'::text; end if;
      if (select count(*) from public.consultas where mascota_id = o_id and fecha = now() and created_at = now()) <> 2
         or (select count(*) from public.mascota_pesos where mascota_id = o_id and registrado_en = now()) <> 2 then
        failures := failures || 'T120 sin p_fecha no quedó la hora actual'::text;
      end if;
      perform public.registrar_dosis(o_id, 'triple_felina', null, o_dia, null, false, false, false, false, null, null, null, null, null, false);
      perform public.registrar_dosis(p_mascota_id => o_id, p_codigo_protocolo => 'triple_felina', p_biologico_nombre => null, p_fecha_aplicacion => o_dia);
      if (select count(*) from public.dosis_aplicadas where mascota_id = o_id) <> 2 then failures := failures || 'T120 dos dosis sin id no crearon dos filas'::text; end if;
      if public.registrar_dosis(o_m, 'bordetella', null, o_dia, p_id => o_dos_col) is distinct from o_dos_col then failures := failures || 'T120 la dosis del colega no respetó el id'::text; end if;
    exception when others then
      failures := failures || ('T120 error inesperado: ' || sqlstate || ' ' || sqlerrm);
    end;

    -- T121 plan Gratis con 50 pacientes: los reintentos responden igual; un alta nueva con id sigue fallando con LP001.
    checks := checks + 1;
    begin
      perform set_config('role', 'postgres', true);
      perform set_config('request.jwt.claims', '', true);
      insert into public.mascotas (dueno_id, clinica_id, nombre, especie)
        select o_cl2, o_c, 'Smoke O Relleno ' || g, 'perro'
          from generate_series(1, 50 - (select count(*)::int from public.mascotas where clinica_id = o_c)) g;
      update public.clinica_planes set plan = 'gratis', miembros_max = 1, fundador = false, pagado_hasta = null, prueba_pro_hasta = null,
        prueba_clinica_hasta = null, prueba_clinica_usada = true, beta_hasta = null where clinica_id = o_c;
      perform set_config('request.jwt.claims', o_j_adm, true);
      perform set_config('role', 'authenticated', true);
      select * into o_r from public.registrar_cliente_con_mascota('x', '1', 'x', 'perro', p_cliente_id => o_cl, p_mascota_id => o_m);
      if o_r.mascota_id is distinct from o_m or public.registrar_mascota(o_cl, 'x', 'perro', p_id => o_m2) is distinct from o_m2 then
        failures := failures || 'T121 el reintento respondió distinto sin cupo'::text;
      end if;
      begin
        perform public.registrar_mascota(o_cl, 'Smoke O 51', 'perro', p_id => gen_random_uuid());
        failures := failures || 'T121 registrar_mascota pasó de 50'::text;
      exception when sqlstate 'LP001' then null; end;
      begin
        perform public.registrar_cliente_con_mascota('Smoke O 51', '1', 'Smoke O 51', 'perro', p_cliente_id => gen_random_uuid(), p_mascota_id => gen_random_uuid());
        failures := failures || 'T121 registrar_cliente_con_mascota pasó de 50'::text;
      exception when sqlstate 'LP001' then null; end;
      perform set_config('role', 'postgres', true);
      if exists (select 1 from public.clientes where nombre = 'Smoke O 51') or (select count(*) from public.mascotas where clinica_id = o_c) <> 50 then
        failures := failures || 'T121 el rechazo dejó datos'::text;
      end if;
    exception when others then
      failures := failures || ('T121 error inesperado: ' || sqlstate || ' ' || sqlerrm);
    end;

    -- T122 colega en solo lectura: su reintento responde igual; todo registro nuevo sigue fallando con LP004.
    checks := checks + 1;
    begin
      perform set_config('request.jwt.claims', o_j_col, true);
      perform set_config('role', 'authenticated', true);
      if public.puede_escribir() then failures := failures || 'T122 fixture: el colega no quedó en solo lectura'::text; end if;
      if public.registrar_dosis(o_m, 'bordetella', null, o_dia, p_id => o_dos_col) is distinct from o_dos_col then
        failures := failures || 'T122 el reintento respondió distinto'::text;
      end if;
      foreach o_paso in array array['consulta', 'dosis', 'mascota', 'cliente'] loop
        begin
          case o_paso
            when 'consulta' then perform public.registrar_consulta(o_m, 'dx', 'tx', p_id => gen_random_uuid(), p_fecha => o_visita);
            when 'dosis' then perform public.registrar_dosis(o_m, 'bordetella', null, o_dia, p_id => gen_random_uuid());
            when 'mascota' then perform public.registrar_mascota(o_cl, 'x', 'perro', p_id => gen_random_uuid());
            else perform public.registrar_cliente_con_mascota('x', '1', 'x', 'perro', p_cliente_id => gen_random_uuid(), p_mascota_id => gen_random_uuid());
          end case;
          failures := failures || ('T122 escribió en solo lectura: ' || o_paso);
        exception when sqlstate 'LP004' then null; end;
      end loop;
    exception when others then
      failures := failures || ('T122 error inesperado: ' || sqlstate || ' ' || sqlerrm);
    end;

    -- T123 una cuenta CLIENTE no usa ninguna, ni con un id que ya existe.
    -- T124 un veterinario retirado tampoco: el reintento de sus propios registros se rechaza.
    for o_n in 123..124 loop
      checks := checks + 1;
      begin
        perform set_config('role', 'postgres', true);
        perform set_config('request.jwt.claims', '', true);
        if o_n = 124 then
          update public.perfiles set activo = false where id = o_adm;
        end if;
        perform set_config('request.jwt.claims', case when o_n = 123 then o_j_due else o_j_adm end, true);
        foreach o_paso in array array['consulta', 'dosis', 'mascota', 'cliente'] loop
          begin
            perform set_config('role', 'authenticated', true);
            case o_paso
              when 'consulta' then perform public.registrar_consulta(o_m, 'dx', 'tx', p_id => o_con);
              when 'dosis' then perform public.registrar_dosis(o_m, 'polivalente', null, o_dia, p_id => o_dos);
              when 'mascota' then perform public.registrar_mascota(o_cl, 'x', 'perro', p_id => o_m2);
              else perform public.registrar_cliente_con_mascota('x', '1', 'x', 'perro', p_cliente_id => o_cl, p_mascota_id => o_m);
            end case;
            failures := failures || format('T%s entró: %s', o_n, o_paso);
          exception when insufficient_privilege then
            if sqlerrm not like 'Solo un veterinario%' then failures := failures || format('T%s %s: %s', o_n, o_paso, sqlerrm); end if;
          end;
        end loop;
      exception when others then
        failures := failures || format('T%s error inesperado: %s %s', o_n, sqlstate, sqlerrm);
      end;
    end loop;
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
