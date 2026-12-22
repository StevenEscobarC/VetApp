-- 261222-vod delta: las clínicas nuevas nacen ocultas en el directorio. Idempotente; no cambia las clínicas que ya existen.
-- Pegar en SQL Editor -> New query -> Run. Resultado esperado: Success. No rows returned
alter table public.clinicas alter column visible_en_directorio set default false;
