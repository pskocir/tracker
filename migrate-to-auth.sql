-- ============================================================
-- Migración: agregar auth multi-usuario a la tabla `tasks`
-- Ejecutar en Supabase Dashboard → SQL Editor
--
-- PASOS PREVIOS:
-- 1. Copiar tu user_id desde Supabase → Authentication → Users (clic en tu email)
--    y reemplazar 'REEMPLAZAR-CON-MI-UUID' abajo en el UPDATE:
--      UPDATE tasks SET user_id = '2273472c-c535-46a2-9265-ba8884b5a640' WHERE user_id IS NULL;
-- 2. Ejecutar este script EN UNA SOLA VEZ.
--
-- NOTA (base ya existente): si la tabla ya tiene user_id y los datos
-- migrados, NO hace falta re-ejecutar todo este archivo. Ejecutar
-- únicamente `secure-rls.sql`, que endurece RLS sin tocar datos.
-- ============================================================

-- ============================================================
-- 1) Agregar columna user_id (nullable al inicio para asignar data)
-- ============================================================
ALTER TABLE tasks ADD COLUMN IF NOT EXISTS user_id uuid;

-- ============================================================
-- 2) Asignar filas existentes al propietario actual
--    ¡¡REEMPLAZAR 'REEMPLAZAR-CON-MI-UUID'!! CON TU UUID REAL
-- ============================================================
UPDATE tasks SET user_id = '2273472c-c535-46a2-9265-ba8884b5a640' WHERE user_id IS NULL;

-- ============================================================
-- 3) Hacer la columna NOT NULL (ya no quedan filas sin user_id)
-- ============================================================
ALTER TABLE tasks ALTER COLUMN user_id SET NOT NULL;

-- ============================================================
-- 4) Asignar DEFAULT para nuevas filas → auth.uid() del usuario logueado
-- ============================================================
ALTER TABLE tasks ALTER COLUMN user_id SET DEFAULT auth.uid();

-- ============================================================
-- 5) Eliminar UNIQUE existente sobre day (si la hay, por la migración ISO)
--    Y crear composite unique: un día pertenece a UN usuario.
-- ============================================================
DROP INDEX IF EXISTS tasks_day_key;

-- NO se elimina la PK existente: si hubiera duplicados (user_id, day),
-- el DROP + ADD dejaría la tabla sin clave. En su lugar se garantiza un
-- índice único, que es lo que necesita el .upsert(onConflict: [...]).
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1
    FROM pg_index i
    JOIN pg_class t ON t.oid = i.indrelid
    JOIN pg_namespace n ON n.oid = t.relnamespace
    WHERE n.nspname = 'public'
      AND t.relname = 'tasks'
      AND i.indisunique
      AND (
        SELECT string_agg(a.attname, ',' ORDER BY a.attname)
        FROM pg_attribute a
        WHERE a.attrelid = t.oid
          AND a.attnum = ANY (i.indkey::smallint[])
      ) = 'day,user_id'
  ) THEN
    CREATE UNIQUE INDEX IF NOT EXISTS tasks_user_id_day_key
      ON public.tasks (user_id, day);
  END IF;
END $$;

-- ============================================================
-- 6) work_day: sin DEFAULT y nullable.
--    NULL → usar default de app (Lu=Vi=true).
-- ============================================================
ALTER TABLE tasks ALTER COLUMN work_day DROP DEFAULT;

-- ============================================================
-- 7) Eliminar política RLS anterior "Allow all operations for anon"
-- ============================================================
DROP POLICY IF EXISTS "Allow all operations for anon" ON tasks;
DROP POLICY IF EXISTS "Users can access own data" ON tasks;

-- ============================================================
-- 8) Crear nuevas políticas: cada usuario solo ve/solo su data
-- ============================================================

DROP POLICY IF EXISTS "Users can select own tasks" ON tasks;
DROP POLICY IF EXISTS "Users can insert own tasks" ON tasks;
DROP POLICY IF EXISTS "Users can update own tasks" ON tasks;
DROP POLICY IF EXISTS "Users can delete own tasks" ON tasks;

CREATE POLICY "Users can select own tasks"
  ON tasks
  FOR SELECT
  TO authenticated
  USING (auth.uid() = user_id);

CREATE POLICY "Users can insert own tasks"
  ON tasks
  FOR INSERT
  TO authenticated
  WITH CHECK (auth.uid() = user_id);

CREATE POLICY "Users can update own tasks"
  ON tasks
  FOR UPDATE
  TO authenticated
  USING (auth.uid() = user_id)
  WITH CHECK (auth.uid() = user_id);

CREATE POLICY "Users can delete own tasks"
  ON tasks
  FOR DELETE
  TO authenticated
  USING (auth.uid() = user_id);

-- ============================================================
-- Verificación: mostrar filas actuales
-- ============================================================
SELECT day, user_id, work_day, corr, preco, prev, ei, tv FROM tasks ORDER BY day;

-- ============================================================
-- 9) Fix de secuencia + política de UPSERT para .upsert()
--    - setval(): SOLO si la tabla tiene columna `id`. En la base
--      actual NO existe, así que se omite sin romper el script.
--    - UPSERT policy: permite .upsert().onConflict() en tasks
-- ============================================================

DO $$
DECLARE
  seq_name text;
BEGIN
  IF EXISTS (
    SELECT 1
    FROM information_schema.columns
    WHERE table_schema = 'public'
      AND table_name = 'tasks'
      AND column_name = 'id'
  ) THEN
    seq_name := pg_get_serial_sequence('public.tasks', 'id');
    IF seq_name IS NOT NULL THEN
      EXECUTE format(
        'SELECT setval(%L, COALESCE((SELECT MAX(id) FROM public.tasks), 1))',
        seq_name
      );
    ELSE
      RAISE NOTICE 'tasks.id existe pero no es serial/identity: se omite setval.';
    END IF;
  ELSE
    RAISE NOTICE 'tasks no tiene columna id: se omite setval de la secuencia.';
  END IF;
END $$;

-- Política de UPSERT (merge es INSERT+ON CONFLICT UPDATE):
DROP POLICY IF EXISTS "Users can upsert own tasks" ON tasks;
CREATE POLICY "Users can upsert own tasks"
  ON tasks
  FOR ALL
  TO authenticated
  USING (auth.uid() = user_id)
  WITH CHECK (auth.uid() = user_id);
