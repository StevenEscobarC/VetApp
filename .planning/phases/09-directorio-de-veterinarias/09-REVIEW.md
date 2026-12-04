---
phase: 09-directorio-de-veterinarias
reviewed: 2026-12-03T00:00:00Z
depth: standard
files_reviewed: 69
files_reviewed_list:
  - supabase/schema.sql (Fase 9 delta, lines 5691-6563)
  - lib/core/data/vinculacion_revision.dart
  - lib/core/router/app_router.dart
  - lib/core/theme/colores_tema.dart
  - lib/core/utils/formato.dart
  - lib/core/utils/telefono_co.dart
  - lib/core/utils/whatsapp_uri.dart
  - lib/core/widgets/inputs/app_text_field.dart
  - lib/core/widgets/status/app_bloque_error.dart
  - lib/core/widgets/status/app_inicial.dart
  - lib/core/widgets/status/app_status_chip.dart
  - lib/features/appointments/data/repositories/supabase_cita_repository.dart
  - lib/features/appointments/domain/cita_failure.dart
  - lib/features/appointments/domain/entities/solicitud_cita.dart
  - lib/features/appointments/domain/whatsapp_recordatorio.dart
  - lib/features/appointments/presentation/agenda_routes.dart
  - lib/features/appointments/presentation/providers/citas_providers.dart
  - lib/features/appointments/presentation/screens/agenda_screen.dart
  - lib/features/appointments/presentation/screens/solicitudes_screen.dart
  - lib/features/appointments/presentation/widgets/aceptar_solicitud_sheet.dart
  - lib/features/appointments/presentation/widgets/cita_acciones.dart
  - lib/features/appointments/presentation/widgets/rechazar_solicitud_sheet.dart
  - lib/features/appointments/presentation/widgets/recordar_manana_sheet.dart
  - lib/features/appointments/presentation/widgets/solicitud_card.dart
  - lib/features/appointments/presentation/widgets/solicitudes_aviso.dart
  - lib/features/auth/presentation/screens/client_home_screen.dart (deleted)
  - lib/features/billing/presentation/widgets/enviar_cobro_sheet.dart
  - lib/features/client_portal/data/repositories/supabase_portal_cliente_repository.dart
  - lib/features/client_portal/domain/mis_mascotas.dart
  - lib/features/client_portal/domain/portal_failure.dart
  - lib/features/client_portal/domain/resultado_vinculacion.dart
  - lib/features/client_portal/domain/vinculacion_failure.dart
  - lib/features/client_portal/presentation/cliente_routes.dart
  - lib/features/client_portal/presentation/cliente_shell.dart
  - lib/features/client_portal/presentation/providers/portal_cliente_providers.dart
  - lib/features/client_portal/presentation/screens/cuenta_screen.dart
  - lib/features/client_portal/presentation/screens/mis_mascotas_screen.dart
  - lib/features/client_portal/presentation/screens/vincular_screen.dart
  - lib/features/client_portal/presentation/widgets/cita_cliente_fila.dart
  - lib/features/client_portal/presentation/widgets/grupo_clinica.dart
  - lib/features/client_portal/presentation/widgets/mascota_cliente_card.dart
  - lib/features/clinic/data/repositories/supabase_clinica_repository.dart
  - lib/features/clinic/domain/clinica.dart
  - lib/features/clinic/presentation/providers/datos_clinica_providers.dart
  - lib/features/clinic/presentation/screens/datos_clinica_screen.dart
  - lib/features/directory/data/repositories/supabase_directorio_repository.dart
  - lib/features/directory/domain/clinica_directorio.dart
  - lib/features/directory/domain/directorio_failure.dart
  - lib/features/directory/domain/filtro_directorio.dart
  - lib/features/directory/domain/resena.dart
  - lib/features/directory/presentation/providers/directorio_providers.dart
  - lib/features/directory/presentation/screens/clinica_detalle_screen.dart
  - lib/features/directory/presentation/screens/directorio_screen.dart
  - lib/features/directory/presentation/screens/resenas_screen.dart
  - lib/features/directory/presentation/screens/solicitud_cita_screen.dart
  - lib/features/directory/presentation/widgets/clinica_directorio_card.dart
  - lib/features/directory/presentation/widgets/contactar_clinica_sheet.dart
  - lib/features/directory/presentation/widgets/contacto_fila.dart
  - lib/features/directory/presentation/widgets/estrellas_calificacion.dart
  - lib/features/directory/presentation/widgets/logo_clinica_directorio.dart
  - lib/features/directory/presentation/widgets/resena_fila.dart
  - lib/features/directory/presentation/widgets/resena_sheet.dart
  - lib/features/directory/presentation/widgets/resumen_calificacion.dart
  - lib/features/directory/presentation/widgets/selector_estrellas.dart
  - lib/features/vaccination/presentation/providers/alertas_providers.dart
  - lib/features/vaccination/presentation/providers/carne_pdf_providers.dart
  - lib/features/vaccination/presentation/screens/carne_screen.dart
  - lib/features/vaccination/presentation/widgets/compartir_carne_sheet.dart
  - lib/features/vaccination/presentation/widgets/dosis_card.dart
findings:
  critical: 2
  warning: 7
  info: 5
  total: 14
status: issues_found
---

# Phase 9: Code Review Report

**Reviewed:** 2026-12-03
**Depth:** standard
**Files Reviewed:** 69 (68 Dart files + the Phase 9 delta of `supabase/schema.sql`)
**Status:** issues_found

## Summary

Scope: `git diff ee7858e^..861d78e -- lib supabase/schema.sql`.

**Scope note:** the suggested command `git log --oneline --reverse --grep="(09-" | head -1` returns `528bb42`. That is a Phase 3 commit whose subject happens to contain "(09->04)". Using it would put 283 files and 45k lines from Phases 3 to 9 in scope. The real first Phase 9 commit is `ee7858e test(09-01): ...`, so this review uses that commit. Future runs should match with `--grep="^[a-z]*(09-"`.

The server side is solid. Every definer RPC scopes to `auth.uid()`, builds its output field by field with `jsonb_build_object`, never exposes the NIT or client PII in the directory, and `vincular_cliente` cannot raise after its role guard. The client never averages ratings.

Two user-visible correctness bugs were found:
- The review pagination cursor uses a different column than the server's sort key, so some reviews are skipped.
- An accepted request shows the requested time slot (franja) to the owner instead of the confirmed hour.

The reported suspicion about 09-06 is confirmed: the accept and reject sheets can never show the offline text.

## Lesson Verdicts

| Lesson | Verdict | Evidence |
|--------|---------|----------|
| WR-01 network detection by type: directory repository | PASS | `supabase_directorio_repository.dart:113-120`: the catch-all calls `esErrorDeRed(e)` and returns `DirectorioFailure(sinConexion: true)`. `PostgrestException` is matched by type first. |
| WR-01 client_portal repository | PASS | `supabase_portal_cliente_repository.dart:68-75, 94-100, 151-157`: all three methods map network errors with `esErrorDeRed`. |
| WR-01 offline never counts as a linking attempt | PASS | The app makes a single RPC call per explicit tap, with no retries and no attempt counter on the device (`vincular_screen.dart:50-79`). The server records an attempt only when the request reaches it (`schema.sql:6029`). The usual caveat applies: if a request is sent and only the response is lost, that attempt was counted on the server. |
| WR-01 09-06 cita repository network mapping | **FAIL** | See WR-01 below. `_actualizarSolicitud`'s `catch (_)` turns network errors into a generic `CitaFailure`. The sheets' `catch (e) { esErrorDeRed(e) ... }` branch is unreachable, so `textoSinConexionSolicitud` is never shown. |
| WR-03 invalidate on every outcome: ResenaActions | PASS | `directorio_providers.dart:139-158`: `guardar` and `borrar` call `_invalidar` in `finally` (detail, reviews and directory). |
| WR-03 PortalActions | PASS | `portal_cliente_providers.dart:55-80`: `vincular` increments `vinculacionRevisionProvider` in `finally`, and `solicitar` invalidates `misMascotasProvider` in `finally`. |
| WR-03 CitaActions accept/reject | PASS | `citas_providers.dart` (`aceptarSolicitud`, `rechazarSolicitud`): `_refrescarSolicitudes()` runs in `finally` and invalidates solicitudes, agenda, citas revision and inicio revision. |
| CR-01 the client never averages ratings | PASS | The average is `round(avg(estrellas)::numeric, 1)` only in SQL (`directorio_clinicas`, `directorio_clinica`). Dart only parses `calificacion` (`clinica_directorio.dart:30`) and formats it (`formatearCalificacion`). No fold/reduce/sum over `estrellas` exists anywhere in `lib/`. |
| Definer RPC scoping | PASS | `mis_mascotas`, `carne_de_mascota` (owner branch), `solicitar_cita` and `directorio_clinica.vinculado` all join `clientes` with `perfiles_id = v_uid / auth.uid()`. Output is built field by field with `jsonb_build_object` and explicit `returns table` columns. `select m.* into` and `returning * into v_cliente` are internal variables and are never serialized. The only `to_jsonb(row)` is the existing `_carne_filas` row minus `mascota_id`, and it contains no PII. `directorio_clinicas`, `directorio_clinica` and `resenas_clinica` return clinic contact fields and the review author as "Nombre I." only, with no NIT, `autor_id`, email or client data. |
| `vincular_cliente` never raises after the role guard | PASS | After line 6003 the function returns jsonb in every path. The `clientes` triggers are `clientes_tocar_updated_at` and `guard_solo_lectura`. The guard cannot raise for a CLIENTE because `puede_escribir()` returns true when `not es_veterinario()`. The non-strict `regexp_replace`, the advisory lock and the delete cannot fail on valid input. |
| 5 failed attempts per hour | PASS (with WR-05 and WR-06) | `schema.sql:6010-6016`: `count(*) where not exito and created_at > now() - 1 hour`, serialized with `pg_advisory_xact_lock`. `intentos_restantes = greatest(0, 4 - v_fallos)` is correct. |
| `entre()` excludes 'solicitada' | PASS | `supabase_cita_repository.dart:46` `.neq('estado', 'solicitada')`. `proximas` (`:73`) and `contarCitasAbiertas` also use an allow-list of `pendiente` and `confirmada`. |

## Narrative Findings (AI reviewer)

## Critical Issues

### CR-01: The review pagination cursor uses `created_at`, but the server sorts and filters by `updated_at`, so reviews are skipped

**File:** `lib/features/directory/presentation/providers/directorio_providers.dart:98` (server: `supabase/schema.sql:5910, 5912`)
**Issue:** `resenas_clinica` orders by `(updated_at desc, id desc)`. The next page is defined as `(r.updated_at, r.id) < (p_antes, p_antes_id)`. `cargarMas` sends `antes: ultima?.creadaEn`, which is the last item's `created_at`.

When the last review on a page has been edited (`updated_at > created_at`), the cursor lands earlier than that review's real position. Every review whose `updated_at` falls between the last item's `created_at` and its `updated_at` is never loaded. The comparison also mixes two different columns, so the keyset is not a valid tuple order. "Ver todas" silently loses reviews as soon as one is edited.
**Fix:**
```dart
final pagina = await ref.read(directorioRepositoryProvider).resenas(
  clinicaId,
  antes: ultima?.actualizadaEn, // must match the server ORDER BY column
  antesId: ultima?.id,
  limite: kResenasPorPagina,
);
```
Add a notifier test with an edited review at the page boundary.

### CR-02: An accepted request shows the requested franja instead of the hour the clinic set

**File:** `lib/features/client_portal/presentation/widgets/cita_cliente_fila.dart:52` (with `lib/features/client_portal/domain/mis_mascotas.dart:125`, `supabase/schema.sql` `mis_mascotas` `'es_solicitud', t.solicitada_por is not null`)
**Issue:** `es_solicitud` is true for any cita that started as a request, and `solicitada_por` never changes. After the vet accepts, the row becomes `pendiente` or `confirmada` with a real `fecha_hora` chosen in the accept sheet. `_cuando` still checks `cita.esSolicitud` and shows "Mañana" or "Tarde". The real hour is never shown. The date can also be wrong if the vet moved the request to another day: the date shown is correct because it is read from `fecha_hora`, but the label still implies the time is unconfirmed.

The owner cannot see when the confirmed appointment is, which defeats the purpose of DIR-05.
**Fix:**
```dart
String get _cuando {
  final dia = encabezadoDia(diaBogota(cita.fechaHora), hoy);
  if (cita.estado == 'solicitada' || cita.rechazada) {
    final franja = _franja(cita.franjaPreferida);
    return franja == null ? dia : '$dia · $franja';
  }
  return '$dia · ${hora12(aBogota(cita.fechaHora))}';
}
```
Add a widget test: `estado: 'confirmada', esSolicitud: true` must render the hour.

## Warnings

### WR-01: 09-06 accept and reject never show the offline text, because the network error is swallowed in the repository

**File:** `lib/features/appointments/data/repositories/supabase_cita_repository.dart:162` (consumers: `aceptar_solicitud_sheet.dart:215-222`, `rechazar_solicitud_sheet.dart:96-103`)
**Issue:** `_actualizarSolicitud` ends with `catch (_) { throw CitaFailure(generico); }`. A `SocketException` or `ClientException` therefore reaches the sheet as `CitaFailure`, the `on CitaFailure` branch shows the generic "No pudimos aceptar/rechazar...", and the `catch (e) { esErrorDeRed(e) ? textoSinConexionSolicitud : ... }` branch is dead code. This is the lesson WR-01 regression the suspicion described. `solicitudes()` in the same file does the right thing (`if (esErrorDeRed(e)) rethrow;`).
**Fix:**
```dart
} on CitaFailure {
  rethrow;
} on PostgrestException catch (e) {
  throw CitaFailure(_messageFor(e, estado: true), limite: limitePlanDe(e));
} catch (e) {
  if (esErrorDeRed(e)) rethrow; // sheets map to textoSinConexionSolicitud
  throw CitaFailure(generico);
}
```
Add a sheet test that injects a `SocketException`-throwing fake and expects `textoSinConexionSolicitud`.

### WR-02: A request that was accepted and later cancelled by the vet is shown to the owner as "No aceptada"

**File:** `lib/features/client_portal/domain/mis_mascotas.dart:116`, `supabase/schema.sql:6130-6131`
**Issue:** `rechazada => esSolicitud && estado == 'cancelada'`, and the server's 7-day branch is `estado = 'cancelada' and solicitada_por is not null`. A request that was accepted, became pendiente or confirmada, and was then cancelled through the normal agenda flow matches both conditions. The owner sees "No aceptada" with no reason, even though the clinic did accept it. Nothing in the row records whether the transition was `solicitada -> cancelada` (a rejection) or `confirmada -> cancelada` (a cancellation).
**Fix:** Persist the rejection explicitly, for example `rechazada_at timestamptz`, set by the trigger only on `old.estado = 'solicitada' and new.estado = 'cancelada'`. Expose `'rechazada', t.rechazada_at is not null` from `mis_mascotas` and filter the 7-day branch on `rechazada_at >= now() - interval '7 days'`. Let ordinary cancellations of future citas fall under the normal estado mapping instead.

### WR-03: Expired 'solicitada' rows still count toward the 3-open-request cap but are hidden from the owner and never expire

**File:** `supabase/schema.sql:6278-6282` (cap), `:6128` (owner view `fecha_hora >= v_ini_hoy`)
**Issue:** The anti-spam count is `estado = 'solicitada'` with no date filter. `mis_mascotas` hides requests whose preferred day has passed. If the clinic ignores 3 requests, the owner is permanently blocked with "Ya tienes 3 solicitudes pendientes" while their screen lists none. Nothing ages them out, and they also stay forever in the vet's `solicitudes()` list.
**Fix:** Count only live requests (`and fecha_hora >= (public._hoy_bogota()::timestamp at time zone 'America/Bogota')`), and apply the same filter in `SupabaseCitaRepository.solicitudes()`, or expire them server-side (for example `solicitada -> cancelada` with a fixed `motivo_rechazo` after the day passes).

### WR-04: `mis_mascotas` limits citas to 5 ordered by `fecha_hora asc`, so past rejected requests can hide upcoming confirmed citas

**File:** `supabase/schema.sql:6133-6134`
**Issue:** The rejected-request branch keeps rows whose `fecha_hora` may already be in the past, and these sort first. With a few recent rejections plus open requests, the `limit 5` can drop the owner's next confirmed appointment from "Mis mascotas".
**Fix:** Order upcoming items first, for example `order by (ci.estado = 'cancelada'), ci.fecha_hora, ci.id`, or cap rejected rows separately (2 at most) from upcoming ones.

### WR-05: The linking brute-force limit is per profile only; multiple accounts multiply the guess rate against a 10^6 code space

**File:** `supabase/schema.sql:6010-6016`
**Issue:** The 5 failures per hour limit is keyed on `perfil_id`. CLIENTE accounts are self-service, and codes are 6 digits valid for 24 h. N throwaway accounts give 120·N guesses per day against every active code at once. A hit links the attacker to a real `clientes` row, which exposes pet data and, through `carne_de_mascota`, the owner's name and phone. D-10 accepted per-profile limiting, but it does not bound the global guess rate.
**Fix:** Add a global or per-clinic throttle (for example a cap on total failed attempts across all profiles in the last hour, returning `bloqueado`), lengthen codes, and/or require the code's clinic to confirm the link. At minimum, log failure spikes and record the accepted risk in the threat model.

### WR-06: Blocked attempts are recorded as failures, so the "1 hour" lockout slides as long as the user keeps trying

**File:** `supabase/schema.sql:6013-6015`
**Issue:** While blocked, every call inserts `exito = false`. That keeps `v_fallos >= 5` for one hour after the last tap rather than the fifth failure. The copy "Inténtalo de nuevo en una hora" (`kLimiteIntentos`) is wrong for a user who retries at minute 50: they stay locked for another hour.
**Fix:** Do not record attempts while blocked (`return` before the insert), or record them with a separate flag and exclude them from `v_fallos`.

### WR-07: `contarCitasAbiertas` ignores 'solicitada', but `retirar_miembro` now moves those rows too

**File:** `lib/features/team/data/repositories/supabase_team_repository.dart:105` vs `supabase/schema.sql:6448`
**Issue:** Phase 9 extended `retirar_miembro` to reassign `estado in ('solicitada','pendiente','confirmada')`. The client pre-count used by the reassign sheet still counts only pendiente and confirmada. A vet whose only open items are requests (requests default to the admin) reports 0 citas, so the reassign choice may be skipped while requests move silently to the default destination.
**Fix:** Count `inFilter('estado', ['solicitada', 'pendiente', 'confirmada'])`, or have `retirar_miembro` and the sheet share one server-side count.

## Info

### IN-01: "Solo los dueños..." is shown for any 42501 on save, including a clinic that has left the directory

**File:** `lib/features/directory/data/repositories/supabase_directorio_repository.dart:109-111`
**Issue:** The `resenas_insert` WITH CHECK also fails with 42501 when `_clinica_en_directorio` is false (the clinic was hidden or lost its active vet while the sheet was open). The owner then gets a misleading role message.
**Fix:** Check `es_cliente()` and the directory state explicitly inside `guardar_resena` and raise distinct messages, or map 42501 to a neutral "Esta veterinaria ya no recibe reseñas" when the caller is known to be a CLIENTE.

### IN-02: The comment limit counts graphemes in Flutter but code points in Postgres

**File:** `lib/features/directory/presentation/widgets/resena_sheet.dart:197` vs `supabase/schema.sql:5746`
**Issue:** `maxLength: 500` counts grapheme clusters, while `char_length` counts code points. Comments with ZWJ emoji or flags can pass the field and still fail with 23514, which reaches the user as the generic save error.
**Fix:** Validate `comentario.runes.length <= 500` before submitting, or map 23514 to a length-specific message.

### IN-03: `visible_en_directorio` defaults to true, so every existing clinic joined the directory without opting in

**File:** `supabase/schema.sql:5707`
**Issue:** All existing tenants became listable, exposing name, city, address and phone to any authenticated account. QA clinics were hidden only by the name pattern `'QA %'`. This is a product and privacy default, not a code defect, but it should be a recorded decision.
**Fix:** Confirm D-05 explicitly accepts opt-out, or default to `false` and add an onboarding prompt.

### IN-04: `directorio_clinica` returns `num_resenas` and `total_resenas` with identical subqueries

**File:** `supabase/schema.sql` (`directorio_clinica`, the `'num_resenas'` and `'total_resenas'` keys)
**Issue:** The count is computed twice and the payload carries a redundant field. The two can only diverge if someone edits one of them.
**Fix:** Keep one key (the Dart side reads `total_resenas` for the detail).

### IN-05: The `vincular_cliente` header claims "ya vinculado -> invalido", but the caller can link a second client record in the same clinic

**File:** `supabase/schema.sql:6018-6025`, index `:217` (non-unique)
**Issue:** The update only requires the code's own row to have `perfiles_id is null`. Nothing prevents one profile from being linked to two `clientes` rows in the same clinic, because there is no unique constraint on `(clinica_id, perfiles_id)`. `mis_mascotas` merges them by clinic, so nothing breaks, but the comment overstates the guarantee.
**Fix:** Either add a partial unique index `(clinica_id, perfiles_id) where perfiles_id is not null` plus a guarded `not exists` in the update (returning `invalido`, never raising), or correct the comment.

---

_Reviewed: 2026-12-03_
_Reviewer: Claude (gsd-code-reviewer)_
_Depth: standard_

REVIEW: 2 critical, 7 warning, 5 info
