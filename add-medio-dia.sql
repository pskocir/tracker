-- ============================================================
-- add-medio-dia.sql — Agregar "Descuento medio día"
--
-- Agrega la columna `medio_dia` (boolean) a public.tasks.
-- Cuando está en true, la app suma 3,5 puntos al total del día
-- (por ejemplo: 3 puntos cargados + 3,5 = 6,5 para el promedio).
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
