-- ============================================================
-- secure-rls.sql — Endurecer Row Level Security de public.tasks
--
-- Objetivo:
--   Que cada usuario autenticado solo pueda leer/escribir SUS filas.
--   Cerrar el acceso público con la anon key.
--
-- Características:
--   * Transaccional: si algo falla, se revierte TODO (begin/commit).
--   * NO destructivo: no borra filas, columnas ni tablas.
--   * Idempotente: se puede ejecutar más de una vez sin efectos raros.
--
-- Ejecutar en: Supabase Dashboard → SQL Editor
-- Orden: DESPUÉS de migrate-to-auth.sql (si la base es nueva).
-- ============================================================

begin;

-- ------------------------------------------------------------
-- 1) Activar RLS (por si estuviera deshabilitado)
-- ------------------------------------------------------------
alter table public.tasks enable row level security;

-- ------------------------------------------------------------
-- 2) Eliminar TODAS las políticas actuales de tasks.
--    Solo se borra metadata de seguridad; ninguna fila se toca.
-- ------------------------------------------------------------
do $$
declare
  p record;
begin
  for p in
    select policyname
    from pg_policies
    where schemaname = 'public' and tablename = 'tasks'
  loop
    execute format('drop policy if exists %I on public.tasks', p.policyname);
  end loop;
end $$;

-- ------------------------------------------------------------
-- 3) Garantizar unicidad (user_id, day) para el upsert del frontend.
--    No se elimina la PK existente. Si ya hay un índice único
--    equivalente, no se crea otro. Si hubiera duplicados, falla y
--    la transacción completa se revierte: no se pierde nada.
-- ------------------------------------------------------------
do $$
begin
  if not exists (
    select 1
    from pg_index i
    join pg_class t on t.oid = i.indrelid
    join pg_namespace n on n.oid = t.relnamespace
    where n.nspname = 'public'
      and t.relname = 'tasks'
      and i.indisunique
      and (
        select string_agg(a.attname, ',' order by a.attname)
        from pg_attribute a
        where a.attrelid = t.oid
          and a.attnum = any (i.indkey::smallint[])
      ) = 'day,user_id'
  ) then
    create unique index if not exists tasks_user_id_day_key
      on public.tasks (user_id, day);
  end if;
end $$;

-- ------------------------------------------------------------
-- 4) user_id: DEFAULT auth.uid() y NOT NULL (solo si no hay nulos).
-- ------------------------------------------------------------
alter table public.tasks alter column user_id set default auth.uid();

do $$
begin
  if exists (select 1 from public.tasks where user_id is null) then
    raise notice 'Hay filas con user_id NULL: se omite SET NOT NULL para no romper nada.';
  else
    alter table public.tasks alter column user_id set not null;
  end if;
end $$;

-- ------------------------------------------------------------
-- 5) Políticas: cada usuario solo accede a sus propias filas.
--    El rol `anon` queda sin acceso (la app exige login).
-- ------------------------------------------------------------
create policy "Users can select own tasks"
  on public.tasks
  for select
  to authenticated
  using (auth.uid() = user_id);

create policy "Users can insert own tasks"
  on public.tasks
  for insert
  to authenticated
  with check (auth.uid() = user_id);

create policy "Users can update own tasks"
  on public.tasks
  for update
  to authenticated
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

create policy "Users can delete own tasks"
  on public.tasks
  for delete
  to authenticated
  using (auth.uid() = user_id);

commit;

-- ============================================================
-- Verificación (debe mostrar 4 políticas y ningún rol anon)
-- ============================================================
select policyname, roles, cmd
from pg_policies
where schemaname = 'public' and tablename = 'tasks'
order by policyname;

select count(*) as filas_totales,
       count(distinct user_id) as usuarios
from public.tasks;
