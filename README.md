# Tracker — Rendimiento Mensual

App estática (`index.html` + `assets/`) con Supabase como backend.

- **Producción (Cloudflare Pages):** https://promiedo.pages.dev
- **Proyecto Pages:** `promiedo` (subdominio `promiedo.pages.dev`)
- **Proyecto Supabase:** `eohagescjwjtudanasvp`
- **Tabla:** `public.tasks`

> El link anterior `https://tracker-b4c.pages.dev` redirige automáticamente a `https://promiedo.pages.dev`.

## Deploy

El sitio necesita `index.html` y `assets/` (logo). Para no publicar los `.sql`:

```bash
rm -rf /tmp/promiedo-deploy
mkdir -p /tmp/promiedo-deploy/assets
cp index.html /tmp/promiedo-deploy/
cp assets/* /tmp/promiedo-deploy/assets/
npx wrangler pages deploy /tmp/promiedo-deploy --project-name promiedo --branch main
```

Solo hace falta si cambia el frontend.

## SQL / migraciones (en orden)

| Archivo | Cuándo | Qué hace |
|---|---|---|
| `migrate-to-iso.sql` | Base vieja (fechas DD-MM-YYYY) | Normaliza `day` a ISO, RLS inicial |
| `migrate-to-auth.sql` | Base multi-usuario | Agrega `user_id`, default `auth.uid()`, políticas por usuario |
| `secure-rls.sql` | **Ahora / cada vez que se quiera asegurar** | RLS estricto por usuario, idempotente y transaccional |
| `add-instalacion.sql` | Al agregar el tipo "Instalación" | Agrega columna `inst` (1 punto), sin tocar datos |
| `add-licencia.sql` | Al agregar "Licencia médica" | Agrega columna `licencia` (boolean), sin tocar datos |
| `add-medio-dia.sql` | Al agregar "Descuento medio día" | Agrega columna `medio_dia` (boolean), sin tocar datos |
| `fix-defaults.sql` | **OBSOLETO** | No ejecutar después de la migración de auth |

> **Descuento medio día:** cada día marcado resta 0,5 días al divisor del promedio y a la meta del mes. Ejemplo: 18 días laborales con 1 medio día → el promedio se divide por 17,5.

### Base ya existente

Ejecutar **solo** `secure-rls.sql` en Supabase → SQL Editor.

- No borra filas, columnas ni tablas.
- Es transaccional (`begin`/`commit`): si algo falla, se revierte todo.
- Es idempotente: se puede correr más de una vez.
- Cierra el acceso con la anon key y deja cada usuario viendo solo sus filas.

## Verificación de seguridad

Con la anon key (pública, está en el HTML) la tabla debe devolver `[]`:

```bash
curl "https://eohagescjwjtudanasvp.supabase.co/rest/v1/tasks?select=*" \
  -H "apikey: <ANON_KEY>"
```

Un usuario logueado sí debe ver sus propias filas.

## Backups

- Antes de cada migración: Supabase Dashboard → Database → Backups,
  o exportar `tasks` a CSV.
- Copia local de respaldo (no se commitea): `~/.local/share/tracker/backups/`.

## Seguridad

- La `anon key` es pública por diseño; **la protección real es RLS**.
- Nunca poner la `service_role key` en `index.html` ni en el repo.
