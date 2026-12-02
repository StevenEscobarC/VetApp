# Phase 9: Directorio de Veterinarias - Pattern Map

**Mapped:** 2026-12-01
**Files analyzed:** 52 new or modified files, plus about 8 test files that must change in the same plan as the code they cover.
**Analogs found:** 49 of 52. Three files have no close analog: the vinculación attempt table, the Storage policy that calls a definer helper, and `SelectorEstrellas`.
**Inputs read:** `09-CONTEXT.md`, `09-RESEARCH.md`, `09-UI-SPEC.md`, and `08-PATTERNS.md` for the format.

> **Coordinator overrides.** `09-UI-SPEC.md` is being revised in parallel with checker fixes. These overrides win over the older text in both RESEARCH and UI-SPEC:
> - **Client routes:**
>   - `/cliente` is the directory, and it stays the root. This keeps the 3 router tests that expect `'/cliente'`.
>   - The other tabs are `/cliente/mascotas` and `/cliente/cuenta`.
>   - Pushed routes hang under the shell: `/cliente/clinica/:id`, `/cliente/clinica/:id/resenas`, `/cliente/clinica/:id/solicitar`, `/cliente/vincular` and `/cliente/carne/:mascotaId`. Final names come from the revised UI-SPEC; keep the `/cliente` prefix.
>   - **Do not** use `/cliente/veterinarias`.
> - **`ErrorBloque` becomes `AppBloqueError`** in `lib/core/widgets/` (core plan). It is not a feature-local copy.
> - **New `AppTextField` parameters:** `readOnly`, `onTap`, `minLines`, `autofillHints`, `style` and `mostrarContador`. All go in the core plan.
> - **`/agenda/solicitudes`** is declared in `agenda_routes.dart`, **before `':id'`**.
> - **A core `wa.me` builder** goes in `lib/core/utils/` (see §C5). Three identical private copies exist today.

> **RESEARCH vs UI-SPEC conflicts the planner must settle.** For each, the recommended side is in **bold**.
> 1. **Accepting and rejecting a request:**
>    - RESEARCH Pattern 7: a direct `update` through `_actualizarFila`, guarded by the existing trigger.
>    - UI-SPEC planner notes: RPCs `aceptar_solicitud` / `rechazar_solicitud` that fail with `ya_atendida`.
>    - **Recommended: the direct update, plus a guard.** Add `.eq('estado','solicitada')` to the update so 0 rows means "Esta solicitud ya fue atendida." That gives UI-SPEC's copy without new RPCs (see §D3).
> 2. **Linking result codes:**
>    - RESEARCH returns `invalido` / `bloqueado` only, so the response cannot be used to enumerate records.
>    - UI-SPEC §7.2 lists `invalido`, `reclamado`, `ya_vinculado` and `limite`.
>    - **Recommended: RESEARCH's 2 codes plus `ya_vinculado`** (same profile, same clinic, no oracle). `reclamado` leaks that a record exists, so don't use it; the "already linked to another account" copy is never reached.
> 3. **Logo field:**
>    - UI-SPEC says `logo_url`.
>    - RESEARCH says `logo_path` signed by `ClinicaLogo`.
>    - **Recommended: `logo_path`.** `ClinicaLogo` only accepts paths (`clinica_logo.dart:15-25`).
> 4. **`solicitada` in `citaDesdeFila`:**
>    - UI-SPEC: "update that mapping deliberately".
>    - RESEARCH: keep `desdeValor` defensive, filter in SQL, and add a separate `SolicitudCita` entity.
>    - **Recommended: RESEARCH.** Adding an enum value breaks 4 exhaustive switches (§F).
> 5. **"Compartir carné" in read-only mode:**
>    - RESEARCH: hide it.
>    - UI-SPEC §8.4: keep the PDF.
>    - **Recommended: UI-SPEC.** Keep a "Compartir carné" button that goes **straight to the PDF**. Do **not** open `showCompartirCarneSheet`: it creates or rotates the public link (a write), and the CLIENTE has no grant for it (see §E5).

## File Classification

| New/Modified File | Role | Data Flow | Closest Analog | Match |
|---|---|---|---|---|
| `supabase/schema.sql`: columns on `clinicas`, `resenas` table + RLS + column grants, `es_cliente()`, `_clinica_en_directorio()` | migration | CRUD / RLS | `perfiles` column grant `schema.sql:1835`; `tocar_updated_at` `:44`; `es_veterinario()` `:1090` | exact |
| `schema.sql`: `directorio_clinicas()` (table), `directorio_clinica(id)` and `resenas_clinica(...)` (jsonb) | migration (RPC) | read aggregate | `cobros_resumen()` `:5356-5382` + grants `:5688-5689`; logo-by-plan expression `:4031` | exact |
| `schema.sql`: `guardar_resena` (invoker), `vincular_cliente` (definer, jsonb), `mis_mascotas()`, `solicitar_cita` | migration (RPC) | request-response write | `crear_cita` `:1544`; `generar_codigo_vinculacion` `:361-416` | role-match |
| `schema.sql`: `vinculacion_intentos` table | migration | write log | none | **no analog** |
| `schema.sql`: Storage policy `clinica_logos_directorio_select` + `logo_visible_para_mi()` | migration (policy) | auth | `clinica_logos_select` `:3186-3194` | partial (new: definer helper) |
| `schema.sql`: owner branch in `carne_de_mascota` (redefine at end) | migration (RPC) | read | its own body `:4002-4035` | exact |
| `schema.sql`: `citas` columns, `citas_validar_update` hardening, `retirar_miembro` `'solicitada'` | migration (trigger) | event-driven | `citas_validar_update` `:1723-1776`; `retirar_miembro` `:1395-1402` | exact |
| `schema.sql`: `actualizar_clinica` with `p_visible_en_directorio`, `p_horario` | migration (RPC) | write | its own redefinition with drop of the old signature `:5510-5520` | exact |
| `supabase/tests/rls_smoke_test.sql` T41..T66 | test (SQL) | batch | T40 block `:6904-6931`; header `:39`; footer `:6933-6945` | exact |
| `supabase/tests/verify_live_schema.sh` | test (shell) | request-response | RPC loop `:110`; payload cases `:188-189`, `:209-210`; 404 branch `:238-240` | exact |
| `lib/features/directory/domain/{clinica_directorio,resena,directorio_failure,filtro_directorio}.dart` | model + pure fn | transform | `ResumenInicio` + `InicioFailure` (`home/domain/*`); `Clinica.desdeJson` `clinic/domain/clinica.dart:17-29` | exact |
| `lib/features/directory/data/repositories/supabase_directorio_repository.dart` | service (repo) | request-response | `SupabaseInicioRepository` `home/data/supabase_inicio_repository.dart:18-54`; `_run` with offline `supabase_cobros_repository.dart:81-100` | exact |
| `lib/features/directory/presentation/providers/directorio_providers.dart` | provider | request-response | `inicio_providers.dart:17-51` | exact |
| `lib/features/client_portal/data/repositories/supabase_portal_cliente_repository.dart` | service (repo) | request-response | same as above + `crear_cita` call `supabase_cita_repository.dart:96-130` | exact |
| `lib/features/client_portal/domain/{mis_mascotas,resultado_vinculacion,vinculacion_failure}.dart` | model | n/a | `cobro_failure.dart:5-50` (`tipo` enum) | exact |
| `lib/features/client_portal/presentation/providers/portal_cliente_providers.dart` | provider | request-response + event | `inicio_providers.dart` + `CitaActions` `citas_providers.dart:65-172` | exact |
| `lib/features/client_portal/presentation/cliente_shell.dart` | component (shell) | event-driven | `home/presentation/app_shell.dart:14-85` | exact |
| `lib/features/client_portal/presentation/cliente_routes.dart` + `lib/core/router/app_router.dart` | route | n/a | `agenda_routes.dart:74-107`; `app_router.dart:67-83, 99, 109-139` | exact |
| `directory/presentation/screens/directorio_screen.dart` | component (screen) | request-response + local filter | `inicio_screen.dart:26-68` (RefreshIndicator); `elegir_cliente_sheet.dart:49-60` (local filter) | exact |
| `directory/presentation/widgets/{clinica_directorio_card,inicial_clinica,estrellas_calificacion,resumen_calificacion,resena_fila,contacto_fila}.dart` | component | n/a | `ProximaCitaFila` + `_FilaEsqueleto` `proximas_citas.dart:163-318`; `ClinicaLogo` | role-match |
| `directory/presentation/screens/clinica_detalle_screen.dart` (+ `resenas_screen.dart`) | component (screen) | request-response | `inicio_screen.dart` (blocks fail alone) + `carne_screen.dart:102-178` (sticky bottom bar) | role-match |
| `directory/presentation/widgets/resena_sheet.dart` | component (sheet) | write | `anular_cobro_sheet.dart:17-178` | exact |
| `directory/presentation/widgets/selector_estrellas.dart` | component (input) | n/a | none (closest: `AppFilterChip` 48dp targets) | **no analog** |
| `directory/presentation/widgets/contactar_clinica_sheet.dart` | component (sheet) | event (launcher) | `anular_cobro_sheet.dart` shell + `lanzadorExternoProvider` | role-match |
| `directory/presentation/screens/solicitud_cita_screen.dart` | component (form) | write | `cita_form_screen.dart:258-276, 520-660` | exact |
| `client_portal/presentation/screens/vincular_screen.dart` | component (form) | write | `anular_cobro_sheet.dart` error mapping + `datos_clinica_screen.dart:216-268` | role-match |
| `client_portal/presentation/screens/mis_mascotas_screen.dart` + widgets `grupo_clinica`, `mascota_cliente_card`, `cita_cliente_fila` | component | request-response | `proximas_citas.dart:38-111` + `inicio_screen.dart` | exact |
| `client_portal/presentation/screens/cuenta_screen.dart` | component | n/a | `mas_screen.dart:86-316` (profile card + sign-out) | exact |
| `appointments/domain/entities/solicitud_cita.dart` | model | n/a | `Cita` / `MascotaDeCita` `cita.dart:41-121` | exact |
| `appointments/data/repositories/supabase_cita_repository.dart`: `entre()` filter, `solicitudes()`, `aceptarSolicitud()`, `rechazarSolicitud()` | service (repo) | CRUD | its own `proximas()` `:51-74` and `_actualizarFila` `:185-207` | exact |
| `appointments/presentation/providers/citas_providers.dart`: `solicitudesProvider`, actions | provider | event-driven | `CitaActions.cambiarEstado` `:145-153`; `proximasCitasProvider` `inicio_providers.dart:35-51` | exact |
| `appointments/presentation/agenda_routes.dart` (`solicitudes` before `:id`) | route | n/a | `nueva` before `:id` `:74-80` | exact |
| `appointments/presentation/screens/agenda_screen.dart` (aviso) + `solicitudes_screen.dart` | component | request-response | `agenda_screen.dart:172-240`; `ProximasCitas` | exact |
| `appointments/presentation/widgets/{solicitudes_aviso,solicitud_card,aceptar_solicitud_sheet,rechazar_solicitud_sheet}.dart` | component | write | `anular_cobro_sheet.dart`; `ControlEscritura` in `agenda_screen.dart:160-169`; `TimeStepper` in `cita_form_screen.dart:629-637` | exact |
| `vaccination/presentation/screens/carne_screen.dart` (`soloLectura`) + `widgets/dosis_card.dart` | component | read | its own write hooks `carne_screen.dart:58-76, 148-175`; `dosis_card.dart:121-140` | exact |
| `lib/core/widgets/status/app_status_chip.dart`: `AppStatus.requested` | component (core) | n/a | its own `noShow` entry `:41-45, 72-75` | exact |
| `lib/core/widgets/inputs/app_text_field.dart`: new parameters | component (core) | n/a | itself `:12-105` | exact |
| `lib/core/widgets/feedback/app_bloque_error.dart` (`AppBloqueError`) | component (core) | n/a | `home/presentation/widgets/bloque_error.dart:9-64` | exact |
| `lib/core/utils/formato.dart`: `formatearCalificacion`, `conteoResenas` | utility | transform | `formatearMiles` `:128-136`; `conteoCitas` `formato_hora.dart:97-101` | exact |
| `lib/core/utils/texto.dart`: `normalizarBusqueda` | utility | transform | `_sinAcentos` `elegir_cliente_sheet.dart:20-29` (3 copies) | exact |
| `lib/core/utils/telefono_co.dart`: `enlaceLlamada` + core `wa.me` builder | utility | transform | `numeroWhatsApp` `:104-116`; `enlaceSoporte` `whatsapp_soporte.dart:13-14` | exact |
| `clinic/domain/clinica.dart`, `clinic/data/.../supabase_clinica_repository.dart`, `clinic/presentation/providers/datos_clinica_providers.dart`, `clinic/presentation/screens/datos_clinica_screen.dart` | model / repo / provider / screen | write | themselves; `Switch` row `cita_form_screen.dart:639-652` | exact |
| Delete `auth/presentation/screens/client_home_screen.dart` | n/a | n/a | n/a | n/a |
| Fakes: `test/helpers/fake_directorio.dart`, `fake_portal_cliente.dart`; extend `fake_citas.dart`, `fake_clinica.dart` | test helper | n/a | `fake_inicio.dart:15-40`; `fake_citas.dart:10-232` | exact |

---

## Pattern Assignments

### A. SQL (single file `supabase/schema.sql`, appended before `notify pgrst` at `:5691`)

#### A1. Read RPCs: `directorio_clinicas`, `directorio_clinica`, `resenas_clinica`, `mis_mascotas`

**Analog:** `cobros_resumen()` `schema.sql:5356-5382`. Copy the header comment, `drop function if exists`, `stable security definer set search_path = public` and `#variable_conflict use_column`:
```sql
drop function if exists public.cobros_resumen();
create or replace function public.cobros_resumen()
returns table (cobrado_mes bigint, por_cobrar bigint, pendientes int)
language plpgsql
stable
security definer set search_path = public
as $$
#variable_conflict use_column
declare
  v_clinica uuid := public.mi_clinica_id();
  ...
begin
  if not public.es_veterinario() or v_clinica is null then
    raise exception 'Solo un veterinario de una clínica puede ver los cobros.' using errcode = 'insufficient_privilege';
  end if;
```
**Grants**, copied from `:5688-5689`:
```sql
revoke all on function public.inicio_resumen() from public, anon;
grant execute on function public.inicio_resumen() to authenticated;
```
**Logo by plan** (allow-list expression, `carne_de_mascota` `:4031`). Reuse it verbatim in every client RPC:
```sql
'logo_path', case when coalesce((select e.logo_permitido from public._plan_efectivo(cl.id) e), false) then cl.logo_path end
```
**Author short name:** `public._nombre_corto(p.nombre)` `:2050-2056` gives "Nombre I.". Never `to_jsonb(c)` and never `c.*`.

- The RESEARCH Pattern 1 SQL is ready to paste.
- The role guard for the client RPCs is `public.es_cliente()` (new). The directory RPCs only require `auth.uid() is not null`, so vets can see them too.

#### A2. `resenas` table, RLS and column grants

- **`updated_at` trigger:** `public.tocar_updated_at()` `:44`.
- **Column-grant precedent:** `:1835` `grant update (nombre, telefono, matricula) on public.perfiles to authenticated;`. Copy it as `revoke update on public.resenas from authenticated; grant update (estrellas, comentario) on public.resenas to authenticated;`.
- **Role helper:** model `es_cliente()` on `es_veterinario()` `:1090` (the same `language sql stable security definer set search_path = public` signature).

#### A3. Write RPCs (`guardar_resena`, `vincular_cliente`, `solicitar_cita`)

- **Shape analog:** `crear_cita` `:1544`, a definer that derives clinic and owner from the row and never from a parameter.
- **Code-and-expiry analog:** `generar_codigo_vinculacion` `:361-416` (columns `codigo_vinculacion`, `codigo_expira_en`, `perfiles_id`, **not** `perfil_id`).
- **`vincular_cliente` must `return jsonb`** on expected failures and never `raise`, because a raise rolls back the attempt row (RESEARCH Pitfall 1).
- **Admin placeholder query for `solicitar_cita`:** the oldest-admin lookup in `retirar_miembro` `:1386-1390`.

#### A4. Storage policy (partial analog)

`schema.sql:3186-3194`:
```sql
drop policy if exists clinica_logos_select on storage.objects;
create policy clinica_logos_select on storage.objects
  for select to authenticated
  using (
    bucket_id = 'clinica-logos'
    and public.es_veterinario()
    and (storage.foldername(name))[1] = public.mi_clinica_id()::text
  );
```
- The new policy `clinica_logos_directorio_select` keeps the same drop/create/`to authenticated` shape and calls `public.logo_visible_para_mi(name)`.
- Permissive policies combine with OR, so the existing policy is untouched.

#### A5. `carne_de_mascota` owner branch

- Redefine at the end of the file.
- The current guard is at `:4011-4019` (`if not public.es_veterinario() or v_clinica is null then raise ... insufficient_privilege`). Replace it with the `if es_veterinario() ... elsif es_cliente() ... else raise` block from RESEARCH Pattern 5. Everything after it keeps using `v_clinica`.
- For the owner, set `foto_path` to null.

#### A6. `citas` trigger and `retirar_miembro`

- `citas_validar_update` `:1723-1776` already allows `solicitada` for reassignment (`old.estado not in ('solicitada','pendiente','confirmada')`). Redefine it at the end and add the immutability checks for `solicitada_por` / `franja_preferida` / `motivo_rechazo`. Copy the `raise exception '...' using errcode = 'check_violation'` style; `mensajeErrorCita` maps it by phrase (§D2).
- In `retirar_miembro`, add `'solicitada'` to the `estado in (...)` list near `:1400`.

#### A7. `actualizar_clinica` redefinition

**Analog:** its own last redefinition, `:5510-5520`:
```sql
drop function if exists public.actualizar_clinica(text, text, text, text, text);
create or replace function public.actualizar_clinica(p_nombre text, p_ciudad text, p_direccion text, p_telefono text, p_logo_path text, p_nit text default '__sin_cambio__')
returns jsonb
```
- Next step: `drop function if exists public.actualizar_clinica(text, text, text, text, text, text);`, then create the 8-argument version with `p_visible_en_directorio boolean default null` and `p_horario text default '__sin_cambio__'`.
- The comment at `:5507-5512` explains the PGRST203 ambiguity. Keep a single signature.
- The returned jsonb must include `visible_en_directorio` and `horario`, because `Clinica.desdeJson` reads it.

#### A8. Smoke block T41..T66

**Analog:** T40 `rls_smoke_test.sql:6904-6931`. Copy the impersonation pattern exactly:
```sql
  -- T40 (D-06): ...
  checks := checks + 1;
  begin
    perform set_config('role', 'postgres', true);
    perform set_config('request.jwt.claims', '', true);
    ...
    perform set_config('request.jwt.claims', json_build_object('sub', t_vet_col, 'role', 'authenticated')::text, true);
    perform set_config('role', 'authenticated', true);
    begin
      select * into i_row from public.inicio_resumen();
      ...
    exception when others then
      failures := failures || ('T40 ... ' || sqlstate || ': ' || sqlerrm);
    end;
    perform set_config('role', 'postgres', true);
    perform set_config('request.jwt.claims', '', true);
  exception when others then
    failures := failures || ('T40 error inesperado: ' || sqlerrm);
  end;
```
- Insert the block after `:6931` and before the "Volver a postgres y reportar" footer (`:6933`).
- Add a header line after `:39`: "-- Fase 9 (bloque T41..T66, 26 checks): ... Total esperado: 327."
- Pitfall 6: the "Gratis" fixture needs `prueba_pro_hasta = t_hoy - 1` (same update style as `:6909-6912`).

#### A9. `verify_live_schema.sh`

- Append the new RPC names to the `for rpc in ...` list at `:110`.
- Add payload cases next to `:188-189` (`actualizar_clinica)` becomes `..."p_nit":null,"p_visible_en_directorio":null,"p_horario":"__sin_cambio__"}`).
- Add the names to the protected-404 `case` at `:238-240`, or to a twin branch: `directorio_clinicas|directorio_clinica|resenas_clinica|guardar_resena|vincular_cliente|mis_mascotas|solicitar_cita|es_cliente|_clinica_en_directorio|logo_visible_para_mi`.
- The `clinica-logos` private check at `:322-333` must stay OK.

---

### B. Dart data layer

#### B1. `SupabaseDirectorioRepository` and `SupabasePortalClienteRepository`

**Analog:** `home/data/supabase_inicio_repository.dart:1-54`. It is the newest RPC-only read repo:
```dart
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../inventory/data/repositories/supabase_inventario_repository.dart'
    show esErrorDeRed;
...
const String kMensajeSinConexionLectura =
    'Sin conexión. Inténtalo de nuevo cuando tengas señal.';

class SupabaseInicioRepository {
  SupabaseInicioRepository(this._client);
  final SupabaseClient _client;

  Future<ResumenInicio> resumen() => _run(() async {
    final r = _filas(await _client.rpc('inicio_resumen'));
    if (r.isEmpty) return const ResumenInicio();
    ...
  });

  Future<T> _run<T>(Future<T> Function() op) async {
    try {
      return await op();
    } on PostgrestException {
      throw const InicioFailure(kErrorResumenInicio);
    } catch (e) {
      if (esErrorDeRed(e)) {
        throw const InicioFailure(kMensajeSinConexionLectura, sinConexion: true);
      }
      throw const InicioFailure(kErrorResumenInicio);
    }
  }

  List<Map<String, dynamic>> _filas(Object? r) => [
    for (final f in (r as List? ?? const [])) f as Map<String, dynamic>,
  ];
}
```
- Use the `_run` overload with a per-call generic message and an `on PostgrestException catch (e) => mapper(e)` branch from `supabase_cobros_repository.dart:81-96`. Writes need distinct messages, such as 42501 giving "Solo los dueños de mascotas pueden dejar reseñas."
- **Offline text:** reuse the exact string. Each feature keeps its own `const` (precedent: both `home/` and `billing/` declare `kMensajeSinConexionLectura`). Features cannot import `home/`.
- **jsonb RPCs** (`directorio_clinica`, `vincular_cliente`, `mis_mascotas`) return a `Map`. Read them with `Map<String, dynamic>.from(r as Map)`, as `supabase_clinica_repository.dart:72` does.
- **Numeric parsing:** `(f['calificacion'] as num?)?.toDouble()`, where null means "Sin reseñas"; and `(f['resenas'] as num?)?.toInt() ?? 0`. Same style as `inicio` `:29-31`.
- **Delete a review:** `.from('resenas').delete().eq('clinica_id', id).eq('autor_id', uid).select('id')`. The empty-result check copies `_actualizarFila` `supabase_cita_repository.dart:190-197` (RLS silently hides foreign rows, so 0 rows must not count as success).
- **`vincular_cliente`:** use the RESEARCH "Vinculación: resultado sin excepción" snippet, mapping to `VinculacionFailure(tipo: ...)` (§B2).

#### B2. Failures

**Analog with a type enum:** `billing/domain/cobro_failure.dart:5-50`. **Analog with a single flag:** `home/domain/inicio_failure.dart`.
```dart
class InicioFailure implements Exception {
  const InicioFailure(this.message, {this.sinConexion = false});
  final String message;
  final bool sinConexion;
  @override
  String toString() => message;
}
```
- `DirectorioFailure(message, {sinConexion})` uses the `InicioFailure` shape. `AppBloqueError` switches its icon on `sinConexion`.
- `VinculacionFailure(message, {required TipoVinculacion tipo})` uses the `CobroFailure` shape, with an enum `{ invalido, limite, sinConexion, otro }`, plus `yaVinculado` if conflict 2 is accepted.
- `PortalFailure` covers `mis_mascotas` and `solicitar_cita`.
- Vet-side request errors stay in `CitaFailure` (`appointments/domain/cita_failure.dart`). `ConLimitePlan` is needed for LP004.

#### B3. Entities

- **Analog:** `Clinica.desdeJson` `clinic/domain/clinica.dart:17-29`, with empty-string normalization:
  ```dart
  factory Clinica.desdeJson(Map<String, dynamic> json) {
    final logo = json['logo_path'] as String?;
    return Clinica(
      id: json['id'] as String,
      nombre: json['nombre'] as String? ?? '',
      ...
      logoPath: (logo == null || logo.isEmpty) ? null : logo,
  ```
- `ClinicaDirectorio`, `Resena`, `GrupoMisMascotas` and `SolicitudCita` follow this pattern, with `///` doc comments (domain entities are documented).
- `SolicitudCita` reuses `MascotaDeCita` (`cita.dart:41-54`) and the `nombresMascotas` join logic (`cita.dart:109-114`).
- The time on a request card or row comes from `franjaPreferida` (`'manana'|'tarde'`), never from `fechaHora`.
- **Pure filter** `filtro_directorio.dart`: Dart only, no Flutter import, like `appointments/domain/cita_solapes.dart`.

#### B4. Providers

**Analog:** `home/presentation/providers/inicio_providers.dart:17-51`:
```dart
final inicioRepositoryProvider = Provider<SupabaseInicioRepository>((ref) {
  return SupabaseInicioRepository(ref.watch(supabaseClientProvider));
});

final inicioResumenProvider = FutureProvider.autoDispose<ResumenInicio>((ref) {
  AlReanudar.enRef(ref, ref.invalidateSelf);
  ref.watch(inicioRevisionProvider);
  return ref.watch(inicioRepositoryProvider).resumen();
});
```
- **Provider list:**
  - `directorioProvider` (autoDispose);
  - `clinicaDetalleProvider` (`.family<…, String>`);
  - `resenasClinicaProvider` (paged, family);
  - `misMascotasProvider`, with `AlReanudar.enRef` per UI-SPEC's invalidation table;
  - `solicitudesProvider`, with `AlReanudar.enRef` and watching `citasRevisionProvider`.
- **Actions class:** copy `CitaActions` (`citas_providers.dart:62-172`). It is a non-`autoDispose` `Provider` that holds a `Ref` and does its invalidation in `finally`:
  ```dart
  Future<void> cambiarEstado(String citaId, EstadoCita nuevo) async {
    try {
      await _ref.read(citaRepositoryProvider).cambiarEstado(citaId, nuevo);
      _refrescar(citaId);
      _ref.read(citasRevisionProvider.notifier).incrementar();
    } finally {
      _ref.read(inicioRevisionProvider.notifier).incrementar();
    }
  }
  ```
  - `ResenaActions` (guardar, borrar) invalidates detail, reviews and directory.
  - `PortalActions` (vincular, solicitar) invalidates Mis mascotas and detail.
  - Accept and reject are added **to `CitaActions` itself** (§D3).

---

### C. Core additions (one core plan, Wave 1, before any feature plan)

#### C1. `AppStatus.requested`

**File:** `lib/core/widgets/status/app_status_chip.dart`. Add `requested` to the enum at `:7`, to `_spec` (`:20-46`) and to `_tonos` (`:54-77`).
- **Copy the `noShow` entry**, which is already neutral:
  ```dart
  AppStatus.noShow => (
    color: AppColors.textMuted,
    icon: Icons.person_off_outlined,
    label: 'No asistió',
  ),
  ...
  AppStatus.noShow => (
    icono: ColoresTema.textoTenue(context),
    texto: ColoresTema.textoTenue(context),
  ),
  ```
- **UI-SPEC tone:** `textoSecundario` for text and icon, on `superficieSuave`.
- **Light-mode wrinkle:** `_tonos` returns `(icono: color, texto: color)` for every status in light mode (`:55-57`), and the tint is `spec.color.withValues(alpha: 0.1)` (`:89`). For a truly neutral chip, either:
  - make `_spec.color = AppColors.textSecondary`, so light mode is right automatically and dark mode uses the `ColoresTema.textoSecundario` branch; or
  - special-case the fill.

  Recommended: the first option. No new token is needed.
- **Hazard:** `test/contraste_oscuro_core_test.dart:14-20` (`_estadosLight` map) loops every status. Add `AppStatus.requested: (AppColors.textSecondary, 'Solicitada')` in the same plan.

#### C2. `AppTextField` additions

**File:** `lib/core/widgets/inputs/app_text_field.dart:12-105`.
- The constructor (`:13-38`) and the `TextFormField` call (`:76-100`) gain `readOnly`, `onTap`, `minLines`, `autofillHints`, `style` and `mostrarContador`.
- Today `counterText: maxLength == null ? null : ''` (`:95`) hides the counter. With `mostrarContador`, keep `counterText: ''`, so Material's counter stays hidden. Then render a right-aligned `Text('${formatearMiles(n)}/${formatearMiles(max)}')` under the field, in `ColoresTema.textoTenue` (at the limit: `textoSecundario`, UI-SPEC §Color).
- That needs a `ValueListenableBuilder` on `controller`. When `mostrarContador` is true, assert `controller != null`.
- **Semantics:** wrap the counter in `ExcludeSemantics` and set the hint on the existing `Semantics(label: label, …)` at `:74`.
- Add `MaxLengthEnforcement.enforced` (already the default) and `minLines` handling. `maxLines: obscureText ? 1 : maxLines` (`:82`) stays.
- **Default `false` must leave every existing field pixel-identical.** Datos de la clínica, the review sheet, the request form and the reject sheet all depend on this.

#### C3. `AppBloqueError` (moved to core)

**Analog:** `home/presentation/widgets/bloque_error.dart:9-64`. Copy it, but:
- change the type from `InicioFailure failure` to plain parameters `({required String mensaje, required bool sinConexion, required VoidCallback onReintentar, bool cargando})`, because core cannot import `home/`;
- replace `InicioColores.secundario` with `ColoresTema.textoSecundario`.

Body to keep:
```dart
return AppCard(
  padding: const EdgeInsets.all(AppSpacing.md),
  child: Row(children: [
    ExcludeSemantics(child: Icon(failure.sinConexion ? Icons.wifi_off : Icons.error_outline, size: 20, color: color)),
    const SizedBox(width: AppSpacing.sm),
    Expanded(child: Semantics(liveRegion: true, child: Text(failure.message, style: ...bodyLarge?.copyWith(color: color)))),
    AppButton(label: 'Reintentar', variant: AppButtonVariant.text, expand: false, isLoading: cargando, onPressed: onReintentar),
  ]),
);
```
- Migrating Inicio's `BloqueError` to it is optional. If it is done, it touches `proximas_citas.dart`, `metricas_mes.dart` and `inicio_screen.dart`, which means a separate plan and an ownership hazard.

#### C4. `formatearCalificacion`, `conteoResenas` (`lib/core/utils/formato.dart`)

**Analogs:** `formatearMiles` `formato.dart:128-136` and `conteoCitas` `formato_hora.dart:97-101`:
```dart
String conteoCitas(int n) => switch (n) {
      0 => 'Sin citas',
      1 => '1 cita',
      _ => '$n citas',
    };
```
- `formatearCalificacion(double v) => v.toStringAsFixed(1).replaceAll('.', ',');` returns "4,6" and "5,0". The server already rounds (REV-05); never recompute.
- `conteoResenas(int n) => n == 1 ? '1 reseña' : '${formatearMiles(n)} reseñas';`
- Tests extend the existing `test/formato_test.dart`.

#### C5. `normalizarBusqueda` (`lib/core/utils/texto.dart`) and the core `wa.me` builder

- **Search analog:** `elegir_cliente_sheet.dart:20-29`, one of 3 identical copies (also `producto_cobro_sheet.dart:32` and `biologico_picker_sheet.dart:18`):
  ```dart
  String _sinAcentos(String s) {
    const de = 'áàäâéèëêíìïîóòöôúùüûñ';
    const a = 'aaaaeeeeiiiioooouuuun';
    final b = StringBuffer();
    for (final c in s.toLowerCase().split('')) {
      final i = de.indexOf(c);
      b.write(i < 0 ? c : a[i]);
    }
    return b.toString();
  }
  ```
  - Rename it `normalizarBusqueda` and add `.trim()` plus whitespace collapse.
  - Replacing the 3 private copies is optional. If done, those 3 files join the hazard list.
  - **Do not** put it in `core/data/busqueda.dart`. That file holds `sanitizarBusqueda` for PostgREST `.or()`, which has a different purpose.
- **`wa.me` analog:** 3 identical copies exist: `whatsapp_soporte.dart:13-14` `enlaceSoporte`, `whatsapp_recordatorio.dart:35-36` `whatsappUri` and `invitacion_card.dart:43`.
  ```dart
  /// Usa `encodeComponent` y no el mapa de parámetros de `Uri`, que codifica el
  /// espacio como `+` y WhatsApp lo muestra literal.
  Uri enlaceSoporte(String numero, String mensaje) =>
      Uri.parse('https://wa.me/$numero?text=${Uri.encodeComponent(mensaje)}');
  ```
  - **Correction to RESEARCH Pattern 10:** do **not** use `Uri.https('wa.me', '/$n', {'text': m})`, because it encodes spaces as `+`.
  - Name the core helper `enlaceWhatsApp(String numero, String mensaje)` in `lib/core/utils/whatsapp.dart` (or in `telefono_co.dart`).
  - The old helpers may delegate to it later, which is optional.
- **`enlaceLlamada`:** add it to `telefono_co.dart` next to `numeroWhatsApp` `:104-116`, with the same `switch (normalizarTelefono(raw).clase)` shape. It returns `Uri.parse('tel:+${r.guardado}')` for `celularCo`/`fijoCo` (guardado is `57…`), `tel:${r.guardado}` for international, and null otherwise. Extend `test/telefono_co_test.dart`.

---

### D. Vet side: requests

#### D1. `entre()` filter (required, same release as the first request)

**File:** `supabase_cita_repository.dart:28-44`. Add one line:
```dart
final rows = await _client
    .from('citas')
    .select(_select)
    .neq('estado', 'solicitada') // Fase 9: una solicitud no ocupa agenda (D-08)
    .gte('fecha_hora', inicioUtc.toUtc().toIso8601String())
    .lt('fecha_hora', finUtc.toUtc().toIso8601String())
    .order('fecha_hora');
```
- Update the doc comment at `:27`, as `proximas()` does at `:46-50`.
- **Test analog:** `test/supabase_cita_repository_test.dart:43-63` (`_repoQueGuarda` + `req.url.queryParameters`). Assert `q['estado'] == 'neq.solicitada'`. Note that `fecha_hora` appears twice (gte + lt), so assert it with `req.url.queryParametersAll['fecha_hora']`.

#### D2. `solicitudes()` and error copy

- Copy `proximas()` `:51-74` for the shape: `try` / `on PostgrestException` → `CitaFailure(_messageFor(e), limite: limitePlanDe(e))` / `if (esErrorDeRed(e)) rethrow;`.
- Use RESEARCH's select string (`.eq('estado','solicitada').order('created_at', ascending: true)`). The default order is **descending**, as the comment at `:61-62` warns, so pass `ascending: true` explicitly.
- Add the new trigger phrases to `mensajeErrorCita` `:266-320`, inside the `'23514'` branch. Follow the rule at `:258-264` (most specific phrase first, trigger guards first).

#### D3. `aceptarSolicitud` / `rechazarSolicitud` (repo + actions)

**Repo analog:** `_actualizarFila` `:185-207`:
```dart
final filas = await _client.from('citas').update(valores).eq('id', citaId).select('id');
if ((filas as List).isEmpty) {
  throw const CitaFailure('Esta cita ya no existe.');
}
```
- **Recommended variant:** a private `_actualizarSolicitud(id, valores)` that adds `.eq('estado', 'solicitada')`. An empty result throws `CitaFailure('Esta solicitud ya fue atendida.')`, which gives UI-SPEC §10.3's copy and its close-and-refresh behavior.
- **Accept payload:** `{'estado': confirmar ? 'confirmada' : 'pendiente', 'fecha_hora': utc, 'veterinario_id': miId}`.
- **Reject payload:** `{'estado': 'cancelada', 'motivo_rechazo': blancoANull(motivo)}`. `blancoANull` is at `formato.dart:11`.
- **Actions:** add these to `CitaActions` (`citas_providers.dart:65-170`), mirroring `cambiarEstado` `:145-153`. Also `_ref.invalidate(solicitudesProvider)` and `_ref.invalidate(agendaSemanaProvider)`.

#### D4. `agenda_routes.dart`

**Analog:** `:70-80`, whose comment already states the rule ("static child segments MUST precede `:id`"):
```dart
final GoRoute agendaRoute = GoRoute(
  path: '/agenda',
  ...
  routes: [
    _nuevaCita(path: 'nueva', ruta: '/agenda/nueva'),
    GoRoute(path: ':id', ...
```
Insert `GoRoute(path: 'solicitudes', builder: (_, _) => const SolicitudesScreen())` after `nueva` and before `':id'`.

#### D5. `SolicitudesAviso` in `AgendaScreen`

- **Insertion point:** `agenda_screen.dart:172-182`, as the first child of the body `Column` before `NotificacionesBanner()`, or right after it (UI-SPEC: "first item of the Agenda body, above the DayStrip / week header").
- It is a `ConsumerWidget` that watches `solicitudesProvider` and returns `SizedBox.shrink()` on loading, error or 0.
- Card pattern: `AppCard(onTap: () => context.push('/agenda/solicitudes'))`. Chevron row: `ProximasCitas` "Ver agenda" `proximas_citas.dart:88-100`.
- Pluralize with a `switch` like `conteoCitas`.

#### D6. Solicitudes screen + `SolicitudCard`

- **Screen analog:** `ProximasCitas` `proximas_citas.dart:38-111`, which has the four-way branch (error with no data → error block; null → skeletons; empty → empty state; data → rows):
  ```dart
  if (citas == null && async.hasError) { cuerpo = BloqueError(...onReintentar: () => ref.invalidate(proximasCitasProvider)); }
  else if (citas == null) { cuerpo = const Column(children: [_FilaEsqueleto(), SizedBox(height: AppSpacing.sm), _FilaEsqueleto()]); }
  else if (citas.isEmpty) { cuerpo = const _SinCitas(); }
  else { cuerpo = _Filas(...); }
  ```
  - Day separators come from `encabezadoDia(dia, hoy)` (`formato_hora.dart:89-95`).
  - Pull-to-refresh: `RefreshIndicator(color: colorScheme.primary, backgroundColor: colorScheme.surface, ...)`, as in `inicio_screen.dart:165-170`.
- **Padlock on the buttons:** copy `agenda_screen.dart:160-169`:
  ```dart
  ControlEscritura(
    puedeEscribir: puede,
    label: 'Vacunar',
    onTap: _vacunar,
    child: IconButton(icon: Icon(iconoEscritura(puede, Icons.vaccines_outlined)), ...),
  ),
  ```
  - The callback runs `asegurarEscritura(context, ref, plan: ref.read(miPlanProvider).value)` first, as `agenda_screen.dart:103-113` does, which opens `LimitePlanSheet` in read-only mode.
- **Call shortcut:** `ref.read(lanzadorExternoProvider).abrir(enlaceLlamada(tel)!)`.

#### D7. `AceptarSolicitudSheet` / `RechazarSolicitudSheet`

- **Sheet analog:** `billing/presentation/widgets/anular_cobro_sheet.dart:17-178`. Copy:
  - the `show…Sheet` function that captures `ScaffoldMessenger.of(context)` **before** opening (`:17-25`), with `isScrollControlled: true, showDragHandle: true`;
  - `_guardando` / `_error` state, `if (_guardando) return;`, `Navigator.of(context).pop()`, then `messenger..hideCurrentSnackBar()..showSnackBar(...)` (`:55-81`);
  - `on CobroFailure catch (e)`, then `manejarLimitePlan(context, ref, e)`, then the switch on the failure type (`:82-101`);
  - padding `EdgeInsets.only(left/right: lg, bottom: MediaQuery.viewInsetsOf(context).bottom + lg)` + `SingleChildScrollView` (`:118-124`);
  - destructive confirm + text "Volver" (`:160-172`).
- **Do NOT copy** `AppColors.textSecondary` / `AppColors.destructive` for text (`:109, :156`). Those are light-only (SW-07); use `ColoresTema.textoSecundario`, and an `error_outline` icon for the inline error (UI-SPEC §5.3).
- **Accept sheet fields:**
  - date: `_elegirFecha` `cita_form_screen.dart:262-278` (`showDatePicker`, `firstDate` = `diaBogota(clock)`, result → `DateTime.utc(y,m,d)`);
  - time: `TimeStepper(minutos:, habilitado:, ayuda:, fin: 'Termina a las ${TimeStepper.formato(minutos + dur)}', onCambio:)` (`cita_form_screen.dart:629-637`);
  - duration: `duracionPorDefecto(motivo)`;
  - instant: `deBogota(y, m, d, 0, minutos)` (`cita_form_screen.dart:343`);
  - estado chips: `AppFilterChip`s in a `Wrap` (`:578-592`);
  - overlap hint: `solapesCon(...)` from `cita_solapes.dart` (`cita_form_screen.dart:346-352`) over `agendaSemanaProvider(lunesDeSemana(dia))`.
- **"Avisar por WhatsApp" snackbar action:** core `enlaceWhatsApp` + `numeroWhatsApp(cliente.telefono)`, opened with `lanzadorExternoProvider.abrir`.

---

### E. Client side

#### E1. Client shell (`cliente_shell.dart`)

**Analog:** `home/presentation/app_shell.dart:14-85`. Copy the `build` exactly, with 3 destinations:
```dart
Widget build(BuildContext context) => Scaffold(
  body: navigationShell,
  bottomNavigationBar: NavigationBar(
    selectedIndex: navigationShell.currentIndex,
    onDestinationSelected: (index) => navigationShell.goBranch(
      index,
      initialLocation: index == navigationShell.currentIndex,
    ),
    destinations: const [
      NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'Inicio'),
      ...
```
- Use `storefront_outlined/storefront` "Veterinarias", `pets_outlined/pets` "Mis mascotas" and `person_outline/person` "Cuenta".
- **Do not copy** the `didUpdateWidget` hook (`:30-45`). It invalidates `miPlanProvider` and `inicioRevisionProvider`, which are vet-only (RESEARCH anti-pattern: reusing `AppShell` triggers vet providers).
- The client shell can be a plain `StatelessWidget`. Optionally invalidate `misMascotasProvider` when tab 1 gains focus, with the same post-frame pattern as `:37-43`.

#### E2. Router (`app_router.dart` + `cliente_routes.dart`)

- **Redirect** at `app_router.dart:67-69`:
  ```dart
  if (!profile.esVeterinario) {
    return location == '/cliente' ? null : '/cliente';
  }
  ```
  becomes `location == '/cliente' || location.startsWith('/cliente/') ? null : '/cliente'`.
- **Vet exit** at `:76-83`: remove `'/cliente'` from `vetExitPaths` and add `if (location == '/cliente' || location.startsWith('/cliente/')) return '/inicio';`.
- **Routes:** replace `GoRoute(path: '/cliente', builder: (_, _) => const ClientHomeScreen())` (`:99`) and its import (`:7`) with `clienteShellRoute` from `cliente_routes.dart`.
- **Shell pattern:** copy `:109-139`. Branch-root routes and nested child routes follow `agenda_routes.dart:74-107` (a top-level `final GoRoute` / `final StatefulShellRoute` in the feature's `*_routes.dart`, imported by the router).
- **Carné under the client prefix:** `/cliente/carne/:mascotaId`. The vet's `/carne/:mascotaId` (`vacunacion_routes.dart:14-20`) is unreachable for a CLIENTE, because the redirect bounces it.
- **Branch-push rule:** read `vacunacion_routes.dart:7-11` and `agenda_routes.dart:49-53` (G5). A route pushed from inside a branch must be a child of that branch, or a top-level route pushed from a top-level route; mixing them duplicates shell keys.
  - If `/cliente/vincular` sits outside the shell (full screen, as RESEARCH says), push it only with `context.push('/cliente/vincular')` from branch pages. It must not push branch routes back. On success, use `context.go('/cliente/mascotas')` (UI-SPEC §7.2 already says `pop` then `go`).
- go_router 17.3.0 handles sibling-prefix routes correctly (RESEARCH Pattern 8, `match.dart:278-282`).

#### E3. Directory screen

- **Pull-to-refresh and list:** `inicio_screen.dart:165-206`:
  ```dart
  return RefreshIndicator(
    color: colorScheme.primary,
    backgroundColor: colorScheme.surface,
    onRefresh: _refrescar,
    child: ListView(physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.md, AppSpacing.md, AppSpacing.xl), children: [...]),
  );
  ```
  UI-SPEC wants a `CustomScrollView`. `ListView` with the same physics is fine for small volumes.
- **Local filter:** `elegir_cliente_sheet.dart:49-60`:
  ```dart
  final q = _busquedaCtrl.text.trim();
  final qn = _sinAcentos(q);
  final lista = (clientes.value ?? const <Cliente>[])
      .where((c) => qn.isEmpty || _sinAcentos(c.nombre).contains(qn) || c.telefono.contains(qn))
      .toList();
  ```
  Move the logic to the pure `filtrarDirectorio` (`directory/domain/filtro_directorio.dart`) using `normalizarBusqueda`, and keep the server order.
- **City chips:** `Wrap`/horizontal `SingleChildScrollView` of `AppFilterChip(label:, selected:, onTap:)` (`app_filter_chip.dart:17-26`), like `cita_form_screen.dart:578-592`.
- **Skeleton:** `_FilaEsqueleto` `proximas_citas.dart:273-318`. Static bars `Container(height: 16, constraints: BoxConstraints(maxWidth: w), decoration: BoxDecoration(color: …, borderRadius: …radiusSm))` inside `ExcludeSemantics` + `AppCard`. The color must be `ColoresTema.superficieSuave` (`InicioColores.esqueleto` is the same pair but lives in `home/`).
- **Offline/error:** `AppBloqueError` (§C3).

#### E4. Detail, cards, reviews

- **`ClinicaDirectorioCard`:** an `AppCard(onTap:)` row like `ProximaCitaFila` (`proximas_citas.dart:163-270`), with merged `Semantics` (`:225`), a chevron in `ExcludeSemantics` (`:97`), and `ColoresTema` text tones.
- **Logo fallback:** `ClinicaLogo` `clinica_logo.dart:52-71` returns `SizedBox.shrink()` when there is no path **and on error** (`:52, :65, :69`). UI-SPEC wants `InicialClinica` in both cases. Options:
  - add an optional `Widget? fallback` to `ClinicaLogo` (default null keeps vet behavior). This touches the `clinic/` file and creates a hazard with the Datos de la clínica plan;
  - or write a directory-local `LogoODirectorio` that watches `clinicaLogoUrlProvider(path)` (`clinica_providers.dart:26-29`) and renders `CachedNetworkImage(errorWidget: (_, _, _) => InicialClinica(...))`.

  Recommended: the local widget, so `clinic/` is not touched.
- **Note on shape:** `ClinicaLogo` is a rounded square (`radiusSm`, `:33-36`). UI-SPEC's initial avatar is a circle. Keep the logo square and the initial round, as specified.
- **Sticky CTA bar:** `carne_screen.dart:148-175`, a `SafeArea(top: false, child: Padding(all md, child: AppButton(...)))` below the scrolling body. Use `bottomNavigationBar:` with a top border in `ColoresTema.borde`.
- **Detail blocks fail alone:** each section uses the `ProximasCitas` four-way branch; reviews have their own provider.
- **`ResenaSheet`:** the `anular_cobro_sheet.dart` shell (§D7), plus `isDismissible: !_guardando`. The delete dialog uses `showDialog` + `AlertDialog` with `AppButton.text` / `AppButton(variant: destructive)`. The "Regenerar enlace" dialog in `compartir_carne_sheet.dart:128-145` shows the project's `AlertDialog` style.
- **`SelectorEstrellas` (no analog):** 5 × `SizedBox.square(dimension: 48)` + `InkResponse`/`IconButton`, each wrapped in `Semantics(button: true, selected: i == valor, label: …)` and `Tooltip`. Star color: `primaryStrong` in light, `primaryHover` in dark. No `ColoresTema` helper exists, so add a private `_tonoEstrella(context)` in `estrellas_calificacion.dart` following the `ColoresTema._oscuro` pattern (`colores_tema.dart:17-18`), shared by both star widgets.
- **`ContactarClinicaSheet` / `ContactoFila`:** `ref.read(lanzadorExternoProvider).abrir(uri)` (`lanzador_externo.dart:9`, fallback to the browser is acceptable here). If it returns `false`, show the snackbar. Tests use `test/helpers/fake_url_launcher.dart` (`FakeLanzadorExterno.abiertos` / `metodos`).

#### E5. `CarneScreen(soloLectura: true)`

**File:** `vaccination/presentation/screens/carne_screen.dart`.
- **Constructor** `:29-38`: add `this.soloLectura = false` with a `///` doc.
- **Write hooks to gate:**
  - `:162-171`, the `ControlEscritura(… 'Registrar dosis' …)` block. Omit it entirely when `soloLectura` is true (no padlock, UI-SPEC §8.4);
  - `:155-160`, "Compartir carné". When `soloLectura`, call a **direct PDF** path instead of `_compartir()`/`showCompartirCarneSheet`. That sheet watches `enlaceCarneProvider` (`compartir_carne_sheet.dart:165`), which calls `obtener_o_crear_enlace_carne` (a write; it fails for a CLIENTE). Reuse the body of `_pdf` (`compartir_carne_sheet.dart:98-121`: `carnePdfServiceProvider.generar(carne:, generadoEn:)` → `compartirPdfProvider(bytes:, filename: CarnePdfService.nombreArchivo(...))`). Extract it to a top-level helper in `carne_pdf_providers.dart` so both call sites share it;
  - `initState` `abrirCompartir` (`:46-53`): ignore it when `soloLectura`;
  - `DosisCard` "Anular dosis" `PopupMenuButton` (`dosis_card.dart:121-140`): add `soloLectura` to `DosisCard` (constructor `:20-26`) and pass it from `_Grupo` (`carne_screen.dart` ~`:330`). Hide the menu when true.
- **Data:** `carneProvider(mascotaId)` (`vacuna_providers.dart:26-31`) calls the RPC `carne_de_mascota`, which works for the owner once A5 lands.
- **PDF logo:** `clinicaLogoDatasource.descargar` (`clinica_logo_datasource.dart:56-64`) works once A4 lands.
- **Tests:** extend the existing `test/carne_screen_test.dart` / `compartir_carne_sheet_test.dart` (`_PdfFalso implements CarnePdfService` at `:25`).

#### E6. Request form (`solicitud_cita_screen.dart`)

- **Analog:** `cita_form_screen.dart:520-660`: `Scaffold(appBar: AppTopBar(...), body: SingleChildScrollView(padding: all md, child: Column(...)))`, with a `titulo(t)` helper:
  ```dart
  Widget titulo(String t) => Padding(
    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
    child: Text(t, style: textTheme.labelLarge),
  );
  ```
- **Pet and franja chips:** `Wrap(spacing: sm, runSpacing: sm, children: [for … AppFilterChip(label:, selected:, onTap:)])` (`:578-592`).
- **Date:** `_elegirFecha` (`:262-278`) with `lastDate = hoy + 60`. Show the value with the new `AppTextField(readOnly: true, onTap: _elegirFecha, prefixIcon: Icons.event_outlined)`, formatted `'${nombreDiaLargo(d)}, ${formatearFecha(d)}'` (`formato_hora.dart:48`, `formato.dart:23`). Before the core plan lands, the precedent is the `InkWell` row at `:613-627`.
- **Payload:** `p_fecha` as a `yyyy-mm-dd` string of the Bogotá day, the same as `_yyyyMmDd` in `agenda_screen.dart`, sent as a plain date (RESEARCH Pitfall 10).
- **Success:** `context.pop()` + snackbar + `ref.invalidate(misMascotasProvider)`.

#### E7. Linking screen

- **Form-state and error analog:** `datos_clinica_screen.dart:216-268` (`setState` errors, `_guardando`, `on ClinicaFailure catch (e)` → `_error = e.message`).
- **Error mapping:** a switch on `tipo`, copied from `anular_cobro_sheet.dart:87-100`.
- **Formatter:** the custom `TextInputFormatter` precedent is `_UnSoloGuion` at `datos_clinica_screen.dart:413`. Write a `_SoloDigitos6` that strips non-digits and then truncates to 6, so "123 456" normalizes.
- The field needs `autofillHints: [AutofillHints.oneTimeCode]` and `style:`. These are new `AppTextField` parameters (core plan).

#### E8. Mis mascotas and Cuenta

- **Mis mascotas:** the `ProximasCitas` branch (§D6). Each `GrupoClinica` handles its own citas error. Ages use `formatearEdad` (`formato.dart:118`); dates use `encabezadoDia` + `hora12`; chips use `AppStatusChip` (+ `requested`). Map `estado` strings to `AppStatus` with a local function, like `estado_cita_ui.dart:5-11`. Don't route through `EstadoCita`.
- **Cuenta:** `mas_screen.dart:93-117` profile `AppCard` row and `:307-312` sign-out:
  ```dart
  AppButton(
    label: 'Cerrar sesión',
    icon: Icons.logout,
    variant: AppButtonVariant.outline,
    onPressed: () => ref.read(authProfileProvider.notifier).signOut(),
  ),
  ```
  UI-SPEC wants the `text` variant. Name and email come from `authProfileProvider.value` (`AuthProfile.nombre/email`).

---

### F. Datos de la clínica (D-05)

| Layer | Anchor | Change |
|---|---|---|
| `clinic/domain/clinica.dart:6-60` | constructor, `desdeJson` `:17-29`, `copyWith` `:41-59` | add `visibleEnDirectorio` (default `true`, `json['visible_en_directorio'] as bool? ?? true`) and `horario` (empty string → null, like `nit`) |
| `supabase_clinica_repository.dart` | `columnasClinica` `:17-18`, `paramsActualizarClinica` `:33-48`, `actualizar` `:52-80` | add the columns; the params always send `p_visible_en_directorio` and `p_horario` (full replacement, like `p_nit`, per the comment at `:46`) |
| `datos_clinica_providers.dart` | `GuardarDatosClinica.call` `:38-101` | 2 new named parameters passed through; also `invalidate` the directory providers? No: the vet never watches them, so skip it |
| `datos_clinica_screen.dart` | `_Formulario` state `:156-189`; the field list between Teléfono `:374-379` and NIT `:381-393`; before "Guardar cambios" `:402` | a horario `TextEditingController`, `AppTextField(maxLength: 200, maxLines: 3, mostrarContador: true, helperText: …)`, a `bool _visible` and a "Directorio" block |
| `_SoloLectura` (non-admins) `:100-145` | `fila(...)` list `:134-137` | add a horario row and a read-only visibility line or disabled `Switch`. **Non-admins never see `_Formulario`** (`:73`), so the "disabled switch" in UI-SPEC §11 goes here |

**Switch row precedent** (`cita_form_screen.dart:639-652`; the SW-01 exemption is recorded):
```dart
ConstrainedBox(
  constraints: const BoxConstraints(minHeight: 48),
  child: Row(children: [
    Expanded(child: Text('A domicilio', style: textTheme.bodyLarge)),
    Switch(value: _domicilio, onChanged: (v) => _toggleDomicilio(v, cliente)),
  ]),
),
```
- Wrap it in `MergeSemantics`.
- In new lines, replace `AppColors.textMuted` / `textSecondary` (used at `:116, :140, :306`) with `ColoresTema`. Leave existing lines as they are unless this plan owns a sweep.
- **Tests:** `test/clinica_contrato_test.dart:41-120` (`paramsActualizarClinica` contract; add assertions that the new keys are always present) and `test/helpers/fake_clinica.dart:18-62` (`FakeClinicaRepository implements SupabaseClinicaRepository`; its `actualizar` signature must gain the 2 parameters **in the same plan** or compilation breaks).

---

## Shared Patterns

### Error handling (data layer)
- **Source:** `supabase_inicio_repository.dart:35-49` + `supabase_cobros_repository.dart:81-96`.
- **Apply to:** both new repos and the new `SupabaseCitaRepository` methods.
- **Rules:**
  - two-tier catch: `on PostgrestException` → mapped Spanish message; `catch (e)` → `esErrorDeRed(e)` gives the offline text, anything else the generic text;
  - the UI catches only its own `*Failure`;
  - never show `e.toString()` or `e.message` from the SDK.

### Provider and repository wiring
- **Source:** `inicio_providers.dart:17-28`, `citas_providers.dart:13-15`, `supabase_client_provider.dart`.
- **Rules:** the repo provider is derived from `supabaseClientProvider` (the only place that touches `Supabase.instance`); reads are `FutureProvider.autoDispose(.family)`; writes go through an actions class holding a `Ref`, not autoDispose.

### Refresh on resume, focus or pull
- **Source:** `AlReanudar.enRef(ref, ref.invalidateSelf)` (`core/data/al_reanudar.dart:23-27`), used in `inicio_providers.dart:25` and `plan_providers.dart:25`.
- **Apply to:** `misMascotasProvider`, `solicitudesProvider`, and optionally `directorioProvider`.
- **Rule:** never use `AppLifecycleListener` (see the doc at `:8-14`).

### Invalidation in `finally`
- **Source:** `CitaActions` `citas_providers.dart:80-101, 145-153`.
- **Apply to:** accept, reject, review save/delete, link, request.
- **Rule:** `inicioRevisionProvider` is incremented in `finally` on the vet side only.

### Read-only padlock (vet side only)
- **Source:** `ControlEscritura` (`plan/presentation/widgets/control_escritura.dart:11-35`) + `iconoEscritura` / `asegurarEscritura` (`limite_plan_gate.dart:33, 146`) + `puedeEscribirProvider` (`plan_providers.dart:45-47`).
- **Apply to:** Aceptar and Rechazar only.
- **Rule:** client screens never read `miPlanProvider` or `puedeEscribirProvider`. For a CLIENTE they return null / `true` (`plan_providers.dart:27-31`), and that is exactly why `CarneScreen` needs `soloLectura`.

### Dark-mode-safe colors
- **Source:** `ColoresTema` (`core/theme/colores_tema.dart:14-44`): `textoSecundario`, `textoTenue`, `superficieSuave`, `borde`. Link-style text uses the theme's text-button color (`app_theme.dart:110-113`, `primaryText` / `primaryHover`); `textoDinero` gives the same pair if a plain `Text` needs it.
- **Apply to:** every new file.
- **Rule:** no `AppColors.text*` / `AppColors.destructive` as a text color (SW-07). The sheets copied from `anular_cobro_sheet.dart` must be fixed while copying.

### Formats
- `formatearFecha` (`formato.dart:23`), `formatearMiles` (`:128`), `formatearEdad` (`:118`), `hora12` / `diaCorto` / `nombreDiaLargo` / `encabezadoDia` (`formato_hora.dart:42-95`), and `diaBogota` / `deBogota` / `lunesDeSemana` (`zona_bogota.dart`).

### External apps
- `lanzadorExternoProvider` (`core/utils/lanzador_externo.dart:44-46`), `numeroWhatsApp`, the new `enlaceLlamada`, and the core `enlaceWhatsApp`. Faked by `test/helpers/fake_url_launcher.dart`.

---

## Test Finders Affected by the `entre()` and `EstadoCita` Changes

| Test | Line | Today | What breaks, and when |
|---|---|---|---|
| `test/cita_test.dart` | `:19` | `expect(EstadoCita.desdeValor('solicitada'), EstadoCita.pendiente);` | Breaks **only if** UI-SPEC's "update that mapping" is applied (conflict 4). It stays green under the recommended approach. Keep it as the guard that pins the defensive mapping. |
| `test/recordatorios_plan_test.dart` | `:34-43` | `for (final e in EstadoCita.values)` expects only `{c-pendiente, c-confirmada}` | If an enum value `solicitada` is added, `planificar` (`recordatorios_plan.dart:66-69`) skips it and the test still passes. But every exhaustive switch breaks at compile time: `cita.dart:10-13` (`valor`), `estado_cita_ui.dart:5-11`, `cita_detail_screen.dart:~561`, `proximas_citas.dart:~157`. This is the reason for the separate `SolicitudCita` entity. |
| `test/supabase_cita_repository_test.dart` | `:43-63` | only `proximas()` asserts query params | **Add** an `entre` group asserting `q['estado'] == 'neq.solicitada'`, plus `fecha_hora` via `queryParametersAll` (2 values). Add a `solicitudes` group asserting `eq.solicitada` and `order=created_at.asc`. |
| `test/helpers/fake_citas.dart` | `:189-200` | `entre()` filters by range only | For parity, also drop rows whose estado would be `solicitada`. The fake stores `Cita`, which cannot hold `solicitada`, so add a separate `List<SolicitudCita> solicitudes` with `aceptarSolicitud` / `rechazarSolicitud` recorders. **Required in the same plan as the repo methods**, because the fake `implements SupabaseCitaRepository` (`:10`) and 32 test files import it. |
| `test/agenda_screen_test.dart` | `:177-191`, `:310-313` | `repo.consultasEntre` length and range | Unaffected by the filter, since it is server-side. The aviso adds a `solicitudesProvider` watch to `AgendaScreen`: every agenda test must have the fake answer `solicitudes()` (default `[]`), or the aviso hides on error. It hides on error and on 0, so the existing finders stay valid as long as the fake does not throw. |
| `test/recordatorios_providers_test.dart` | `:76-78` | `consultasEntre.first` range | Unaffected. |
| `test/cita_detail_screen_test.dart:135`, `completar_cita_screen_test.dart:158,192`, `proximas_citas_test.dart:184` | | `find.text('Pendiente')` counts | Unaffected by `AppStatus.requested` (it is a new value, not a relabel). If anything renders "Solicitada" in those screens, the counts change. Nothing should, since requests never reach `entre()` / `proximas()`. |
| `test/contraste_oscuro_core_test.dart` | `:14-20`, `:93-110` | `_estadosLight` map over every `AppStatus` | **Add** the `requested` entry in the core plan. Otherwise the new value goes unchecked (no compile break, but SW-07 coverage is missing). |
| `test/router_auth_offline_test.dart:114`, `test/router_equipo_test.dart:56,59` | | `expect(_ubicacion(tester), '/cliente')` | Stay green with `/cliente` as the directory root (coordinator override). Those tests now mount `DirectorioScreen`, so they need `FakeDirectorioRepository` overrides. Without them the directory provider fails on `Supabase.instance` and renders `AppBloqueError`, which is harmless but noisy. Verify with `pumpAndSettle`. |
| `test/barrido_auth_test.dart` | `:145-168` | pumps `ClientHomeScreen`, finds 'Aún no tienes mascotas registradas.' | **Breaks at compile time** when `client_home_screen.dart` is deleted. Rewrite it in the shell plan as a `ClienteShell` / `CuentaScreen` smoke test: 3 tabs, "Cerrar sesión" calls the spy. |

---

## Shared-File Ownership Hazards (parallel plans)

| File | Touched by | Rule |
|---|---|---|
| `supabase/schema.sql`, `rls_smoke_test.sql`, `verify_live_schema.sh` | every SQL change (A1-A9) | **One SQL plan** (or strictly sequential plans). Appending to the end of the same file from parallel worktrees always conflicts. The smoke header total (327) must match the block count. |
| `lib/core/widgets/inputs/app_text_field.dart`, `app_status_chip.dart`, new `app_bloque_error.dart`, `core/utils/formato.dart`, `texto.dart`, `telefono_co.dart`, `whatsapp.dart` + `test/contraste_oscuro_core_test.dart`, `formato_test.dart`, `telefono_co_test.dart` | core plan | **Wave 1, alone.** Every feature plan depends on it. |
| `lib/core/router/app_router.dart` + delete `client_home_screen.dart` + `barrido_auth_test.dart` + 3 router tests | client shell plan | One plan owns the router. Other feature plans export routes from their own `*_routes.dart` and never edit `app_router.dart`. |
| `appointments/data/repositories/supabase_cita_repository.dart` + `test/helpers/fake_citas.dart` + `test/supabase_cita_repository_test.dart` | `entre()` filter, `solicitudes()`, accept and reject | **Same plan.** `FakeCitaRepository implements SupabaseCitaRepository` breaks compilation for 32 test files if the repo gains methods without the fake. |
| `appointments/presentation/providers/citas_providers.dart` | `solicitudesProvider`, actions | Same plan as the repo, or the next one in sequence. Also imported by `inicio_providers.dart`; do not change existing signatures. |
| `appointments/presentation/agenda_routes.dart`, `agenda_screen.dart` | Solicitudes route and aviso | One vet-side plan. |
| `vaccination/presentation/screens/carne_screen.dart`, `widgets/dosis_card.dart`, `providers/carne_pdf_providers.dart` (extracted PDF helper), `widgets/compartir_carne_sheet.dart` (if `_pdf` moves) | carné read-only mode | One plan. `compartir_carne_sheet_test.dart` must stay green. |
| `clinic/domain/clinica.dart`, `supabase_clinica_repository.dart`, `datos_clinica_providers.dart`, `datos_clinica_screen.dart` + `fake_clinica.dart` + `clinica_contrato_test.dart` | Datos de la clínica | One plan. `fake_clinica.dart`'s `actualizar` signature must change with the repo. Do **not** let the directory plan edit `clinica_logo.dart` at the same time (use the directory-local logo widget, §E4). |
| `home/presentation/widgets/bloque_error.dart` (+ `proximas_citas.dart`, `metricas_mes.dart`) | only if Inicio migrates to `AppBloqueError` | Optional. Separate plan after core, or skip it. |
| `billing/.../elegir_cliente_sheet.dart`, `producto_cobro_sheet.dart`, `vaccination/.../biologico_picker_sheet.dart`, `whatsapp_soporte.dart`, `whatsapp_recordatorio.dart`, `team/.../invitacion_card.dart` | optional delegation to the core `normalizarBusqueda` / `enlaceWhatsApp` | Out of the critical path. If done, one cleanup plan. Never mix it into feature plans. |
| `.claude/skills/arquitecto-vetapp/references/modelo-dominio.md` | phase closeout (RESEARCH: "reclamar_codigo_cliente no existe aún" is outdated) | Last plan only. |

---

## No Analog Found

| File | Role | Data Flow | Reason / fallback |
|---|---|---|---|
| `vinculacion_intentos` table + `vincular_cliente` rate limit | migration | write log | No rate-limited RPC exists yet. Use RESEARCH Pattern 4 verbatim: `pg_advisory_xact_lock`, jsonb result, no `raise`. |
| Storage policy that calls a definer helper (`logo_visible_para_mi`) | policy | auth | The shape is copied from `clinica_logos_select`. Calling a definer function from a Storage policy is new (RESEARCH A3); the smoke check T52 and emulator QA verify it. |
| `SelectorEstrellas` | component (input) | n/a | There is no rating input. Build it from UI-SPEC §5.2. Use 48dp targets like `AppFilterChip`, and per-star semantics (`button`, `selected`). |

## Corrections to RESEARCH Found During Mapping

1. **`wa.me` encoding:** RESEARCH Pattern 10 builds the URL with `Uri.https('wa.me', '/$numero', {'text': mensaje})`. The project avoids exactly that, because it encodes spaces as `+` (`whatsapp_soporte.dart:10-14`). Use `Uri.encodeComponent` through the core `enlaceWhatsApp`.
2. **Line references:** the EstadoCita switch is at `cita_detail_screen.dart:~561`, not `:498`. `proximas_citas.dart:~157` is a fourth exhaustive switch that RESEARCH did not list.
3. **`ClinicaLogo` fallback:** `ClinicaLogo` does **not** work "tal cual" for the directory. On error, and with no path, it renders nothing (`clinica_logo.dart:52, 65, 69`), while UI-SPEC needs the initial avatar.
4. **Carné sharing:** for a CLIENTE, `CarneScreen`'s "Compartir carné" opens a sheet that **creates a public link** (`enlaceCarneProvider` → `obtener_o_crear_enlace_carne`). Read-only mode must bypass that sheet, not only hide "Registrar dosis".
5. **Non-admin rendering:** non-admins see `_SoloLectura`, a separate widget (`datos_clinica_screen.dart:73, 100-145`), not a disabled form. The horario and visibility display must be added there too.
6. **Fake parity:** `FakeCitaRepository` and `FakeClinicaRepository` both `implements` their concrete repos, so new repo methods or changed signatures and their fakes must land in the same plan.

## Metadata

- **Analog search scope:** `lib/core/**`, `lib/features/{appointments,clinic,home,billing,vaccination,plan,auth}/**`, `supabase/schema.sql`, `supabase/tests/*`, `test/**` (helpers, router, repository, contrast and barrido tests).
- **Files scanned:** about 70 (16 read in full, the rest by targeted grep or range).
- **Pattern extraction date:** 2026-12-01.

PATTERNS: WRITTEN
