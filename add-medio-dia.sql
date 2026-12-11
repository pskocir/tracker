-- ============================================================
-- add-medio-dia.sql — Agregar "Descuento medio día"
--
-- Agrega la columna `medio_dia` (boolean) a public.tasks.
-- Cuando está en true, la app resta 0,5 días al divisor del promedio
-- (por ejemplo: un mes de 18 días laborales con 1 medio día queda en 17,5).
-- NO borra ni modifica datos: las filas existentes quedan en false.
-- Es idempotente y transaccional.
--
-- Ejecutar en: Supabase Dashboard → SQL Editor
-- ============================================================

begin;

alter table public.tasks
  add column if not exists medio_dia boolean not null default false;

commit;

-- Verificación
select count(*) as filas,
       count(*) filter (where medio_dia) as con_medio_dia
from public.tasks;
