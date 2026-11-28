-- ============================================================
-- add-instalacion.sql — Agregar el tipo de tarea "Instalación"
--
-- Agrega la columna `inst` (entero, 1 punto) a public.tasks.
-- NO borra ni modifica datos: las filas existentes quedan en 0.
-- Es idempotente y transaccional.
--
-- Ejecutar en: Supabase Dashboard → SQL Editor
-- ============================================================

begin;

alter table public.tasks
  add column if not exists inst integer not null default 0;

commit;

-- Verificación
select count(*) as filas,
       count(*) filter (where inst = 0) as filas_en_cero
from public.tasks;
