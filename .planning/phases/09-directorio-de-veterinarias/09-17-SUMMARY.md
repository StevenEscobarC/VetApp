---
phase: 09-directorio-de-veterinarias
plan: 17
status: complete
subsystem: qa
tags: [qa, emulator, sign-off, dir, rev]
requires: ["09-16", "09-18", "09-19", "09-20", "09-21", "09-22", "09-23", "09-24", "09-25"]
provides:
  - "Emulator QA of the owner app and the vet request flow, light and dark"
  - "User sign-off on Phase 9"
affects: []
key-files:
  created:
    - .planning/phases/09-directorio-de-veterinarias/09-QA-REPORT.md
    - .planning/phases/09-directorio-de-veterinarias/qa/
  modified:
    - .planning/phases/09-directorio-de-veterinarias/09-VALIDATION.md
metrics:
  completed: 2026-12-22
  tasks_done: 2
  tasks_skipped: 1
  tasks_total: 3
---

# Phase 9 Plan 17: Emulator QA and sign-off Summary

Phase 9 is closed. The emulator QA passes with fake QA accounts and the user approved the phase. The flow with a real owner account (R1) was skipped by the user's decision.

| Task | Result |
|------|--------|
| 1. Emulator QA (SC1..SC6, V1, V2, F-VOC) | Pass. SC6 and the offline start failed at first and were fixed in 09-25. `QA_F9_FLOWS_OK` printed |
| 2. Real owner account (R1) | Skipped by the user ("Cerrar sin R1"). `QA_R1_OK` was not met |
| 3. Sign-off | Approved: "Apruebo la Fase 9" (2026-12-22). `SIGNOFF_F9_RECORDED` printed |

## Why R1 is recorded as skipped

The user first answered "R1 ok". A read-only query on the live database found no recent sign-in from a non-QA account, and no link, review or appointment request in a non-QA clinic. The user was told and chose to close without R1.

`09-QA-REPORT.md` therefore ends with `QA: BLOCKED` and not `QA: PASS`, which the plan reserves for a run where R1 passes.

## Not checked

- The full owner journey with a real account and a real clinic. Linking, reviewing, accepting and rejecting were checked only with QA accounts, against the live backend.
- On the emulator: an expired request, the read-only padlock, search typed with accents, an expired linking code, and the 5-attempt limit message after the 09-25 fix. The expired request, the padlock and the limit message have widget tests.

## Left in the live backend

The fake QA accounts, their pets, one pending appointment, one rejected request and two reviews stay in the QA clinics. Both QA clinics used here are hidden from the directory.
