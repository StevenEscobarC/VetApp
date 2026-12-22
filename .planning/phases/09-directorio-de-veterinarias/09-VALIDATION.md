---
phase: 9
slug: directorio-de-veterinarias
status: complete
nyquist_compliant: true
wave_0_complete: true
created: 2026-12-01
---

# Phase 9 — Validation Strategy

> Per-phase validation contract for feedback sampling during execution.

---

## Test Infrastructure

| Property | Value |
|----------|-------|
| **Framework** | `flutter_test` (SDK) + fakes a mano en `test/helpers/` (nuevos: `fake_directorio.dart`, `fake_portal_cliente.dart`; ampliados: `fake_citas.dart`, `fake_clinica.dart`, `fake_auth.dart`) + `MockClient` de `package:http/testing.dart` para la forma de las peticiones + `supabase/tests/rls_smoke_test.sql` (bloque `do $$` que termina en `RAISE EXCEPTION`) + `supabase/tests/verify_live_schema.sh` |
| **Config file** | `analysis_options.yaml` (flutter_lints); el smoke se pega en el SQL Editor |
| **Quick run command** | `flutter analyze && flutter test test/<archivos del plan>` |
| **Full suite command** | `flutter analyze && flutter test`, más el smoke completo pegado por el usuario (**334 checks**: 301 + T41..T66), `bash supabase/tests/verify_live_schema.sh` (`LIVE_SCHEMA_OK`) y `bash tool/dash04_gates.sh <archivos de UI de la Fase 9>` (`DASH04_GATES: PASS`) |
| **Estimated runtime** | ~50 segundos (`flutter test`) |

---

## Sampling Rate

- **After every task commit:** `flutter analyze` + los `flutter test` de los archivos de la tarea; en tareas SQL, las compuertas grep del bloque Fase 9; en tareas de UI, `bash tool/dash04_gates.sh <archivos del plan>` y la grep de modo oscuro del UI-SPEC.
- **After every plan wave:** `flutter test` completo + compuertas:
  - `grep -rni "factur" lib/features/directory lib/features/client_portal` vacío;
  - `grep -rn "ClientHomeScreen" lib test` vacío (desde la ola 5);
  - ninguna feature importa `home/`; `client_portal` (salvo `cliente_routes.dart`) no importa `directory/`.
- **Before `/gsd:verify-work`:** suite verde, analyze limpio, smoke `PASS (334 checks)` pegado por el usuario, `LIVE_SCHEMA_OK`, `DASH04_GATES: PASS` sobre los archivos de la Fase 9, QA en emulador (`vetapp-qa`) en claro y oscuro, flujo real del dueño (R1) y aprobación.
- **Max feedback latency:** 60 segundos.

---

## Wave Structure

| Wave | Plans | Notes |
|------|-------|-------|
| 1 | 09-01 (núcleo: chips, AppTextField, AppBloqueError, AppInicial, acentoFuerte, contador de vinculación), 09-02 (núcleo: formatos, normalizarBusqueda, enlaceLlamada, uriWhatsApp + sus llamadas) | solo núcleo (dividido en dos por el tope de 15 archivos); sin archivos en común |
| 2 | 09-03 (SQL: único dueño de schema.sql, smoke y verify), 09-04 (datos del directorio), 09-05 (datos del portal del cliente), 09-06 (solicitudes: entre(), SolicitudCita, aceptar/rechazar, fake_citas), 09-07 (Datos de la clínica: horario y visibilidad) | sin archivos en común |
| 3 | 09-08 (aplicar en vivo, checkpoint), 09-09 (lista del directorio), 09-10 (hojas: reseña y contacto), 09-11 (Mis mascotas + carné solo lectura), 09-12 (Solicitudes del veterinario) | sin archivos en común |
| 4 | 09-13 (detalle + lista de reseñas), 09-14 (vincular + formulario de solicitud) | sin archivos en común |
| 5 | 09-15 (shell del cliente, Cuenta, rutas, redirect, borrar ClientHomeScreen) | único dueño de app_router.dart |
| 6 | 09-16 (cierre automático: gate, compuertas, re-auditoría, Linear, revisión, docs) | autónomo |
| 7 | 09-17 (QA en emulador, flujo real del dueño, aprobación) | checkpoints BLOCKING |

Each executor runs its plan in its own git worktree and its task verifies only run the plan's own test files plus `flutter analyze`; the orchestrator runs the full suite after each wave merge.

---

## Per-Task Verification Map

| Task ID | Plan | Wave | Requirement | Threat Ref | Secure Behavior | Test Type | Automated Command | File Exists | Status |
|---------|------|------|-------------|------------|-----------------|-----------|-------------------|-------------|--------|
| 9-01-01 | 01 | 1 | DIR-06 | T-09-06 | Chips 'Solicitada'/'No aceptada' con icono + texto, AA en claro y oscuro | widget | `flutter test test/contraste_oscuro_core_test.dart` -> CHIPS_F9_OK | ✅ | ✅ green — `CHIPS_F9_OK` impreso (09-01-SUMMARY.md) |
| 9-01-02 | 01 | 1 | REV-01 | T-09-03 | Contador 500/200 espejo del check del servidor; campos existentes sin cambios | widget | `flutter test test/app_text_field_test.dart` -> TEXTFIELD_F9_OK | ✅ | ✅ green — `TEXTFIELD_F9_OK` impreso (09-01-SUMMARY.md) |
| 9-01-03 | 01 | 1 | DIR-01, DIR-04 | T-09-06 | Error por bloque con texto fijo; inicial sin correo | widget + unit | `flutter test test/app_bloque_error_test.dart test/app_inicial_test.dart` -> CORE_WIDGETS_F9_OK | ✅ | ✅ green — `CORE_WIDGETS_F9_OK` impreso (09-01-SUMMARY.md) |
| 9-02-01 | 02 | 1 | DIR-02, DIR-03, REV-05 | T-09-08 | tel: solo desde dígitos normalizados; calificación sin recálculo | unit | `flutter test test/formato_test.dart test/telefono_co_test.dart` -> HELPERS_F9_OK | ✅ | ✅ green — `HELPERS_F9_OK` impreso (09-02-SUMMARY.md) |
| 9-02-02 | 02 | 1 | DIR-05 | T-09-08, T-09-09 | wa.me con Uri.encodeComponent; las 5 llamadas siguen verdes | unit + widget | `flutter test test/whatsapp_uri_test.dart ...` -> WAME_CORE_OK | ✅ | ✅ green — `WAME_CORE_OK` impreso (09-02-SUMMARY.md) |
| 9-03-01 | 03 | 2 | DIR-01..06, REV-01..05 | T-09-01..05 | Bloque T41..T66 (26 checks, etiquetas `-- T4n <descripción>`), cabecera 327; T60 incluye 0 filas en lectura directa de tablas de la clínica | SQL smoke (grep) | grep counts -> SMOKE_327_RED_OK | ✅ | ✅ green — `SMOKE_327_RED_OK` impreso (09-03-SUMMARY.md) |
| 9-03-02 | 03 | 2 | DIR-01, DIR-04, REV-01..05 | T-09-01, T-09-03, T-09-04 | RPC en lista blanca, RLS de reseñas, política de logos | SQL (grep) | awk + grep -> DELTA_A_OK | ✅ | ✅ green — `DELTA_A_OK` impreso (09-03-SUMMARY.md) |
| 9-03-03 | 03 | 2 | DIR-05, DIR-06 | T-09-02, T-09-05, T-09-10, T-09-12 | vincular sin raise con límite; solicitar solo mascota vinculada; trigger endurecido | SQL (grep) + bash -n | awk + grep -> DELTA_B_OK | ✅ | ✅ green — `DELTA_B_OK` impreso (09-03-SUMMARY.md) |
| 9-04-01 | 04 | 2 | DIR-02, DIR-03 | T-09-01 | Entidades sin campos privados; filtro sin tildes | unit | `flutter test test/filtro_directorio_test.dart` -> DIR_DOMAIN_OK | ✅ | ✅ green — `DIR_DOMAIN_OK` impreso (09-04-SUMMARY.md) |
| 9-04-02 | 04 | 2 | DIR-01, DIR-04, REV-01..04 | T-09-03, T-09-14 | Borrado con 0 filas = error; 42501 -> copia de dueños | unit (MockClient) | `flutter test test/supabase_directorio_repository_test.dart` -> DIR_REPO_OK | ✅ | ✅ green — `DIR_REPO_OK` impreso (09-04-SUMMARY.md) |
| 9-04-03 | 04 | 2 | REV-02, REV-05 | T-09-13 | Invalidación en finally; sin promedio en Dart | unit (providers) | `flutter test test/directorio_providers_test.dart` -> DIR_PROVIDERS_OK | ✅ | ✅ green — `DIR_PROVIDERS_OK` impreso (09-04-SUMMARY.md) |
| 9-05-01 | 05 | 2 | DIR-06 | T-09-01 | Modelo sin notas, cédula, correo, cobros ni fotos | unit | `flutter test test/mis_mascotas_test.dart` -> PORTAL_DOMAIN_OK | ✅ | ✅ green — `PORTAL_DOMAIN_OK` impreso (09-05-SUMMARY.md) |
| 9-05-02 | 05 | 2 | DIR-05, DIR-06 | T-09-02, T-09-15, T-09-16 | Motivos desconocidos -> copia de inválido; fecha como día de Bogotá | unit (MockClient) | `flutter test test/supabase_portal_cliente_repository_test.dart` -> PORTAL_REPO_OK | ✅ | ✅ green — `PORTAL_REPO_OK` impreso (09-05-SUMMARY.md) |
| 9-05-03 | 05 | 2 | DIR-06 | T-09-02 | Vincular incrementa la revisión en finally | unit (providers) | `flutter test test/portal_cliente_providers_test.dart` -> PORTAL_PROVIDERS_OK | ✅ | ✅ green — `PORTAL_PROVIDERS_OK` impreso (09-05-SUMMARY.md) |
| 9-06-01 | 06 | 2 | DIR-05 | T-09-17 | 'solicitada' fuera de EstadoCita | unit | `flutter test test/solicitud_cita_test.dart test/cita_test.dart` -> SOLICITUD_ENTIDAD_OK | ✅ | ✅ green — `SOLICITUD_ENTIDAD_OK` impreso (09-06-SUMMARY.md) |
| 9-06-02 | 06 | 2 | DIR-05 | T-09-05, T-09-17, T-09-18 | entre() con neq.solicitada; update con guarda de estado | unit (MockClient) | `flutter test test/supabase_cita_repository_test.dart ...` -> CITAS_SOLICITUD_REPO_OK | ✅ | ✅ green — `CITAS_SOLICITUD_REPO_OK` impreso (09-06-SUMMARY.md) |
| 9-06-03 | 06 | 2 | DIR-05 | T-09-18 | Invalidación de Agenda, solicitudes e Inicio en finally | unit (providers) | `flutter test test/solicitudes_providers_test.dart` -> SOLICITUDES_PROVIDERS_OK | ✅ | ✅ green — `SOLICITUDES_PROVIDERS_OK` impreso (09-06-SUMMARY.md) |
| 9-07-01 | 07 | 2 | DIR-01, DIR-04 | T-09-20 | Parámetros siempre presentes; horario ≤ 200 | unit | `flutter test test/clinica_contrato_test.dart test/guardar_datos_clinica_test.dart` -> CLINICA_DIR_DATA_OK | ✅ | ✅ green — `CLINICA_DIR_DATA_OK` impreso (09-07-SUMMARY.md) |
| 9-07-02 | 07 | 2 | DIR-01, DIR-04 | T-09-19 | No administrador: interruptor deshabilitado | widget | `flutter test test/datos_clinica_screen_test.dart` -> DATOS_CLINICA_DIR_OK | ✅ | ✅ green — `DATOS_CLINICA_DIR_OK` impreso (09-07-SUMMARY.md) |
| 9-08-01 | 08 | 3 | DIR-01..06, REV-01..05 | T-09-01, T-09-21 | Revisión estática antes de producción | SQL (grep) | awk + grep -> PREAPPLY_F9_OK | ✅ | ✅ green |
| 9-08-02 | 08 | 3 | DIR-01..06, REV-01..05 | T-09-01..05, T-09-21, T-09-22, T-09-24 | "sí" explícito del usuario registrado antes de aplicar (migración, regla QA, conteo demo); smoke en vivo pegado por el usuario | SQL smoke (manual paste) | línea literal `RLS SMOKE: PASS (327 checks)` -> SMOKE_327_LIVE_OK | ✅ | ✅ green |
| 9-08-03 | 08 | 3 | DIR-01..06, REV-01..05 | T-09-02, T-09-03, T-09-04, T-09-23 | anon sin acceso a RPC ni tablas nuevas; bucket privado; SUMMARY y DELTA sin claves, ref ni teléfonos | live probe | `bash supabase/tests/verify_live_schema.sh` -> LIVE_F9_OK | ✅ | ✅ green |
| 9-09-01 | 09 | 3 | DIR-01 | T-09-04 | Logo solo con path del servidor; inicial ante fallo | widget | `flutter test test/clinica_directorio_card_test.dart` -> DIR_CARD_OK | ✅ | ✅ green — `DIR_CARD_OK` impreso (09-09-SUMMARY.md) |
| 9-09-02 | 09 | 3 | DIR-01, DIR-02, DIR-03 | T-09-03 | Solo el agregado del servidor en la lista | widget | `flutter test test/directorio_screen_test.dart` -> DIR_SCREEN_OK | ✅ | ✅ green — `DIR_SCREEN_OK` impreso (09-09-SUMMARY.md) |
| 9-10-01 | 10 | 3 | REV-01 | — | Estrellas de 48 dp con semántica por estrella | widget | `flutter test test/selector_estrellas_test.dart` -> ESTRELLAS_INPUT_OK | ✅ | ✅ green — `ESTRELLAS_INPUT_OK` impreso (09-10-SUMMARY.md) |
| 9-10-02 | 10 | 3 | REV-01, REV-02, REV-04 | T-09-03, T-09-27 | Upsert (sin duplicado), vista previa "Nombre I.", borrar con confirmación | widget | `flutter test test/resena_sheet_test.dart` -> RESENA_SHEET_OK | ✅ | ✅ green — `RESENA_SHEET_OK` impreso (09-10-SUMMARY.md) |
| 9-10-03 | 10 | 3 | DIR-05 | T-09-26 | Sin registros en BD; mensaje codificado | widget | `flutter test test/contactar_clinica_sheet_test.dart` -> CONTACTO_SHEET_OK | ✅ | ✅ green — `CONTACTO_SHEET_OK` impreso (09-10-SUMMARY.md) |
| 9-11-01 | 11 | 3 | DIR-06 | T-09-28, T-09-29 | Carné del dueño sin escrituras ni enlace público | widget | `flutter test test/carne_screen_test.dart ...` -> CARNE_SOLO_LECTURA_OK | ✅ | ✅ green — `CARNE_SOLO_LECTURA_OK` impreso (09-11-SUMMARY.md) |
| 9-11-02 | 11 | 3 | DIR-06 | T-09-01 | Solo campos del modelo; sin edición | widget | `flutter test test/mis_mascotas_screen_test.dart` -> MIS_MASCOTAS_OK | ✅ | ✅ green — `MIS_MASCOTAS_OK` impreso (09-11-SUMMARY.md) |
| 9-12-01 | 12 | 3 | DIR-05 | T-09-05, T-09-31, T-09-32 | LP004 -> hoja del plan; "ya fue atendida" cierra y refresca | widget | `flutter test test/aceptar_rechazar_solicitud_test.dart` -> SOLICITUD_SHEETS_OK | ✅ | ✅ green — `SOLICITUD_SHEETS_OK` impreso (09-12-SUMMARY.md) |
| 9-12-02 | 12 | 3 | DIR-05 | T-09-05 | Candado en solo lectura; ruta antes de ':id' | widget | `flutter test test/solicitudes_screen_test.dart test/agenda_screen_test.dart` -> SOLICITUDES_UI_OK | ✅ | ✅ green — 09-12-SUMMARY registró las partes por separado (55 passed, `DASH04_GATES: PASS`, analyze sin issues) sin el marcador; 09-16 re-ejecutó la cadena literal completa e imprimió `SOLICITUDES_UI_OK` (55 passed) |
| 9-13-01 | 13 | 4 | REV-03, REV-05 | T-09-01, T-09-03 | Autor "Nombre I."; estrellas del valor del servidor | widget | `flutter test test/resena_widgets_test.dart` -> RESENA_WIDGETS_OK | ✅ | ✅ green — `RESENA_WIDGETS_OK` impreso (09-13-SUMMARY.md) |
| 9-13-02 | 13 | 4 | DIR-04, DIR-05, REV-01..04 | T-09-03, T-09-33 | Acciones solo en mi reseña; oculta = inexistente | widget | `flutter test test/clinica_detalle_screen_test.dart` -> DETALLE_OK | ✅ | ✅ green — `DETALLE_OK` impreso (09-13-SUMMARY.md) |
| 9-13-03 | 13 | 4 | REV-03 | T-09-03 | Mi reseña nunca dos veces | widget | `flutter test test/resenas_screen_test.dart` -> RESENAS_LISTA_OK | ✅ | ✅ green — `RESENAS_LISTA_OK` impreso (09-13-SUMMARY.md) |
| 9-14-01 | 14 | 4 | DIR-06 | T-09-02 | Sin envío automático; una llamada por toque | widget | `flutter test test/vincular_screen_test.dart` -> VINCULAR_OK | ✅ | ✅ green — `VINCULAR_OK` impreso (09-14-SUMMARY.md) |
| 9-14-02 | 14 | 4 | DIR-05 | T-09-34, T-09-35 | Solo mis mascotas de esa clínica; ventana de 60 días | widget | `flutter test test/solicitud_cita_screen_test.dart` -> SOLICITUD_FORM_OK | ✅ | ✅ green — `SOLICITUD_FORM_OK` impreso (09-14-SUMMARY.md) |
| 9-15-01 | 15 | 5 | DIR-06 | — | Shell sin providers de veterinario | widget | `flutter test test/cuenta_screen_test.dart` -> CUENTA_SHELL_OK | ✅ (71c1a56 RED, 7fb350a GREEN) | ✅ green — 8/8 tests; CUENTA_SHELL_OK impreso; grep sin miPlanProvider/inicioRevisionProvider/AppShell; DASH04_GATES: PASS; analyze sin issues |
| 9-15-02 | 15 | 5 | DIR-01, DIR-04, DIR-05, DIR-06 | T-09-05, T-09-36, T-09-37 | Redirect en ambas direcciones; '/clientes' rebota al CLIENTE | widget (router) | `flutter test test/router_cliente_shell_test.dart test/widget_test.dart ...` -> CLIENTE_ROUTER_OK | ✅ (b6e09b6 RED, 8da6fa1 GREEN) | ✅ green — 86/86 en el set del plan (16 en router_cliente_shell: CLIENTE se queda en /cliente, /mascotas, /cuenta, /vincular, /clinica/c1; /clientes, /inicio y /agenda/solicitudes rebotan a /cliente; vet en /cliente* -> /inicio y /clientes se queda; carné soloLectura sin 'Registrar dosis'); ClientHomeScreen borrado (grep vacío); CLIENTE_ROUTER_OK impreso; suite completa 2147/2147; analyze sin issues |
| 9-16-01 | 16 | 6 | all | T-09-01..05 | Suite, analyze, APK, compuertas DASH-04 y de modo oscuro | integrated | gate + greps -> PHASE9_GATE_OK | ✅ | ✅ green — `PHASE9_GATE_OK` impreso (09-16-SUMMARY.md): `LIVE_SCHEMA_OK`, analyze "No issues found!", suite 2147/2147 "All tests passed!", APK debug construido, `DASH04_GATES: PASS` (EXENTOS: 1, SW-01 Switch), 327 checks |
| 9-16-02 | 16 | 6 | all | T-09-38 | Re-auditoría de marca; INFO en Linear (incl. rojo destructivo) | audit | report checks -> BRAND_AUDIT_F9_OK | ❌ (se crea) | ✅ green (auditoría 0 BLOCKER, 10 WARN; W-01..W-10 corregidos en 09-18, 09-19, 09-21 y 09-22, confirmados en la revisión post-merge) |
| 9-16-03 | 16 | 6 | all | T-09-38, T-09-39 | Revisión de código, docs, VALIDATION | review + docs | greps -> REVIEW_DOCS_F9_OK | ❌ (se crea) | ✅ green (09-REVIEW.md: 2 critical, 7 warning; corregidos en 09-18..09-24; INFO en Linear) |
| 9-18-01 | 18 | 7 | REV-01, REV-03 | T-09-43, T-09-44 | Cursor (actualizadaEn, id) igual al ORDER BY del servidor; comentario > 500 runes se detiene en la hoja | unit (providers) + widget | `flutter test test/directorio_providers_test.dart test/resena_sheet_test.dart` -> RESENAS_CURSOR_OK | ✅ ampliado | ✅ green (RED feca38c, GREEN 293ff39; RESENAS_CURSOR_OK printed) |
| 9-18-02 | 18 | 7 | DIR-04, REV-03 | T-09-03 | Bloque de reseñas falla solo con encabezado visible; mi reseña nunca dos veces; "Ver más" texto + chevron | widget | `flutter test test/clinica_detalle_screen_test.dart test/directorio_providers_test.dart test/resenas_screen_test.dart` -> DETALLE_GAPS_OK | ✅ ampliado | ✅ green (RED 5fae2d8, GREEN 8d07014; DETALLE_GAPS_OK printed, 53 tests in the three files) |
| 9-19-01 | 19 | 7 | DIR-05 | T-09-45, T-09-46 | Red relanzada en aceptar/rechazar; solicitudes desde el inicio de hoy en Bogotá; conteo de equipo con 'solicitada' | unit (MockClient) | `flutter test test/supabase_cita_repository_test.dart test/supabase_team_repository_test.dart test/solicitudes_providers_test.dart test/team_actions_test.dart` -> CITAS_TEAM_GAPS_OK | ✅ ampliado / ✅ creado (team) | ✅ green (56/56, CITAS_TEAM_GAPS_OK) |
| 9-19-02 | 19 | 7 | DIR-05 | T-09-05 | Texto sin conexión en las hojas; error en línea y vacío con textoSecundario; título como encabezado | widget | `flutter test test/aceptar_rechazar_solicitud_test.dart test/solicitudes_screen_test.dart test/agenda_screen_test.dart` -> SOLICITUDES_BRAND_OK | ✅ ampliado | ✅ green (63/63, DASH04 PASS, analyze limpio); ❌ grep literal `color: scheme\.primary` por el spinner del RefreshIndicator (fuera de W-08) |
| 9-20-01 | 20 | 7 | DIR-05, DIR-06 | T-09-47, T-09-02, T-09-15 | 'rechazada' del servidor con respaldo; 'saturado' como límite, motivos desconocidos siguen como inválido | unit (+ MockClient) | `flutter test test/mis_mascotas_test.dart test/supabase_portal_cliente_repository_test.dart test/mis_mascotas_screen_test.dart test/portal_cliente_providers_test.dart` -> PORTAL_GAPS_DATA_OK | ✅ | ✅ green (58 tests, 94ad9bf -> bbd224c) |
| 9-20-02 | 20 | 7 | DIR-05 | T-09-47 | Solicitud aceptada muestra la hora; franja solo en solicitada o rechazada | widget | `flutter test test/cita_cliente_fila_test.dart test/mis_mascotas_screen_test.dart` -> CITA_FILA_HORA_OK | ✅ (created) | ✅ green (26 tests, 5c4e1e4 -> c58e0c4) |
| 9-21-01 | 21 | 7 | DIR-04, DIR-05, DIR-06 | T-09-48, T-09-37 | Detalle, reseñas, solicitud y carné a pantalla completa; redirect intacto; carné solo lectura | widget (router) | `flutter test test/router_cliente_shell_test.dart ...` -> CLIENTE_PANTALLA_COMPLETA_OK | ✅ ampliado | ✅ green (47 tests in the 5 router files; CLIENTE_PANTALLA_COMPLETA_OK printed; analyze clean) |
| 9-21-02 | 21 | 7 | DIR-06 | — | Fila de clínica en Cuenta como un botón; chevron excluido y textoTenue | widget | `flutter test test/cuenta_screen_test.dart` -> CUENTA_FILA_OK | ✅ ampliado | ✅ green (12 tests; DASH04_GATES: PASS; CUENTA_FILA_OK printed) |
| 9-22-01 | 22 | 7 | DIR-02, DIR-05 | T-09-49 | Chip de filtro anuncia botón + seleccionado; 'No aceptada'/'Cancelada' con etiqueta onSurface en claro | widget | `flutter test test/contraste_oscuro_core_test.dart ...` -> CHIPS_GAPS_OK | ✅ ampliar | ✅ green (106 tests en los 5 archivos; analyze sin issues) |
| 9-22-02 | 22 | 7 | DIR-01, DIR-04 | T-09-49 | Datos de la clínica sin constantes solo-claro (incl. líneas previas a la Fase 9) | widget | `flutter test test/datos_clinica_screen_test.dart ...` -> DATOS_CLINICA_OSCURO_OK | ✅ ampliar | ✅ green (46 tests; DASH04_GATES: PASS; analyze sin issues) |
| 9-23-01 | 23 | 7 | DIR-05, DIR-06 | T-09-02, T-09-51..53 | T55 con 5 intentos; T67..T71 (bloqueo sin ventana deslizante, 'saturado', tope solo vivas, rechazada_at, orden); cabecera 332 | SQL smoke (grep) | grep counts -> SMOKE_332_RED_OK | ✅ ampliar | ✅ green (2026-12-21, PASS 332 + LIVE_SCHEMA_OK) |
| 9-23-02 | 23 | 7 | DIR-05, DIR-06 | T-09-02, T-09-21, T-09-23, T-09-51 | Sin cambios de firma; delta idéntico al bloque Fase 9, idempotente, termina en notify | SQL (awk + grep) | awk + grep -> SCHEMA_DELTA_F9_GAPS_OK | ✅ | ✅ green (2026-12-21, PASS 332 + LIVE_SCHEMA_OK) |
| 9-23-03 | 23 | 7 | DIR-05, DIR-06 | T-09-21, T-09-22 | Delta y smoke pegados por el usuario; línea literal `RLS SMOKE: PASS (332 checks)`; LIVE_SCHEMA_OK | SQL smoke (manual paste) | SMOKE_332_LIVE_OK | ✅ | ✅ green (2026-12-21, PASS 332 + LIVE_SCHEMA_OK) |
| 9-24-01 | 24 | 7 | DIR-05, DIR-06 | T-09-54, T-09-55 | T72 (candado global tomado y antes del conteo), T73 (vencida 7 días, orden con cerradas); cabecera 334 | SQL smoke (grep) | grep counts -> SMOKE_334_RED_OK | ✅ ampliar | ✅ green (1df280a; en vivo PASS 334) |
| 9-24-02 | 24 | 7 | DIR-05, DIR-06 | T-09-54, T-09-21, T-09-23 | Sin cambios de firma; delta CRLF idéntico al bloque Fase 9, idempotente, termina en notify | SQL (awk + grep) | awk + grep -> SCHEMA_DELTA_0924_OK | ✅ | ✅ green (a57fcc3) |
| 9-24-03 | 24 | 7 | DIR-05, DIR-06 | T-09-57 | vencida y rechazada solo del servidor; 'invalido' explícito, motivo desconocido -> error genérico | unit (flutter test) | flutter test mis_mascotas_test + supabase_portal_cliente_repository_test -> CLIENTE_DATOS_0924_OK | ✅ | ✅ green (35b47b9, 387a0b7) |
| 9-24-04 | 24 | 7 | DIR-06 | — | Chip 'Vencida' y "Vencida sin respuesta" claro/oscuro con contraste | widget (flutter test) | flutter test + analyze -> CLIENTE_UI_0924_OK | ✅ | ✅ green (f4199bb, 235db88; suite 2225) |
| 9-24-05 | 24 | 7 | DIR-05, DIR-06 | T-09-21, T-09-22 | Delta y smoke pegados por el usuario; línea literal `RLS SMOKE: PASS (334 checks)`; LIVE_SCHEMA_OK | SQL smoke (manual paste) | SMOKE_334_LIVE_OK | ✅ | ✅ green (2026-12-22, PASS 334 + LIVE_SCHEMA_OK) |
| 9-25-01 | 25 | 8 | DIR-04, DIR-06 | — | Errores de formulario completos (hasta 5 líneas) a 360 dp | widget + emulador | flutter test vincular_screen_test + `09-25-codigo-errado-claro.png` | ✅ | ✅ green (b62f9c2; suite 2232) |
| 9-25-02 | 25 | 8 | DIR-04, DIR-06 | — | Arranque sin conexión: /sin-perfil sin barra del veterinario; 'Reintentar' visible durante el reintento automático | widget + emulador | flutter test router_auth_offline_test + `09-25-arranque-sin-conexion-*.png` | ✅ | ✅ green (b62f9c2; suite 2232) |
| 9-25-03 | 25 | 8 | DIR-04, DIR-06 | — | Fila de contacto de una línea sin espacio vacío | widget + emulador | flutter test resena_widgets_test + `09-25-contacto-oscuro.png` | ✅ | ✅ green (b62f9c2; suite 2232) |
| 9-25-04 | 25 | 8 | DIR-04, DIR-06 | — | Ayuda y "Termina a las ..." del selector de hora con contraste AA en oscuro | widget + emulador | flutter test contraste_oscuro_features_test + `09-25-termina-a-las-oscuro.png` | ✅ | ✅ green (b62f9c2; suite 2232) |
| 9-17-01 | 17 | 7 | all | T-09-01..05, T-09-40, T-09-41 | QA en emulador SC1..SC6, V1, V2 en claro y oscuro con cuentas QA | manual (vetapp-qa) | report checks -> QA_F9_FLOWS_OK | ✅ | ✅ green (2026-12-22; SC6 y F-OFF corregidos en 09-25; F-VENC y F-LOCK sin comprobar en emulador) |
| 9-17-02 | 17 | 7 | DIR-05, DIR-06, REV-01 | T-09-40, T-09-41 | Cuenta real del dueño: vincular, reseña, aceptar y rechazar | manual (BLOCKING) | report checks -> QA_R1_OK | ✅ | ⚠️ omitida (2026-12-22, decisión del usuario: "Cerrar sin R1"; QA_R1_OK no se cumple; cubierto solo con cuentas QA en SC4, SC5, SC6 y V1) |
| 9-17-03 | 17 | 7 | all | T-09-42 | Aprobación con las palabras literales del usuario | manual (BLOCKING) | grep -> SIGNOFF_F9_RECORDED | ✅ | ✅ green (2026-12-22) |

*Status: ⬜ pending · ✅ green · ❌ red · ⚠️ flaky*

**Smoke en vivo (2026-12-22, brechas 09-24):** `RLS SMOKE: PASS (334 checks) - cambios revertidos` (pegado por el usuario). `verify_live_schema.sh` -> `LIVE_SCHEMA_OK`.

**Smoke en vivo (2026-12-21, brechas 09-23):** `RLS SMOKE: PASS (332 checks) - cambios revertidos` (pegado por el usuario). `verify_live_schema.sh` -> `LIVE_SCHEMA_OK`.

**Smoke en vivo (2026-12-03):** `RLS SMOKE: PASS (327 checks) - cambios revertidos` (pegado por el usuario). `verify_live_schema.sh` -> `LIVE_SCHEMA_OK`.

---

## Wave 0 Requirements

Each plan writes its red tests first (TDD), so Wave 0 is distributed per plan:
- [x] `test/helpers/fake_directorio.dart` (09-04) y `test/helpers/fake_portal_cliente.dart` (09-05)
- [x] `test/helpers/fake_citas.dart` ampliado con `solicitudes`, `aceptarSolicitud`, `rechazarSolicitud` (09-06, mismo commit que el repositorio)
- [x] `test/helpers/fake_clinica.dart` con la nueva firma de `actualizar` (09-07, mismo commit)
- [x] `test/helpers/fake_auth.dart` con `clienteShellOverrides` dentro de `appUnderTest` (09-15, b6e09b6)
- [x] Bloque T41..T66 y cabecera "Total esperado: 327." en el smoke (09-03)
- [x] Framework install: ninguno (sin dependencias nuevas)

---

## Manual-Only Verifications

| Behavior | Requirement | Why Manual | Test Instructions |
|----------|-------------|------------|-------------------|
| Smoke en vivo de 327 checks | DIR-01..06, REV-01..05 | Solo el usuario ejecuta el SQL Editor de producción | 09-08 Task 2: pegar el smoke completo y copiar la línea final |
| Apariencia en claro y oscuro de cada pantalla nueva | DIR-01..06, REV-01..05 | Juicio visual contra el mockup aprobado | 09-17 Task 1 (`vetapp-qa`, capturas en `qa/`) |
| Flujo real del dueño (vincular, reseña, aceptar y rechazar) | DIR-05, DIR-06, REV-01 | Credenciales y código del usuario; datos de su clínica | 09-17 Task 2 |
| Aprobación de la fase | todas | Decisión del usuario | 09-17 Task 3 |

**SW-01 exenciones justificadas:** `Switch` tematizado en `datos_clinica_screen.dart` (precedente "A domicilio" de `cita_form_screen.dart`; es la única entrada EXENTOS de `dash04_gates.sh` en 09-16); `AlertDialog` tematizado en el diálogo de borrar reseña (`AlertDialog` no está en el patrón SW-01, así que no consume exención). **Excepción de contraste conocida:** texto rojo de `AppButton.destructive` ("Eliminar", "Rechazar solicitud"), registrada en Linear en 09-16.

---

## Validation Sign-Off

- [x] All tasks have `<automated>` verify or Wave 0 dependencies
- [x] Sampling continuity: no 3 consecutive tasks without automated verify
- [x] Wave 0 covers all MISSING references
- [x] No watch-mode flags
- [x] Feedback latency < 60s
- [x] `nyquist_compliant: true` set in frontmatter

**Approval:** approved (2026-12-22, "Apruebo la Fase 9"; R1 omitida por decisión del usuario)
