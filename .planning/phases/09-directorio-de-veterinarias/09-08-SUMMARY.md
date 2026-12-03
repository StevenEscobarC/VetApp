---
phase: 09
plan: 08
status: in-progress
---

# 09-08 — Live apply of the Fase 9 delta (BLOCKING)

Step 0 (read-only count): 3 clinics named 'QA %', 0 non-QA clinics named like '%demo%', 4 non-QA clinics (stay visible by default).

Aprobación del usuario (QA ocultas): "Sí" (2026-12-02), in reply to the explicit message naming `fase_09_directorio` and stating that the 3 clinics whose name starts with 'QA ' are hidden from the directory.

Apply path: delta written to `09-08-DELTA.sql` (874 lines, `schema.sql` from the `-- ===== Fase 9` header to `notify pgrst`); the user pastes it in the SQL Editor (MCP `apply_migration` was denied by the auto-mode classifier on the previous live apply and the delta is too large to send inline).
