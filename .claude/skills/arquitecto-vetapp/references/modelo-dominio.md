# Modelo de dominio de VetApp

Derivado de `supabase/schema.sql` (la fuente de verdad). Si algo aquí difiere del schema, gana el schema. Cada invariante se marca **[DB]** (check, unique, FK, trigger o RLS) o **[App]** (se valida solo en Flutter).

## Contenido

1. Convenciones generales
2. clinicas, perfiles
3. clientes
4. mascotas, mascota_pesos
5. consultas
6. citas, cita_mascotas
7. RLS en resumen
8. Planeado (sin columnas definidas)
9. productos y movimientos_inventario (Fase 6)
10. cobros, cobro_items, clinica_servicios, cobro_contadores (Fase 7)
11. Inicio: inicio_resumen y próximas citas (Fase 8)
12. Directorio, reseñas, vinculación y solicitudes de cita (Fase 9)

## 1. Convenciones generales

- Multi-tenencia por `clinica_id`. Las tablas hijas llevan `clinica_id` y FKs compuestas `(x_id, clinica_id)` hacia `unique (id, clinica_id)` del padre, para que una fila nunca apunte a otra clínica. [DB]
- Solo VETERINARIO opera datos de negocio. El dueño puede tener una cuenta CLIENTE (Fase 9): explora el directorio, reseña, se vincula con un código y solicita citas, siempre por RPC; no tiene políticas sobre las tablas de la clínica.
- Historial append-only para peso y consultas: sin política update/delete. [DB]
- `estado` de cita es `text` + check, no enum (el enum solo existe para `rol_perfil`).
- Teléfonos y textos libres se guardan como `text not null default ''`.

## 2. clinicas y perfiles

**clinicas**: `id`, `nombre` (no vacío [DB]), `ciudad`, `direccion`, `telefono`, `created_at`, y desde la Fase 9 `visible_en_directorio boolean not null default true` y `horario text` (nullable, ≤ 200, check `clinicas_horario_longitud`), editables solo por el admin vía `actualizar_clinica` (8 argumentos; `p_visible_en_directorio null` y `p_horario '__sin_cambio__'` conservan el valor). La crea el trigger de registro cuando el usuario es VETERINARIO. Lectura directa solo para veterinarios de esa clínica; el CLIENTE la ve únicamente por las RPC del directorio. [DB]

**perfiles**: `id` (= `auth.users.id`, on delete cascade), `nombre`, `rol` (`rol_perfil`: `VETERINARIO` | `CLIENTE`), `clinica_id` (on delete set null), `telefono`, `created_at`.

- Un VETERINARIO siempre tiene clínica (`veterinario_requiere_clinica`). [DB]
- Lo crea el trigger `on_auth_user_created` (`crear_perfil_nuevo_usuario`, security definer) a partir de `raw_user_meta_data` (`rol`, `nombre`, `telefono`, `clinica_*`). [DB]
- Nadie puede cambiar su propio `rol` ni `clinica_id` (política `perfiles_update` con `with check`); un insert directo solo permite `CLIENTE` sin clínica. [DB]
- Cada usuario ve su perfil; el veterinario ve los de su clínica. [DB]

## 3. clientes

Dueños de mascotas registrados por el veterinario. Columnas: `id`, `clinica_id` (cascade), `nombre` (no vacío), `telefono`, `email` (nullable), `direccion`, `notas`, `created_at`, `updated_at`, y para vinculación: `perfiles_id` (nullable, FK a `auth.users`, on delete set null), `codigo_vinculacion` (nullable), `codigo_expira_en`.

- `unique (id, clinica_id)` habilita las FKs compuestas. [DB]
- `codigo_vinculacion` debe ser exactamente 6 dígitos y es único **global** (índice parcial), no solo por clínica. [DB]
- El código lo genera la RPC `generar_codigo_vinculacion` (security invoker); el CLIENTE lo reclama con `vincular_cliente(p_codigo)` (Fase 9, sección 12), que pone `perfiles_id = auth.uid()` y borra el código en la misma sentencia (un solo uso). [DB]
- `updated_at` lo mantiene el trigger `tocar_updated_at`. [DB]
- Solo el veterinario de la clínica hace select/insert/update/delete. [DB]
- Normalización del teléfono a `57XXXXXXXXXX` y aviso de número dudoso: solo en Flutter (`telefono_co.dart`). [App]
- Borrar un cliente borra en cascada sus mascotas y citas (D-20). [DB]

## 4. mascotas y mascota_pesos

**mascotas**: `id`, `dueno_id`, `clinica_id`, `nombre` (no vacío), `especie` (texto libre en BD), `raza`, `fecha_nacimiento` (nullable), `foto_path` (ruta en el bucket privado `mascota-fotos`, nunca una URL firmada), `created_at`.

- FK compuesta `mascotas_dueno_misma_clinica_fkey (dueno_id, clinica_id) -> clientes(id, clinica_id)` on delete cascade; `unique (id, clinica_id)`. [DB]
- Mapeo a enum `Especie` (`especieDesdeTexto`) y fecha no futura: [App] (`mascota.dart`, `formato.dart`). La BD acepta cualquier texto de especie.
- Storage `mascota-fotos`: políticas por carpeta = `mi_clinica_id()`. [DB]
- RPCs atómicas: `registrar_cliente_con_mascota`, `registrar_mascota` (security invoker). [DB]

**mascota_pesos**: `id`, `mascota_id` (cascade), `peso_kg numeric(6,2)` (> 0), `registrado_en`, `created_at`. Append-only: sin update/delete. [DB] El rango `0 < peso < 1000` y el formato con coma: [App] (`parsearPeso`).

## 5. consultas

Historia clínica. Columnas: `id`, `mascota_id` (cascade), `veterinario_id` (FK a `auth.users`, on delete cascade), `fecha`, `anamnesis`, `peso_kg`, `temperatura_c`, `frecuencia_cardiaca`, `frecuencia_respiratoria`, `mucosas`, `diagnostico`, `tratamiento`, `evolucion`, `cita_id` (nullable, on delete set null), `created_at`.

- `diagnostico` y `tratamiento` obligatorios y no vacíos. [DB]
- Examen físico opcional; si viene, los numéricos deben ser > 0. [DB] Rangos máximos y mensajes: [App] (`parsearNumeroPositivo`).
- Solo-append: sin update/delete, ni para el autor; una corrección es una fila nueva sin vínculo formal (Fase 3, D-01). [DB]
- `veterinario_id` debe ser el usuario que inserta. [DB]
- `cita_id` opcional; única por `(cita_id, mascota_id)` cuando no es null (índice parcial). [DB]
- Si trae `cita_id`, la mascota debe estar en `cita_mascotas` de esa cita, de la misma clínica, y la cita en `pendiente`/`confirmada`/`completada`; no recibe consultas una cita `cancelada`, `no_asistio` o `solicitada`. [DB]
- `registrar_consulta(p_cita_id, ...)` (security invoker) guarda consulta y peso en una sola transacción (D-02): el peso también alimenta `mascota_pesos`. [DB]

## 6. citas y cita_mascotas

**citas**: `id`, `clinica_id`, `cliente_id`, `veterinario_id`, `fecha_hora timestamptz`, `duracion_min` (5 a 480, default 30), `modalidad` (`consultorio` | `domicilio`, default `consultorio`), `direccion`, `motivo` (no vacío, default `Consulta general`), `notas`, `estado` (default `pendiente`), `recordatorio_enviado_at` (nullable), `created_at`, `updated_at`.

- `estado` en: `solicitada`, `pendiente`, `confirmada`, `completada`, `cancelada`, `no_asistio`. `solicitada` solo la crea `solicitar_cita` (Fase 9, sección 12); la app trata un valor desconocido o `solicitada` como pendiente (`EstadoCita.desdeValor`), por eso las lecturas de agenda la excluyen en SQL. [DB]/[App]
- Columnas de solicitud (Fase 9, nulas en las citas del veterinario): `solicitada_por` (FK a `perfiles`, on delete set null), `franja_preferida` (`manana` | `tarde`), `motivo_rechazo` (≤ 200). Índice parcial `citas_solicitadas_idx (clinica_id, created_at) where estado = 'solicitada'`. [DB]
- `domicilio` exige `direccion` no vacía (`citas_domicilio_requiere_direccion`). [DB]
- FK compuesta `(cliente_id, clinica_id) -> clientes` on delete cascade (borrar cliente borra sus citas). `veterinario_id -> auth.users` on delete **restrict**: no se puede borrar un veterinario con citas. [DB]
- Insert directo solo en `pendiente`/`confirmada`, con `veterinario_id = auth.uid()`. Sin política delete: cancelar es cambiar el estado. [DB]
- Trigger `citas_validar_update` (BEFORE UPDATE, aplica también a las RPC):
  - `cliente_id`, `clinica_id` y `veterinario_id` son inmutables.
  - Fecha, duración, modalidad, dirección, motivo y notas solo se editan si la cita estaba `solicitada`/`pendiente`/`confirmada`.
  - `recordatorio_enviado_at` se puede marcar o desmarcar siempre.
  - Transiciones permitidas: `solicitada -> pendiente|confirmada|cancelada`; `pendiente -> confirmada|completada|cancelada|no_asistio`; `confirmada -> pendiente|completada|cancelada|no_asistio`; `cancelada|no_asistio -> pendiente` (Reabrir, siempre).
  - Solo dentro de 10 minutos desde `old.updated_at` ("Deshacer"): `cancelada|no_asistio -> confirmada` y `completada -> pendiente|confirmada`.
  - Nunca: volver a `solicitada`, ni `cancelada|no_asistio -> completada`, ni terminal a terminal.
  - Fase 9: `solicitada_por` y `franja_preferida` son inmutables (salvo el `set null` de la FK al borrar el perfil); `motivo_rechazo` solo se registra en la transición `solicitada -> cancelada`.
- **Solapes**: sin exclusion constraint. Dos citas pueden cruzarse; la app solo **avisa sin bloquear** (Fase 4, D-09/D-10) con `cita_solapes.dart`. [App]
- `crear_cita` y `actualizar_cita` (security invoker) manejan la cita y sus mascotas en una transacción. [DB]
- Recordatorios locales (`flutter_local_notifications`) y mensaje de WhatsApp: [App].

**cita_mascotas**: PK `(cita_id, mascota_id)` más `clinica_id`; FKs compuestas a `citas` y `mascotas` (cascade). Una cita cubre varias mascotas del mismo cliente (D-03). [DB]

- Insert directo: la mascota debe ser del cliente de la cita, misma clínica, y la cita `pendiente`/`confirmada`. Sin update; delete solo veterinario de la clínica. [DB]

## 7. RLS en resumen

- Helpers `security definer`: `mi_perfil()`, `es_veterinario()`, `mi_clinica_id()`; `execute` revocado a `anon`/`public` y concedido a `authenticated`. [DB]
- Todas las políticas son `to authenticated` y combinan `es_veterinario()` con `clinica_id = mi_clinica_id()` (o un `exists` sobre la mascota/cita padre).
- El rol CLIENTE sigue **sin políticas** sobre las tablas de la clínica (`clinicas`, `clientes`, `mascotas`, `citas`, `cita_mascotas`, `dosis_aplicadas`): todo lo que ve o escribe pasa por RPCs `security definer` que validan `es_cliente()` y filtran por `clientes.perfiles_id = auth.uid()` (sección 12). Sus únicas políticas directas son las de `resenas` y la de lectura de logos en Storage.
- Cada cambio de RLS lleva checks en `supabase/tests/rls_smoke_test.sql`.

## 8. Planeado (sin columnas definidas)

No existen tablas ni columnas para esto en `schema.sql`; no inventes columnas al diseñarlas, defínelas en la fase correspondiente con `vetapp-supabase`.

- Vacunas y desparasitación: Fase 5 (ya implementado).
- Directorio, vinculación, solicitudes y reseñas: implementados en la Fase 9 (sección 12). Diferido: reseñar "solo con cita real" en la clínica, moderación de reseñas y desvinculación desde el lado del veterinario.



## 9. productos y movimientos_inventario (Fase 6)

**productos**: `clinica_id`, `nombre` (1-80, único por clínica entre activos, sin distinguir mayúsculas), `categoria` (`medicamento`/`insumo`/`alimento`/`otro`), `unidad` (`unidad`/`tableta`/`frasco`/`ml`/`dosis`/`caja`/`kg`), `cantidad int` (0..1.000.000, nunca negativa), `minimo int` (default 2), `vencimiento date?`, `precio_venta_cop int?`, `costo_cop int?` (enteros COP, sin decimales), `creado_por`, `archivado_at`/`archivado_por` (archivar = borrado lógico). [DB]

- "Bajo" significa `cantidad < minimo`, estricto; nunca `<=`. [App + RPC `inventario_resumen`]
- `cantidad` solo cambia vía `mover_stock`; `actualizar_producto` no la toca. [DB]
- `minimo`, precios y archivar son solo del admin de la clínica (`es_admin_clinica()`). [DB]

**movimientos_inventario** (append-only): `producto_id`, `delta` (≠ 0), `cantidad_resultante` (≥ 0), `motivo` (`compra`/`uso`/`vencido_danado`/`conteo`/`alta`/`venta`/`dosis`/`deshacer`), `origen` (`alta`/`ajuste`/`dosis`/`factura`; `ref_id` reservado para las fases 5/7), `nota?` (≤ 120), `deshace_id?` (único: un movimiento se deshace una sola vez), `veterinario_id`. Sin update ni delete para nadie. [DB]

RPCs (únicas vías de escritura; el cliente nunca hace insert/update/delete sobre estas tablas): `crear_producto`, `actualizar_producto`, `archivar_producto`, `mover_stock` y `inventario_resumen`.

- `mover_stock` bloquea la fila con `for update` y rechaza un stock negativo.
- Códigos de error: `IN001` (stock insuficiente), `IN002` (producto no disponible o archivado) e `IN003` (ya deshecho). La capa de datos los traduce a `InventarioFailure`.
- `guard_solo_lectura` (plan vencido) cubre ambas tablas, que suman 9 tablas protegidas en total.

## 10. cobros, cobro_items, clinica_servicios, cobro_contadores (Fase 7)

Hay dos documentos en la tabla `cobros` (columna `tipo`): **cotización** (`abierta`, `convertida`, `anulada`) y **cuenta de cobro** (`pendiente`, `pagada`, `anulada`). La palabra "factura" no aparece nunca en la UI, el PDF ni WhatsApp (D-01). Su único uso es el origen interno `'factura'` de `movimientos_inventario` (constante `kOrigenCobro`). [DB + App]

**Numeración e idempotencia:**
- Numeración sin huecos por clínica y tipo: `cobro_contadores` (`insert … on conflict do update`) va en el mismo sub-bloque que el encabezado, los ítems y el stock. Nunca un `SEQUENCE`. El número visible es `CC-0012` / `COT-0004` (`_numero_cobro`). [DB]
- `clave_idempotencia` (uuid generado en el cliente) es única por clínica. El reintento devuelve el mismo id y número con `ya_existia = true` y no vuelve a mover stock (D-21). [DB]

**Contenido del documento:**
- `cobro_items` guarda copias de la descripción y el precio. El precio por línea no cambia el precio base (D-07). [DB]
- `cobros` guarda copias del nombre y la cédula del cliente y del nombre de la mascota. Las FK a cliente, mascota, cita y consulta usan `on delete set null`, así que borrar un cliente nunca borra un documento. [DB]
- Hay una sola cuenta de cobro no anulada por cita o consulta: índices parciales y el error `BC003`. [DB]

**Stock:**
- Emitir una CC descuenta stock con el helper privado `_aplicar_movimiento_stock` (origen `factura`, `ref_id` = la CC, motivo `venta`). Si no alcanza el stock, toda la CC falla con `IN001` y no se consume número. [DB]
- Anular revierte los movimientos del libro (motivo `deshacer` + `deshace_id`), aunque el producto se haya archivado. `mover_stock` sigue aceptando solo `ajuste` (WR-04). [DB]

**Estados y permisos:**
- La cuenta de cobro es de solo inserción: no se edita; se anula con motivo y se reemite. La cotización se edita mientras está abierta y se convierte en CC con un toque (`p_cotizacion_id`). [DB]
- Pago: cambia a `pagada` con el método (`efectivo`/`nequi`/`daviplata`/`transferencia`/`tarjeta`/`otro`) y una fecha entre la emisión y hoy. No hay pagos parciales. [DB]
- Anular: solo el admin o quien emitió el documento. Los servicios guardados los edita solo el admin. Los colegas en solo lectura quedan bloqueados por `guard_solo_lectura`, que cubre 13 tablas (`LP004`). [DB]

**RPC (todas `security definer` con validación de clínica):**
- `crear_cuenta_cobro`, `crear_cotizacion`, `editar_cotizacion`, `marcar_cobro_pagado` y `anular_cobro`;
- `cobros_resumen` (cobrado este mes / por cobrar);
- `cobro_para_pdf` (sin teléfono del cliente ni clave, y logo según el plan);
- `guardar_servicio` y `archivar_servicio`;
- `actualizar_clinica` con `p_nit` (6 argumentos).

Las 4 tablas no reciben escrituras directas, y `cobro_contadores` ni siquiera se puede leer. [DB]

**PostgREST:** un embed de `cobros` hacia sí mismo usa la columna como hint (`cobros!convertida_en_id`). El hint por nombre de constraint da 400 PGRST200 en vivo. [App]

## 11. Inicio: inicio_resumen y próximas citas (Fase 8)

No hay tablas nuevas. Inicio lee dos cosas:

**`inicio_resumen()`** devuelve una fila `(consultas_mes int, ingresos_mes bigint, pacientes_nuevos_mes int)`:
- `security definer set search_path = public`, `stable`, `execute` revocado a `anon`/`public` y concedido a `authenticated`. [DB]
- Guarda de clínica: si `es_veterinario()` es falso o `mi_clinica_id()` es nulo, falla con `insufficient_privilege`. [DB]
- `consultas` no tiene `clinica_id` y el definer salta la RLS, así que se cuentan con `join mascotas m on m.id = c.mascota_id where m.clinica_id = mi clínica`. [DB]
- Mes calendario de Bogotá: `_hoy_bogota()` da el día; los límites son `timestamptz` de inicio de mes a inicio del mes siguiente (`at time zone 'America/Bogota'`), sargables (la columna nunca se castea). El smoke T33..T40 prueba el borde de las 00:00. [DB]
- `ingresos_mes` copia a propósito el predicado de `cobros_resumen` ("Cobrado este mes": cuentas de cobro `pagada` con `pagada_el` entre el primer día del mes y hoy); el smoke verifica la paridad. `cobros_resumen` no cambia. [DB]
- `pacientes_nuevos_mes`: mascotas de la clínica con `created_at` dentro del mes. [DB]
- Leer nunca se bloquea: no llama `puede_escribir()`, así que un colega en solo lectura ve las cifras. [DB]
- El cliente nunca agrega cifras: `SupabaseInicioRepository.resumen()` muestra la fila tal cual; una respuesta vacía son tres ceros. [App]

**Próximas citas** (`SupabaseCitaRepository.proximas`): `citas` con `estado in (pendiente, confirmada)`, `fecha_hora >= ahora` (reloj de `clockProvider`), orden ascendente explícito, `limit 5`. La RLS de `citas` acota la clínica; el cliente no filtra por tenant. Los errores de red se relanzan y el provider los traduce a `InicioFailure(sinConexion: true)`. [App + RLS]

**Refresco:** `inicioRevisionProvider` (`core/data/inicio_revision.dart`) es un contador que las features incrementan después de escribir citas, consultas, cobros o altas de mascota (en un `finally`, así sube también si la escritura falla). Inicio lo observa junto con el regreso a primer plano y el pull-to-refresh; no hay polling. [App]

## 12. Directorio, reseñas, vinculación y solicitudes de cita (Fase 9)

El CLIENTE (dueño con cuenta) explora el directorio, reseña, se vincula con el código de su clínica y solicita citas. Regla general: **toda función definer valida el rol y filtra por `auth.uid()`**, devuelve columnas en lista blanca (nunca la fila completa de `clinicas`: ni NIT, ni plan, ni datos de otros clientes) y tiene `execute` revocado a `anon`/`public` y concedido a `authenticated`. Sin límite de plan para directorio, reseñas ni solicitudes (D-15). Smoke T41..T66. [DB]

**Helpers:**
- `es_cliente()` (definer): `rol = 'CLIENTE'` del llamador (no `not es_veterinario()`, que sería verdadero para un veterinario retirado). [DB]
- `_clinica_en_directorio(p_clinica)` (definer): la clínica tiene `visible_en_directorio` y al menos un VETERINARIO activo. [DB]

**resenas**: `id`, `clinica_id` (cascade), `autor_id` (FK a `perfiles`, cascade), `estrellas smallint` (1..5), `comentario` (nullable, ≤ 500), `created_at`, `updated_at` (trigger `tocar_updated_at`). [DB]
- Una reseña por cliente y clínica: `unique (clinica_id, autor_id)` (REV-02). [DB]
- RLS: `select` para todo `authenticated`; `insert` solo si `autor_id = auth.uid()`, `es_cliente()` y `_clinica_en_directorio(clinica_id)`; `update`/`delete` solo el autor CLIENTE. La clínica no borra ni responde en v1. [DB]
- Grants por columna: `select, insert, delete` y `update (estrellas, comentario)` únicamente; el autor no puede mover la reseña de clínica ni cambiar el autor. Nada para `anon`. [DB]
- El autor se muestra como "Nombre I." (`_nombre_corto`, fallback `Cliente`); las RPC nunca devuelven `autor_id`. [DB]
- El promedio se calcula en un solo lugar, `round(avg(estrellas), 1)` en SQL (REV-05). **El cliente nunca promedia** (lección CR-01). [DB + App]

**vinculacion_intentos**: `id` (identity), `perfil_id` (cascade), `exito`, `created_at`. RLS activa sin políticas y todo revocado a `anon`/`authenticated`: solo la RPC la lee y escribe. Se limpian las filas de más de 7 días dentro de la RPC (sin cron). [DB]

**RPCs de la Fase 9 y su guarda:**
- `directorio_clinicas()` (definer, `stable`): clínicas con `auth.uid()` no nulo y `_clinica_en_directorio`; devuelve `id, nombre, ciudad, direccion, telefono, horario, logo_path, calificacion, num_resenas`. `logo_path` solo si `_plan_efectivo(...).logo_permitido`. [DB]
- `directorio_clinica(p_id)` (definer): `null` si no hay sesión o la clínica no está en el directorio; si no, la ficha en lista blanca más `vinculado` (existe `clientes` con `perfiles_id = auth.uid()`), `mi_resena` y `resenas_recientes` (de otros autores). [DB]
- `resenas_clinica(p_clinica, p_antes, p_antes_id, p_limite)` (definer, `stable`): paginación por cursor `(updated_at desc, id desc)`, límite 1..50 (default 20); vacío si la clínica no está en el directorio; columna `es_mia`. [DB]
- `guardar_resena(p_clinica_id, p_estrellas, p_comentario)` (**security invoker**): upsert `on conflict (clinica_id, autor_id)`; la RLS de `resenas` aplica adentro. [DB]
- `logo_visible_para_mi(p_name)` (definer): verdadero solo si `p_name` es **exactamente** el `logo_path` vigente de una clínica cuyo plan permite logo y que está en el directorio o vinculada al llamador. Lo usa la política `clinica_logos_directorio_select` de Storage; el bucket sigue privado. [DB]
- `vincular_cliente(p_codigo)` (definer, `volatile`): **la única excepción que lanza es la guarda de rol** (`insufficient_privilege` si no hay sesión o no es CLIENTE). Después toma `pg_advisory_xact_lock` por perfil, cuenta fallos de la última hora y **nunca hace raise** (un raise revertiría el registro del intento): con 5 fallos devuelve `{ok:false, motivo:'bloqueado'}`; código vencido, usado, inexistente o ya vinculado dan el mismo `{ok:false, motivo:'invalido', intentos_restantes}` (sin oráculo); el éxito devuelve `{ok:true, clinica:{id,nombre}, mascotas:n}`. El código se consume en la misma sentencia que vincula. Sin conexión no cuenta como intento (`esErrorDeRed` en el repositorio, lección WR-01). [DB + App]
- `mis_mascotas()` (definer): agrupado por clínica vinculada; cada subconsulta filtra por `clientes.perfiles_id = auth.uid()`. Sin notas, email, cédula, consultas ni cobros. Citas: futuras `solicitada|pendiente|confirmada` y solicitudes rechazadas de los últimos 7 días, hasta 5 por clínica. [DB]
- `carne_de_mascota(p_mascota_id)` (definer): rama del veterinario sin cambios; rama `es_cliente()` solo para mascotas de sus registros vinculados, sin `foto_path` y con `motivo_anulacion` vacío. [DB]
- `solicitar_cita(p_mascota_id, p_fecha, p_franja, p_motivo)` (definer): guarda `es_cliente()`; la clínica y el cliente salen de la mascota del llamador (`cl.perfiles_id = auth.uid()`), nunca de un parámetro. Fecha entre hoy y 60 días, franja `manana|tarde`, motivo ≤ 200, clínica en el directorio, máximo 3 solicitudes abiertas por dueño y clínica (serializado). Inserta la cita en `solicitada` con `fecha_hora` marcador en Bogotá (09:00 mañana, 14:00 tarde). [DB]
- `actualizar_clinica(...)` (8 argumentos, admin): agrega `p_visible_en_directorio` y `p_horario`. [DB]

**Ciclo de vida de `solicitada`:** la crea solo `solicitar_cita`; el veterinario de la clínica la **acepta** (`-> pendiente|confirmada`, fijando la hora real) o la **rechaza** (`-> cancelada` con `motivo_rechazo` opcional) por **update directo** sobre `citas` (`citas_update` + `citas_validar_update` endurecido + `guard_solo_lectura`), con guarda `.eq('estado', 'solicitada')` en `SupabaseCitaRepository.aceptarSolicitud`/`rechazarSolicitud` y candado de escritura (`ControlEscritura` + `asegurarEscritura`). `retirar_miembro` también cancela las solicitudes del retirado. `SupabaseCitaRepository.entre()` y `proximas` **excluyen** `solicitada` en SQL (`.neq('estado', 'solicitada')`); las solicitudes se listan aparte (`/agenda/solicitudes`). `CitaActions` invalida en un `finally` al aceptar o rechazar (WR-03). [DB + App]
