-- ============================================================
-- add-licencia.sql — Agregar "Licencia médica"
--
-- Agrega la columna `licencia` (boolean) a public.tasks.
-- NO borra ni modifica datos: las filas existentes quedan en false.
-- Es idempotente y transaccional.
--
-- Ejecutar en: Supabase Dashboard → SQL Editor
-- ============================================================

begin;

alter table public.tasks
  add column if not exists licencia boolean not null default false;

commit;

-- Verificación
select count(*) as filas,
       count(*) filter (where licencia) as con_licencia
from public.tasks;
