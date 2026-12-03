---
phase: 09-directorio-de-veterinarias
plan: 10
subsystem: directory-ui
tags: [directory, reviews, bottom-sheet, whatsapp, accessibility, tdd]
requires: [09-01 AppTextField.mostrarContador + ColoresTema.acentoFuerte, 09-02 uriWhatsApp/numeroWhatsApp/enlaceLlamada/lanzadorExterno, 09-04 resenaActionsProvider + Resena + DirectorioFailure + FakeDirectorioRepository]
provides:
  - SelectorEstrellas + leyendaEstrellas (lib/features/directory/presentation/widgets/selector_estrellas.dart)
  - showResenaSheet (lib/features/directory/presentation/widgets/resena_sheet.dart)
  - showContactarClinicaSheet + mensajeContactoClinica (lib/features/directory/presentation/widgets/contactar_clinica_sheet.dart)
affects: [09-13, 09-14]
tech-stack:
  added: []
  patterns: [anular_cobro_sheet shell (messenger captured before opening), PopScope(canPop: !_guardando), launcher pop-then-await with captured messenger]
key-files:
  created:
    - lib/features/directory/presentation/widgets/selector_estrellas.dart
    - lib/features/directory/presentation/widgets/resena_sheet.dart
    - lib/features/directory/presentation/widgets/contactar_clinica_sheet.dart
    - test/selector_estrellas_test.dart
    - test/resena_sheet_test.dart
    - test/contactar_clinica_sheet_test.dart
  modified: []
decisions:
  - "Each star is a SizedBox.square(AppSpacing.touchTarget) keyed 'estrella-{i}' with Semantics(button, selected, label) around a Tooltip(excludeFromSemantics) so the label is read once"
  - "The preview line avoids a double period: 'María G.' already ends with '.', so the sentence period is only added for one-word names"
  - "The sheet shows DirectorioFailure.message as is: the 09-04 repository already maps to kSoloDuenosResenan / kErrorGuardarResena / offline / kErrorBorrarResena"
  - "If the review sheet is closed by a drag while saving (BottomSheet.onClosing bypasses PopScope), the result is still reported via the captured messenger"
  - "Delete runs after the dialog closes; a failed delete keeps the sheet open and shows the error snackbar"
  - "Contact sheet: Llamar shows only when enlaceLlamada is not null; the no-phone text shows when both WhatsApp and call are null"
metrics:
  completed: 2026-12-02
  tasks: 3
  files: 6
---

# Phase 9 Plan 10: Review and contact sheets Summary

The directory now has its two bottom sheets:
- `SelectorEstrellas`: 5 contiguous 48dp whole-star targets. Each star has its own semantics and tooltip, and the caption below is a live region.
- `showResenaSheet`: create, edit and delete a review. It uses `resenaActionsProvider` (upsert, a blank comment is sent as null), shows inline live-region errors and a delete confirmation, and cannot be closed by Back or the barrier while saving.
- `showContactarClinicaSheet`: the sheet for clients who are not linked. It offers WhatsApp (`wa.me` with the fixed message, through `abrir`), Llamar (`tel:`) and "Ya tengo un código de mi veterinario", which opens `/cliente/vincular`. It creates no records.

## Tasks

| # | Task | RED commit | GREEN commit | Verify marker | Result |
|---|------|-----------|--------------|---------------|--------|
| 1 | SelectorEstrellas | 0c0d741 | b65a1d0 | `ESTRELLAS_INPUT_OK` | ✅ |
| 2 | ResenaSheet (create, edit, delete) | 14db6ac | e4f4593 | `RESENA_SHEET_OK` | ✅ |
| 3 | ContactarClinicaSheet | 00f39d0 | bf30df0 | `CONTACTO_SHEET_OK` | ✅ |

## Evidence

All verify commands ran from the worktree root with `set -o pipefail`. The plan's `cd /c/Trabajo/VetApp` prefix was dropped so they ran against this worktree.

- **Task 1 ✅**
  - RED: compile failure, `Method not found: 'leyendaEstrellas'`.
  - GREEN: `flutter test test/selector_estrellas_test.dart` printed "+6: All tests passed!".
  - The tests cover:
    - the 6 captions;
    - 48x48 targets, contiguous and 240 wide in total;
    - fill and outline tones in light (`primaryStrong` / `textMuted`) and dark (`primaryHover` / `onSurfaceVariant`), with 32px icons;
    - a tap on 4 gives `[4]`, and tapping the current value does nothing;
    - semantics "1 estrella" (button, not selected) and "2 estrellas" (button, selected), the tooltips, and the caption as a live region.
  - Grep checks passed (`ColoresTema.acentoFuerte`, `'5 de 5 · Excelente'`, no `VisualDensity.compact`). `DASH04_GATES: PASS`.
  - Scoped analyze: "No issues found!". Printed `ESTRELLAS_INPUT_OK`.
- **Task 2 ✅**
  - RED: compile failure, the `resena_sheet.dart` file was missing.
  - GREEN: the resena and selector tests together printed "+17: All tests passed!" (11 resena tests). They cover:
    - create mode: the title, the caption, "Publicar reseña" disabled, and the preview "Se publicará como María G.";
    - 4 stars with a "  " comment saves `(c, 4, null)`, closes the sheet and shows "Reseña publicada";
    - 600 typed characters are cut to 500 and show "500/500" (minLines 3, maxLines 5);
    - edit mode prefills the stars and the comment, shows "Guardar cambios", and saving shows "Reseña actualizada";
    - the `kSoloDuenosResenan` error shows inline with `error_outline` as a live region, and the comment and stars are kept;
    - the offline text;
    - while saving, the button is loading and a tap on the barrier does not close the sheet;
    - the delete dialog has the exact title and body, "Cancelar" closes only the dialog, and "Eliminar" uses `AppButtonVariant.destructive`;
    - confirming the delete records `borrar('c')`, closes the dialog and the sheet, and shows "Reseña eliminada";
    - a failed delete shows the error snackbar;
    - the sheet pumps under `AppTheme.dark` with no exception.
  - Grep checks passed, and there are no light-only `AppColors` text constants.
  - Scoped analyze: "No issues found!". Printed `RESENA_SHEET_OK`.
- **Task 3 ✅**
  - RED: compile failure, the `contactar_clinica_sheet.dart` file was missing.
  - GREEN: "+8: All tests passed!". The tests cover:
    - the message template;
    - with a mobile number: the title, the body, WhatsApp as primary, Llamar as outline, and the link as a text button;
    - WhatsApp opens exactly `uriWhatsApp(numeroWhatsApp(tel)!, mensaje)` through `abrir`, and the sheet closes;
    - with a landline: no WhatsApp button, Llamar is primary and opens `enlaceLlamada`;
    - with an empty phone: the "no tiene teléfono registrado" text, and the link button is still there;
    - the WhatsApp and phone launcher-failure snackbars;
    - the link closes the sheet and pushes `/cliente/vincular`.
  - Grep checks passed. `DASH04_GATES: PASS` on `lib/features/directory/presentation/widgets`.
  - Full `flutter analyze`: "No issues found! (ran in 15.4s)". Printed `CONTACTO_SHEET_OK`.
- **Final run** of the plan's 3 test files: "+25: All tests passed!".

Only the plan's own tests and `flutter analyze` were run, as instructed. The full suite was not run.

## Deviations from Plan

**1. [Rule 3 - Blocking] `isSemantics` instead of `containsSemantics` in tests**
- **Problem:** `containsSemantics` is deprecated in this Flutter version (after v3.40), so analyze reported 3 infos.
- **Fix:** switched to `isSemantics`, which matches partially in the same way. Folded into commit b65a1d0.

**2. [Rule 1 - Bug] Saving after a drag-close**
- **Problem:** `PopScope(canPop: !_guardando)` blocks Back and the barrier. A drag on the sheet still closes it, because `BottomSheet.onClosing` calls `Navigator.pop` directly.
- **Fix:** the success or error message is still shown through the captured `ScaffoldMessenger` when the sheet is no longer mounted, so the result is never lost. Commit e4f4593.

**3. [Minor] Test adjustments in the GREEN commits**
- The tests pump after a star tap, so the rebuilt enabled button receives the next tap.
- `_boton` finds an `AppButton` by `label`, because while loading it shows a spinner instead of the text.
- After the barrier tap, the test uses `pump(500ms)` instead of `pumpAndSettle`, because the spinner never settles.

Otherwise the plan was executed as written. `09-VALIDATION.md`, `STATE.md` and `ROADMAP.md` were not touched, as instructed. Earlier wave plans also left their VALIDATION rows for the orchestrator.

## Notes for 09-16 (Linear)

- **Known contrast exception:** the red `#DC2626` label of `AppButtonVariant.destructive` ("Eliminar" in the delete dialog) is 3.93:1 on light and 3.42:1 on dark surfaces, below 4.5:1. This is the recorded exception in UI-SPEC §Accessibility. The variant is not restyled in this phase.
- The WhatsApp message keeps "VetApp" until the brand rename gate clears (UI-SPEC §4.4).

## Housekeeping

`flutter test` regenerated the plugin registrant files under `linux/`, `macos/` and `windows/`. They were restored with `git checkout -- <files>` and were not committed.

## Known Stubs

None.

## Threat Flags

None. The surface matches the threat model:
- **T-09-03:** the review is an upsert, 1 or more stars are required, the comment is capped at 500 with a counter, and the author preview uses "Nombre I." (never the email).
- **T-09-26:** the message is fixed, only the clinic name is interpolated, and `uriWhatsApp` encodes it.
- **T-09-27:** deleting needs a destructive confirmation with explicit consequence text.

## TDD Gate Compliance

Each task has a `test(09-10)` commit followed by a `feat(09-10)` commit (0c0d741 then b65a1d0, 14db6ac then e4f4593, 00f39d0 then bf30df0). No refactor commits were needed.

## Self-Check: PASSED

- The 6 created files are present.
- The commits 0c0d741, b65a1d0, 14db6ac, e4f4593, 00f39d0 and bf30df0 are in `git log`.
