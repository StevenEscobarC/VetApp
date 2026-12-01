# 08 QA Report (plan 08-16 Task 1, flujos F1..F7, F9, F10)

- Fase: 08 Dashboard y diseño visual, plan 08-16 Task 1
- Fecha: 2026-11-17 / 2026-11-18 (la sesión cruzó la medianoche de Bogotá; el emulador estaba en GMT y se puso en America/Bogota durante la QA)
- Dispositivo: AVD Pixel_9_API_35 (emulator-5554), Android 15, con el servicio TalkBack del emulador activo
- Build: debug de master (`9adf01e`), `flutter run -d emulator-5554 --dart-define-from-file=dart_define.json`, contra el proyecto Supabase vivo (la base ya tiene `inicio_resumen()`)
- Cuentas QA nuevas, todas con datos falsos y la misma contraseña de prueba (guardada solo en el scratchpad de la sesión, no aquí):
  - Admin: `qa.vet80.admin@example.com`, nombre "QA Admin Ocho", clínica **"QA Clinica 80"** (Bogota)
  - Colega (F8, ya unido por código de invitación, sin sesión abierta): `qa.vet80.colega@example.com`, nombre "QA Colega Ocho"
  - Cliente (F9, home de cliente): `qa.vet80.cliente@example.com`, nombre "QA Cliente Ocho"
- No se tocó la clínica del usuario ni ninguna credencial existente. Los teléfonos tecleados son ficticios de la convención de QA (no se anotan aquí).
- Capturas: `.planning/phases/08-dashboard-y-dise-o-visual/qa/08-F<n>-<slug>-<claro|oscuro>.png` (62 archivos, 28 en oscuro)

## Resumen

| Flujo | Fuente | Resultado |
|-------|--------|-----------|
| F1 Inicio de clínica nueva (DASH-01, D-01, D-12) | 08-16-PLAN Task 1 | PASS |
| F2 Métricas, Ingresos = Cobros, navegación (D-03, D-04) | 08-16-PLAN Task 1 | PASS |
| F3 Próximas citas con separadores y chips (DASH-02, D-07, D-08) | 08-16-PLAN Task 1 | PASS (observación: el Atrás del detalle cae en Agenda) |
| F4 Accesos rápidos (DASH-03, D-10, D-13) | 08-16-PLAN Task 1 | PASS |
| F5 Cancelar cita y reanudar (D-13) | 08-16-PLAN Task 1 | PASS (la relectura al reanudar no es distinguible a simple vista) |
| F6 Sin conexión (D-14) | 08-16-PLAN Task 1 | PASS tras re-QA (08-20 R6a-R6d; el FAIL original queda cerrado por 08-17/08-21; observaciones abiertas en el re-QA) |
| F7 Modo oscuro de Inicio (D-18, DASH-04) | 08-16-PLAN Task 1 | PASS con avisos de contraste (tarjeta de error no verificable por F6) |
| F8 Colega de solo lectura (D-06, D-11) | 08-16-PLAN Task 2 | BLOCKED (código de invitación 8BB4-R5XU rechazado: "no es válido o ya venció"; ver sección F8) |
| F9 Barrido DASH-04 claro y oscuro | 08-16-PLAN Task 1 | PASS tras re-QA (08-20 R9; el FAIL original queda cerrado por 08-18/08-19) |
| F10 Vocabulario sin "Factura" ni "Próximamente" | 08-16-PLAN Task 1 | PASS |

## F1 PASS

Tras registrarse como veterinario con clínica nueva, Inicio muestra (árbol): `Hola, QA Admin Ocho. QA Clinica 80`, `Consultas del mes: 0`, `Ingresos del mes: $ 0. Abre Cobros`, `Pacientes nuevos del mes: 0. Abre Pacientes`, `Accesos rápidos` con `Nuevo paciente`, `Nueva cita`, `Nueva cuenta de cobro`, `Vacunar`, `Próximas citas` + `Ver agenda` y `No tienes citas próximas.` con `Agendar cita`. Los atajos se leen "Paciente / Cita / Cobro / Vacunar". Un grep del árbol por `sincroniz|notific|campana|factura|próximamente` da 0 resultados: no hay AppTopBar, "Sincronizado" ni campana. Saludo en Caprasimo, cifras en terracota, fondo crema.
Evidencia: `qa/08-F1-inicio-vacio-claro.png`.

## F2 PASS

Se crearon 2 pacientes con el formulario combinado (QA Lote 80A y 80B, dueños "QA Dueno Uno" y "QA Dueno Dos"), 1 consulta ("Chequeo QA" en QA Lote 80A), y una cuenta de cobro CC-0001 por $ 50.000 (línea "Otro" "Consulta QA") marcada como pagada en efectivo. Al volver a Inicio, y de nuevo con pull-to-refresh:
- Inicio: `Consultas del mes: 1`, `Ingresos del mes: $ 50.000`, `Pacientes nuevos del mes: 2`.
- Cobros: `Cobrado este mes, 50.000 pesos. Por cobrar, 0 pesos, Nada pendiente.`
- Valor lado a lado: Inicio **$ 50.000** = Cobros **50.000 pesos**.
- Ingresos abre Cobros (con la lista `Cuenta de cobro CC-0001 ... Pagada`), Atrás vuelve a Inicio. Pacientes nuevos abre la pestaña Pacientes. Consultas no hace nada.
Evidencia: `qa/08-F2-inicio-metricas-claro.png`, `qa/08-F2-cobros-cobrado-claro.png`.

## F3 PASS

Se crearon 3 citas (reloj en Bogotá, pasada la medianoche del 18/11): hoy 6:00 a. m. (Pendiente, QA Lote 80A), mañana jue 19/11 8:00 a. m. (Confirmada, QA Lote 80B) y en 3 días sáb 21/11 8:00 a. m. (Pendiente, QA Lote 80A). Inicio las lista con los separadores `Hoy, mié 18/11`, `Mañana, jue 19/11` y `sáb 21/11`, con chips Pendiente (reloj, ámbar) y Confirmada (check, verde). Cada fila dice en el árbol "{hora}, {mascota}, {motivo}, {cliente}, {estado}, Dr(a). QA Admin Ocho. Abre el detalle de la cita". Tocar una fila abre el detalle (`Cita`, `sáb 21/11/2026 · 8:00 – 8:30 a. m.`, `Pendiente`). `Ver agenda` abre la pestaña Agenda.
Observación (no es fallo): desde Inicio, el Atrás del detalle de la cita cae en la pestaña Agenda, no en Inicio (la ruta de detalle vive en la rama Agenda, D-08 la define como `/agenda/...`). El título de la primera fila se recorta ("QA Lote 80A · Consult…").
Evidencia: `qa/08-F3-inicio-citas-claro.png`, `qa/08-F3-inicio-citas-abajo-claro.png`, `qa/08-F3-detalle-cita-claro.png`, `qa/08-F3-agenda-hoy-claro.png`.

## F4 PASS

- Paciente: formulario combinado cliente + mascota (`Nuevo cliente`, `Datos del dueño`, `Datos de la mascota`, `Guardar cliente y mascota`). Al guardar, el Atrás cae en Inicio y `Pacientes nuevos del mes` pasó de 0 a 1 (y de 1 a 2 con el segundo) sin hacer pull (D-13). Evidencia: `qa/08-F4-form-paciente-claro.png`.
- Cita: abre `Nueva cita` (Cliente, Mascotas, Motivo, Duración, Cuándo).
- Cobro: abre `Nueva cuenta de cobro`, el atajo dice "Cobro". Tras emitir, el Atrás cae en Inicio con los números ya actualizados. Evidencia: `qa/08-F4-form-cobro-claro.png`.
- Vacunar: `¿A quién vacuna?` con buscador y la lista de pacientes. Evidencia: `qa/08-F4-vacunar-oscuro.png`.

## F5 PASS

Se canceló la cita del sáb 21/11 desde su detalle (diálogo `¿Cancelar esta cita?` > `Cancelar cita`, el detalle pasa a `Cancelada`). Al volver a Inicio por la pestaña, la fila de `sáb 21/11` ya no está (quedan Hoy y Mañana) sin pull. Reanudar (HOME y relanzar con monkey): la app vuelve con la sesión, Inicio con 2 filas de citas y las tres métricas. Con datos sin cambios no se puede distinguir visualmente la relectura al reanudar; no se cambió nada por fuera de la app.
Evidencia: `qa/08-F9-cita-cancelar-dialogo-claro.png` (diálogo), conteo de filas en el árbol (2 `Abre el detalle`).

## F6 FAIL

Pasos: Inicio con datos, modo avión activado (`cmd connectivity airplane-mode enable`, `airplane_mode_on=1`, `ping` "Network is unreachable"), pull-to-refresh en Inicio. Esperado (D-14): los bloques propios de Inicio muestran `Sin conexión. Inténtalo de nuevo cuando tengas señal.` con `Reintentar`, y la cabecera y los accesos rápidos se quedan. Observado: tras unos segundos la app **cierra la sesión y muestra la pantalla de inicio de sesión** (`Bienvenido a VetApp`). Log de Flutter: `supabase.auth: INFO: Signing out user with scope: local` justo al hacer el pull. Al apagar el modo avión hubo que iniciar sesión de nuevo (la cuenta de QA entró bien).
Causa probable: el pull llama a `_invalidarAlertas()` que invalida `authProfileProvider` (`lib/features/home/presentation/screens/inicio_screen.dart:59`); la relectura del perfil falla por red y `_profileFor` convierte CUALQUIER error en `AuthFailure('No encontramos tu perfil...')` (`lib/features/auth/data/repositories/supabase_auth_repository.dart:152-153`); el notifier captura `AuthFailure` y hace `repo.signOut()` (`lib/features/auth/presentation/providers/auth_providers.dart:49-52`). Así `_ErrorPerfil(sinConexion: ...)` de Inicio nunca se alcanza sin conexión. Lo mismo ocurriría al reanudar la app (`AppLifecycleListener(onResume: ref.invalidateSelf)`, `auth_providers.dart:38`) sin señal; no se probó para no perder la sesión otra vez.
Parte no verificable (BLOCKED por este fallo): el texto de error por bloque con la cabecera visible, `Reintentar` y la recuperación al apagar el modo avión.
Evidencia: `qa/08-F6-sin-conexion-claro.png`, `qa/08-F6-login-tras-pull-offline-claro.png`, línea de log citada arriba.
Recomendación: `/gsd-plan-phase 8 --gaps` (distinguir error de red de perfil inexistente en `_profileFor` y no cerrar sesión por errores de red; luego repetir F6).

## F7 PASS (con avisos de contraste)

Modo oscuro (`cmd uimode night yes`): Inicio vacío, con métricas y con citas. Fondo oscuro cálido, saludo en Caprasimo crema, tarjetas de métricas con cifras en terracota (`$ 50.000`, `1`, `2`), accesos rápidos con sus 4 círculos (terracota, verde, gris cálido, café), filas de cita con avatar verde, chip Pendiente ámbar y Confirmada verde, estado vacío con icono. Todo legible.
Avisos (no bloquean): el texto del chip `Confirmada` (verde oliva sobre fondo oscuro) tiene poco contraste; los separadores `Hoy, mié 18/11` y el texto secundario son tenues pero legibles. La tarjeta de error en oscuro no se pudo ver porque F6 cierra la sesión.
Se volvió a modo claro (y al final a `night auto`).
Evidencia: `qa/08-F7-inicio-vacio-oscuro.png`, `qa/08-F7-inicio-metricas-oscuro.png`, `qa/08-F7-inicio-citas-oscuro.png`.

## F8 pendiente (Task 2)

Preparado, sin ejecutar: la clínica QA se llama **QA Clinica 80** y el colega `qa.vet80.colega@example.com` ya se unió con el código de invitación (el código se consumió; Equipo muestra 2 miembros). Para poder generar el código, la clínica QA activó "Prueba Clínica 30 días" desde Equipo con la app (no hubo SQL); Más muestra `Mi plan, Prueba Clínica · 30 días`. Falta, con la autorización del usuario, el cambio de plan de solo lectura y su restauración (Task 2). La sesión del colega no está abierta.

## F9 FAIL (modo oscuro)

Barrido en claro y oscuro (62 capturas). En claro todo coincide con la paleta terracota/crema, Caprasimo en títulos y Figtree en cuerpo, sin componentes M3 morados ni azules. En oscuro:

| Pantalla | Claro | Oscuro |
|----------|-------|--------|
| Agenda con tira de días | OK | OK |
| Cita: diálogo de cancelar | OK | OK |
| Cita nueva: interruptor y selector de fecha | OK | **FAIL**: los chips de Motivo y Duración sin seleccionar tienen fondo crema con texto claro (ilegible, `qa/08-F9-cita-form-oscuro.png`, `qa/08-F9-cita-form-abajo-oscuro.png`); el selector de fecha y el interruptor se ven bien |
| Recordatorios | OK | OK |
| Cobro nuevo y diálogo de descartar | OK | OK |
| Marcar como pagada (hoja) | OK | **FAIL**: los 6 métodos de pago (Efectivo, Nequi, Daviplata, Transferencia, Tarjeta, Otro) con texto casi invisible sobre crema (`qa/08-F9-marcar-pagada-oscuro.png`) |
| Servicios (hoja) | OK | OK |
| Inventario (ajuste rápido) y detalle de producto | OK | OK |
| Mi plan | OK | OK |
| Equipo y diálogos (revocar) | OK | **FAIL**: la tarjeta del código de invitación es crema con la etiqueta y el código `QJTX-EENF` casi invisibles (`qa/08-F9-equipo-oscuro.png`) |
| Tarjeta de dosis (carné) | OK | **FAIL**: el chip `Primera dosis` es texto claro sobre crema y `Aplicó: Dr(a)...` y el encabezado de clínica tienen poco contraste; el banner `Al día` es una barra crema (`qa/08-F9-dosis-oscuro.png`) |
| Login | OK | OK |
| Recuperar contraseña | OK | OK |
| Home de cliente | OK | OK |
| Snackbar | OK | OK (crema invertido) |
| Pacientes (fuera de la lista del plan, visto de paso) | OK | **FAIL**: los chips de filtro Todos/Perros/Gatos/Otros sin seleccionar, igual que arriba; texto secundario de la tarjeta muy tenue (`qa/08-F9-pacientes-oscuro.png`) |

Causa probable (los chips): `AppFilterChip` pinta el fondo no seleccionado con `AppColors.surface` (crema fijo) y deja el texto del tema (claro en oscuro): `lib/core/widgets/chips/app_filter_chip.dart:41` (y borde `:44`). Se usa en la hoja de pago (`lib/features/billing/presentation/widgets/marcar_pagada_sheet.dart:147`), el formulario de cita y los filtros de Pacientes. Tarjeta del código: `lib/features/team/presentation/widgets/invitacion_card.dart:110` (fondo crema fijo con estilos de texto del tema). Chip `Primera dosis`: carné de vacunación (`etiquetaDosis`, `lib/features/vaccination/domain/entities/carne.dart:90`, widget de la tarjeta de dosis).
No se pudo capturar el encabezado de Inventario "mientras carga" (carga instantánea). El banner de plan no aparece en Mi plan con la prueba activa. La tarjeta `Dosis registrada` del snackbar no se auto-descartó (ver observaciones).
Recomendación: `/gsd-plan-phase 8 --gaps` (varios fallos de contraste en oscuro con una causa común en `AppFilterChip`).

## F10 PASS

Se volcó el árbol (uiautomator) de Inicio, Pacientes, ficha de paciente, Clientes, cliente, Agenda, detalle de cita, formulario de cita, Más, Mi perfil, Datos de la clínica, Mi plan, Equipo, Recordatorios, Protocolos de vacunación, Inventario, Cobros, Servicios, formulario y detalle de cuenta de cobro, carné y formulario de dosis (1.320 líneas de árbol en total). Grep de `factura` (sin distinguir mayúsculas) y `próximamente`: 0 coincidencias. El atajo de Inicio dice "Cobro" y los documentos dicen "Cuenta de cobro".

## Observaciones fuera de los flujos

- Los snackbars con acción (`Consulta guardada` + Cobrar, `Cita confirmada` + Deshacer, `Cita cancelada` + Deshacer, `Dosis registrada` + Compartir carné) no se cierran solos en este emulador (tiene TalkBack activo, que hace que Flutter no los descarte por tiempo) y llegaron a tapar el botón `Emitir cuenta de cobro` y `Guardar cita`; se cierran deslizando hacia abajo. Probablemente es del entorno de QA (accesibilidad activa), pero conviene confirmarlo en un teléfono real sin TalkBack.
- En el formulario de cita, el primer valor de hora sugerido es la primera hora libre; a las 23:16 de Bogotá no hay huecos y el selector queda en 10:00 p. m. con `No hay huecos libres este día; elige la hora u otro día.` y Guardar deshabilitado (comportamiento correcto). Por eso la cita "de hoy más tarde" se creó pasada la medianoche.
- Al guardar una consulta, la fecha mostró 18/11/2026 mientras el reloj del emulador estaba en GMT (zona aún sin cambiar); el resto de la QA se hizo con la zona America/Bogota.
- Una vez, tras mostrar el diálogo `¿Descartar este cobro?` con el teclado cerrado y tocar "Seguir editando", el precio de la línea apareció vacío; no se pudo reproducir (la segunda vez conservó `50.000`). Probablemente fue un toque sobre el snackbar persistente.

## Cambios al dispositivo

- Zona horaria: `auto_time_zone` 0 y `America/Bogota` durante la QA; **restaurado** (`auto_time_zone` 1 y `GMT`, verificado con `date`).
- Modo oscuro: `cmd uimode night yes/no` durante la QA; **restaurado** a `night auto`.
- Modo avión: activado en F6; **desactivado** (`airplane_mode_on` = 0).
- Permisos: sin cambios. `pm clear`: no se usó. Se cerró y se abrió sesión varias veces (cuentas QA); sesión final: Admin QA, en Más.
- Archivos: el helper de volcado y la contraseña de prueba están en el scratchpad de la sesión, fuera del repositorio.

## Datos creados en el proyecto vivo

Clínica "QA Clinica 80" (plan Prueba Pro, luego Prueba Clínica 30 días activada desde la app), 3 cuentas QA, 2 clientes, 2 pacientes, 1 consulta, 1 dosis de antirrábica, CC-0001 (pagada, efectivo) y CC-0002 (pendiente, $ 30.000), 1 producto "Amoxicilina QA80", 3 citas (1 hoy pendiente, 1 mañana confirmada, 1 cancelada), 1 código de invitación consumido.

## Para el orquestador

- Clínica QA: `QA Clinica 80`; colega para F8: `qa.vet80.colega@example.com`; admin: `qa.vet80.admin@example.com`; cliente: `qa.vet80.cliente@example.com`. Contraseña de prueba solo en el scratchpad de la sesión.
- F1..F5, F7 y F10 PASS; **F6 FAIL** (cierra sesión sin conexión) y **F9 FAIL en oscuro**. Esos dos son gaps para `/gsd-plan-phase 8 --gaps`; Task 2 (F8) sigue pendiente y no debería marcarse `QA: PASS` hasta cerrar ambos.

## Re-QA gaps (08-17..08-19, más 08-21)

- Fecha: 2026-11-30 (noche en Bogotá; el emulador reporta GMT del 01/12). Plan 08-20 Task 1.
- Build: debug de master `a9225e1` (incluye 08-17, 08-18, 08-19 y 08-21), `flutter run -d emulator-5554 --dart-define-from-file=dart_define.json`. Tras reiniciar el emulador se reutilizó el mismo APK debug ya instalado (arranque con `monkey`, sin `flutter run`), por eso el tramo final no tiene log de Flutter; la ausencia de cierre de sesión se verificó con `adb logcat -d | grep -ci "signing out"` = 0 (tras `logcat -c` antes de cada prueba) y con el árbol de accesibilidad (no aparece `Bienvenido a VetApp` ni el login).
- Cuenta: se reutilizó la sesión existente del admin de "QA Clinica 80"; no hizo falta iniciar sesión ni registrar "QA Clinica 81". `pm clear`: no se usó.
- Datos nuevos (falsos): 1 cita de QA Lote 80A el mié 02/12/2026 a las 8:00 a. m., confirmada (para el chip 'Confirmada'); 1 código de invitación de Equipo de la clínica QA (un solo uso, vence en 72 h; aparece en `qa/08-R9-equipo-invitacion-*.png`). CC-0002 no se confirmó (la hoja de pago se cerró con Cancelar).
- Observación operativa: el emulador se colgó (el `screencap` dejó de responder, con la app cerca del 90 % de CPU, tras varios minutos con la red cortada); se reinició con arranque en frío del AVD. La sesión de la app se conservó. Por eso las capturas de R6a se rehicieron después.

### R6a pull sin conexión con datos en pantalla: PASS

Pasos: Inicio con datos (3 métricas y 1 cita próxima), modo avión activado (`cmd connectivity airplane-mode enable`), deslizar hacia abajo.
Esperado: se mantiene la sesión y las cifras; SnackBar `Sin conexión. Inténtalo de nuevo cuando tengas señal.`
Observado: aparece el indicador de refresco (`Actualizar` en el árbol) y, **unos 2 minutos después** (la petición sin red no falla de inmediato), el SnackBar con el texto exacto (nodo del árbol y captura). Cabecera `Hola, QA Admin Ocho`, accesos rápidos, `Consultas 1`, `Ingresos $ 50.000`, `Pacientes nuevos 2` y la cita 'Confirmada' siguen en pantalla; el login no aparece; `grep -ci "signing out"` en logcat = 0. El pull se repitió 3 veces con el mismo resultado (el SnackBar dura ~4 s; se capturó con un sondeo continuo del árbol).
Evidencia: `qa/08-R6a-pull-sin-conexion-claro.png` (SnackBar visible); `qa/08-R6a-pull-sin-conexion-oscuro.png` (mismo estado en oscuro, el SnackBar ya se había cerrado; muestra además la tarjeta de error del bloque `Vacunas pendientes` en oscuro, legible, que F7 no pudo ver).
Observaciones (no bloquean):
- El refresco sin red tarda ~2 min en rendirse (sin timeout corto en la petición); el usuario ve el spinner todo ese tiempo.
- El bloque `Vacunas pendientes` muestra el texto genérico `No pudimos cargar las vacunas.` con `Reintentar`, no el texto de sin conexión de D-14. El plan solo exigía ese texto en métricas y próximas citas; conviene unificarlo (candidato a gap menor).
- Las métricas y las próximas citas conservan sus datos (por diseño), así que en el dispositivo no se pudo ver su tarjeta `Reintentar`: el arranque sin red se queda en el error de perfil (R6c) y no llega a Inicio. El caso "bloque sin datos previos" solo lo cubren las pruebas de 08-21.

### R6b reanudar sin conexión: PASS

Pasos: con modo avión activo, HOME y relanzar la app (misma tarea).
Observado: vuelve a Inicio con la sesión (`Hola, QA Admin Ocho. QA Clinica 80`), cifras y cita intactas; sin login; 0 coincidencias de `signing out` en logcat. En la reanudación no aparece un mensaje nuevo (el refresco es silencioso con datos en pantalla; el aviso solo sale al deslizar, 08-21).
Evidencia: `qa/08-R6b-reanudar-sin-conexion-claro.png`.

### R6c arranque en frío sin conexión: PASS

Pasos: modo avión activo y arranque en frío (tras reiniciar el AVD, y de nuevo con `am force-stop` y lanzar).
Observado: no aparece el login; Inicio muestra la tarjeta de perfil con `Sin conexión. Inténtalo de nuevo cuando tengas señal.` y, mientras reintenta, un spinner en el botón; ~2 minutos después aparece el botón `Reintentar` (nodo `Reintentar` en el árbol). Barra de pestañas visible. logcat: 0 `signing out`.
Evidencia: `qa/08-R6c-arranque-en-frio-claro.png`, `qa/08-R6c-arranque-en-frio-oscuro.png` (legibles ambos).

### R6d recuperación: PASS

Pasos: modo avión desactivado y toque en `Reintentar` (desde el error de arranque en frío, en claro y en oscuro).
Observado: en pocos segundos vuelven `Hola, QA Admin Ocho`, las métricas y las citas, sin pedir login.
Evidencia: `qa/08-R6d-recuperacion-claro.png`, `qa/08-R6d-recuperacion-oscuro.png`.

### R9 barrido de contraste claro y oscuro: PASS

| Pantalla | Oscuro | Claro | Evidencia |
|----------|--------|-------|-----------|
| Cita nueva: chips Motivo y Duración (AppFilterChip) | PASS: no seleccionados con fondo oscuro y texto claro; seleccionados terracota | PASS (sin cambios) | `qa/08-R9-cita-form-oscuro.png`, `qa/08-R9-cita-form-claro.png` |
| Marcar como pagada (6 métodos, CC-0002, sin confirmar) | PASS: los 6 métodos legibles | PASS | `qa/08-R9-marcar-pagada-oscuro.png`, `qa/08-R9-marcar-pagada-claro.png` |
| Pacientes: filtros Todos/Perros/Gatos/Otros y tarjetas | PASS: filtros legibles; texto secundario de la tarjeta tenue pero legible | PASS | `qa/08-R9-pacientes-oscuro.png`, `qa/08-R9-pacientes-claro.png` |
| Equipo: tarjeta del código de invitación | PASS: etiqueta, código, vigencia y botones legibles sobre superficie oscura | PASS | `qa/08-R9-equipo-invitacion-oscuro.png`, `qa/08-R9-equipo-invitacion-claro.png` |
| Carné: tarjeta de dosis ('Primera dosis', 'Aplicó: Dr(a). QA Admin Ocho', línea de clínica, banner 'Al día') | PASS: todos legibles | PASS | `qa/08-R9-carne-dosis-oscuro.png`, `qa/08-R9-carne-dosis-claro.png` |
| Chip 'Confirmada' en Agenda e Inicio | PASS: borde y texto claros sobre la tarjeta oscura | PASS | `qa/08-R9-confirmada-agenda-oscuro.png`, `qa/08-R9-confirmada-inicio-oscuro.png` (y las `-claro`) |

Texto tenue, legible pero de bajo contraste (I-12, no bloquea): en Agenda oscuro `QA Dueno Uno · Consulta general` y la hora `8:00 a. m.` del carril; en la hoja de pago `CC-0002 · $ 30.000`.

### R3 Atrás desde una cita abierta en Inicio: decisión mantenida (no es fallo)

Pasos: Inicio, tocar la cita próxima (abre `Cita`), Atrás. Observado: cae en la pestaña Agenda (semana 30 nov - 6 dic). Se mantiene como decisión D-gap-03 (ver `08-VALIDATION.md`): el detalle vive en la rama Agenda y Inicio lo abre con `go` (`proximas_citas.dart:199`, 08-12/T-08-42); un `push` entre ramas del `StatefulShellRoute` dispara los asserts de duplicado y mover la ruta cambiaría el flujo de Agenda (D-19). El usuario ve la Agenda de ese día, coherente.
Evidencia: `qa/08-R3-detalle-desde-inicio-oscuro.png`, `qa/08-R3-atras-desde-inicio-oscuro.png`.

### Cambios al dispositivo (re-QA)

- Modo avión: activado en R6a-R6c; **desactivado** al final (`airplane_mode_on` = 0).
- Modo oscuro: `cmd uimode night yes/no` durante la prueba; **restaurado** a `night auto` (verificado con `cmd uimode night`).
- Zona horaria: sin cambios (`auto_time_zone` = 1). `pm clear`: no se usó. Permisos: sin cambios.
- Emulador: reiniciado (`adb reboot`, cierre forzado del proceso y arranque en frío) por el cuelgue descrito; la sesión de la app se conservó.
- Archivos: los ayudantes están en `/tmp` y el scratchpad, fuera del repositorio; no se imprimió `dart_define.json` ni claves.

## Resultado del re-QA

F6 y F9 pasan. Quedan F8 (08-16 Task 2) y la aprobación (Task 3). Observaciones sin gap bloqueante: refresco sin red de ~2 min sin timeout corto, bloque `Vacunas pendientes` con texto genérico en vez del de sin conexión, y texto tenue I-12.

QA: F8 pendiente (08-16 Task 2); F1-F7, F9, F10 PASS tras re-QA

## F8 - intento 2026-11-30 (BLOCKED)

- Pasos: cerré sesión del admin QA en el emulador; en Crear cuenta -> Veterinario -> "Tengo un código" rellené nombre "QA Colega Ochenta B", email `qa.vet80.colega2@example.com` (contraseña solo en el scratchpad), teléfono de prueba y el código `8BB4-R5XU` (visible en `qa/08-R9-equipo-invitacion-claro.png`, vencía 03/12/2026 10:24 p. m.).
- Observado: al pulsar Crear cuenta, el campo del código queda en rojo con "Ese código no es válido o ya venció. Pídele al administrador uno nuevo." La cuenta no se creó (la pantalla sigue en el formulario).
- Causa probable: el código es de un solo uso y ya lo consumió el colega original (QA Colega Ocho, que ya figura como miembro en la captura R9); no venció por fecha. Según el alcance autorizado no se generó otro código, no se resetearon contraseñas ni se tocó otra clínica.
- Evidencia: `qa/08-F8-codigo-invalido-claro.png`.
- Los pasos 2 (Inicio, candados, claro/oscuro) no se ejecutaron: no hay sesión de colega.
- Para desbloquear: el admin genera un código nuevo en Más > Equipo (puede hacerlo aunque la clínica esté en solo lectura, a confirmar) o se da la contraseña del colega original.
- Dispositivo: modo oscuro sin cambios (`ui_night_mode` = 0 = auto). Sin pm clear. La app quedó en la pantalla de Crear cuenta, sin sesión (el admin QA cerrado).

QA: BLOCKED - F8 sin sesión de colega, código de invitación 8BB4-R5XU ya usado

## F8 - estado del plan en vivo (orquestador, 2026-11-30)

Autorización del usuario: "Autorizo".

| Momento | QA Clinica 80 (`clinica_planes`) |
|---|---|
| Antes | plan gratis, miembros_max 1, pagado_hasta null, prueba_pro_hasta 2026-12-17, prueba_clinica_hasta 2026-12-17, prueba_clinica_usada true (2 miembros) |
| Solo lectura | prueba_pro_hasta 2026-11-13, prueba_clinica_hasta 2026-11-14 (resto igual) |
| Restaurado | idéntico a "Antes" (verificado con `returning`) |

Clínicas que no son QA, sin cambios (plan beta, miembros_max 1, sin pruebas): Clinica De Colega Dos, Papon Vet, Sarah Vet, SteVet.

F8 queda BLOCKED en el dispositivo: no hay contraseña de prueba de ninguna cuenta QA de la clínica 80 y el código de invitación ya estaba usado. La regla de solo lectura de Inicio está cubierta por el smoke T40 (colega en solo lectura lee `inicio_resumen`, PASS 301) y las pruebas de widget de candado en accesos rápidos (08-12) y métricas (08-06).
