---
phase: 09-directorio-de-veterinarias
plan: 04
subsystem: directory-data
tags: [directory, reviews, riverpod, supabase, tdd]
requires: [09-01 vinculacionRevisionProvider, 09-02 normalizarBusqueda/blancoANull]
provides:
  - ClinicaDirectorio, DetalleClinica (lib/features/directory/domain/clinica_directorio.dart)
  - Resena + nombreCortoAutor (lib/features/directory/domain/resena.dart)
  - DirectorioFailure (lib/features/directory/domain/directorio_failure.dart)
  - filtrarDirectorio, ciudadesDistintas (lib/features/directory/domain/filtro_directorio.dart)
  - SupabaseDirectorioRepository + k* copy constants (lib/features/directory/data/repositories/supabase_directorio_repository.dart)
  - directorioRepositoryProvider, directorioProvider, clinicaDetalleProvider, resenasClinicaProvider (ResenasPaginadas, cargarMas), ResenaActions + resenaActionsProvider
  - FakeDirectorioRepository + directorioOverrides (test/helpers/fake_directorio.dart)
affects: [09-09, 09-10, 09-13, 09-14, 09-15]
tech-stack:
  added: []
  patterns: [AsyncNotifierProvider.autoDispose.family with constructor arg, cursor pagination (created_at, id), invalidate-in-finally actions]
key-files:
  created:
    - lib/features/directory/domain/clinica_directorio.dart
    - lib/features/directory/domain/resena.dart
    - lib/features/directory/domain/directorio_failure.dart
    - lib/features/directory/domain/filtro_directorio.dart
    - lib/features/directory/data/repositories/supabase_directorio_repository.dart
    - lib/features/directory/presentation/providers/directorio_providers.dart
    - test/filtro_directorio_test.dart
    - test/supabase_directorio_repository_test.dart
    - test/directorio_providers_test.dart
    - test/helpers/fake_directorio.dart
  modified: []
decisions:
  - "_run(op, generico) maps PostgrestException 42501 to kSoloDuenosResenan only for guardar_resena; every other Postgrest error gets the fixed copy for that call; network errors (all calls) get the offline text with sinConexion: true"
  - "_run rethrows DirectorioFailure, so the 0-row delete failure is not re-wrapped"
  - "hayMas = page length >= 20 (kResenasPorPagina); a full last page costs one extra empty request"
  - "cargarMas errorMas: offline DirectorioFailure keeps its own text, any other error shows kErrorMasResenas; the state stays AsyncData"
  - "cargarMas checks ref.mounted after the await, so an invalidation during the request does not write to a disposed notifier"
  - "ciudadesDistintas tie-break: the first stored form seen wins; labels are trimmed"
metrics:
  completed: 2026-12-02
  tasks: 3
  files: 10
---

# Phase 9 Plan 04: Directory data slice Summary

The directory data slice now works on fakes:
- the entities, the failure type and a pure filter that ignores accents;
- a repository over the 09-03 RPC contract (`directorio_clinicas`, `directorio_clinica`, `resenas_clinica`, `guardar_resena`, and DELETE on `resenas`);
- the providers, including paged reviews and `ResenaActions`;
- `FakeDirectorioRepository` and `directorioOverrides`, which every directory screen test can use.

Nothing averages stars in Dart (REV-05). `calificacion` is the value the server returns, and `null` means "sin reseñas".

## Tasks

| # | Task | RED commit | GREEN commit | Verify | Result |
|---|------|-----------|--------------|--------|--------|
| 1 | Entities, failure and pure filter | ac5bd9a | 96f37b4 | `DIR_DOMAIN_OK` (15 tests, analyze clean) | ✅ |
| 2 | SupabaseDirectorioRepository + fake | 266cbce | 5724830 | `DIR_REPO_OK` (20 tests, analyze clean) | ✅ |
| 3 | Providers, paged reviews, ResenaActions | 2124ac8 | d02c4b6 | `DIR_PROVIDERS_OK` (49 tests across the 3 files, full `flutter analyze`: No issues found) | ✅ |

## Evidence

- **Task 1 ✅**
  - RED: the test file failed to compile because the domain files did not exist yet.
  - GREEN: `flutter test test/filtro_directorio_test.dart` printed "+15: All tests passed!".
  - `lib/features/directory/domain` has no `package:flutter/` or `supabase_flutter` import.
  - `normalizarBusqueda(` is present in filtro_directorio.dart.
  - Scoped analyze: "No issues found!". Marker: `DIR_DOMAIN_OK`.
- **Task 2 ✅**
  - RED: the test failed to compile because the repository did not exist yet.
  - GREEN: "+20: All tests passed!". The tests cover:
    - the POST paths and bodies (`{"p_id":"x"}`, the cursor sent in UTC with a `Z`, both cursor keys null with no cursor, and a blank comment sent as null);
    - JSON `null` from the server giving `null`;
    - 42501 giving kSoloDuenosResenan and 23514 giving kErrorGuardarResena;
    - DELETE with `clinica_id=eq.c` and `select=id`, where an empty list is a failure;
    - SocketException, ClientException and TimeoutException giving the offline text with `sinConexion: true` on all 3 reads;
    - a 400 giving the generic copy of each call.
  - Grep checks:
    - `rpc('directorio_clinicas')` is present;
    - the offline text literal is present;
    - `implements SupabaseDirectorioRepository` is present;
    - there is no `Supabase.instance`.
  - Marker: `DIR_REPO_OK`.
- **Task 3 ✅**
  - RED: the test failed to compile because the providers did not exist yet.
  - GREEN: the plan's 3 test files gave "+49: All tests passed!".
  - Grep checks:
    - `ref.watch(vinculacionRevisionProvider)` is present;
    - `AlReanudar.enRef(ref, ref.invalidateSelf)` appears 3 times (the plan requires at least 2);
    - there is no `AppLifecycleListener`;
    - nothing imports `home/` or `client_portal/`.
  - Full `flutter analyze`: "No issues found! (ran in 17.7s)". Marker: `DIR_PROVIDERS_OK`.

Only the plan's own tests and `flutter analyze` were run, as instructed. The full suite was not run.

## Deviations from Plan

**1. [Rule 2 - Correctness] `ref.mounted` guard in `cargarMas`**
- **Problem:** if the provider is invalidated during a page request, writing the state afterwards would hit a disposed notifier.
- **Fix:** `cargarMas` returns early when `ref.mounted` is false after the await. Commit d02c4b6.

**2. [Minor] Fake records `paginas`**
- `FakeDirectorioRepository` also records `paginas` (clinic, cursor and limit of each page). The pagination tests use it to check the cursor.

Otherwise the plan was executed as written.

## Housekeeping

`flutter test` regenerated these plugin registrant files under `linux/`, `macos/` and `windows/`:
- `linux/flutter/generated_plugin_registrant.cc`, `.h` and `generated_plugins.cmake`;
- `macos/Flutter/GeneratedPluginRegistrant.swift`;
- `windows/flutter/generated_plugin_registrant.cc`, `.h` and `generated_plugins.cmake`.

They were restored one file at a time with `git checkout -- <file>` and were not committed.

## Known Stubs

None.

## Threat Flags

None. The surface matches the plan's threat model:
- the entities have no `nit`, email or `autor_id` field;
- `guardarResena` never sends `autor_id`;
- a 0-row delete is a failure;
- every error maps to fixed Spanish copy.

## TDD Gate Compliance

The git log shows a `test(09-04)` commit followed by a `feat(09-04)` commit for each task. No refactor commits were needed.

## Self-Check: PASSED

- The 10 created files are present.
- The commits ac5bd9a, 96f37b4, 266cbce, 5724830, 2124ac8 and d02c4b6 are in `git log`.
