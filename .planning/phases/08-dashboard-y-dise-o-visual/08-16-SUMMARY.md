---
phase: 08
plan: 16
status: complete
completed: 2026-11-30
---

# 08-16 — QA, read-only flow and sign-off

| Task | Result | Evidence |
|------|--------|----------|
| 1. Emulator QA F1–F7, F9, F10 (light/dark) | ✅ after gap closure | First run: F6 and F9 FAIL → gap plans 08-17..08-21; re-QA (08-20) R6a–R6d and R9 PASS. See 08-QA-REPORT.md |
| 2. F8 read-only colleague | ⚠️ BLOCKED on device | User authorized ("Autorizo"); QA Clinica 80 put in read-only and restored to its exact recorded row; non-QA clinics unchanged. No colleague session available (invite code used, no test password). Covered by smoke T40 and the padlock widget tests |
| 3. User sign-off | ✅ | `**Approval:** approved (2026-11-30, "Aprobado")` in 08-VALIDATION.md |

Minor follow-ups (Linear): offline refresh takes ~2 min to give up; vaccines card shows its generic error offline instead of the D-14 text.
