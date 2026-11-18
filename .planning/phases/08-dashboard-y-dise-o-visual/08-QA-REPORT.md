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
| F6 Sin conexión (D-14) | 08-16-PLAN Task 1 | FAIL (grave: el pull sin conexión cierra la sesión) |
| F7 Modo oscuro de Inicio (D-18, DASH-04) | 08-16-PLAN Task 1 | PASS con avisos de contraste (tarjeta de error no verificable por F6) |
| F8 Colega de solo lectura (D-06, D-11) | 08-16-PLAN Task 2 | pendiente (Task 2) |
| F9 Barrido DASH-04 claro y oscuro | 08-16-PLAN Task 1 | FAIL (modo oscuro: chips de filtro, código de invitación, chip "Primera dosis") |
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

QA: FAIL — F6 cierra la sesión al hacer pull sin conexión y F9 tiene texto ilegible en oscuro (AppFilterChip, tarjeta del código de invitación, chip de dosis); F8 pendiente (Task 2)
