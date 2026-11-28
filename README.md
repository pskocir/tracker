# Tracker — Rendimiento Mensual

App estática de una sola página (`index.html`) con Supabase como backend.

- **Producción (Cloudflare Pages):** https://tracker-b4c.pages.dev
- **Proyecto Pages:** `tracker` (subdominio `tracker-b4c.pages.dev`)
- **Proyecto Supabase:** `eohagescjwjtudanasvp`
- **Tabla:** `public.tasks`

## Deploy

```bash
npx wrangler pages deploy . --project-name tracker --branch main
```

Solo hace falta si cambia `index.html`. Los `.sql` no se despliegan.

## SQL / migraciones (en orden)

| Archivo | Cuándo | Qué hace |
|---|---|---|
| `migrate-to-iso.sql` | Base vieja (fechas DD-MM-YYYY) | Normaliza `day` a ISO, RLS inicial |
| `migrate-to-auth.sql` | Base multi-usuario | Agrega `user_id`, default `auth.uid()`, políticas por usuario |
| `secure-rls.sql` | **Ahora / cada vez que se quiera asegurar** | RLS estricto por usuario, idempotente y transaccional |
| `add-instalacion.sql` | Al agregar el tipo "Instalación" | Agrega columna `inst` (1 punto), sin tocar datos |
| `fix-defaults.sql` | **OBSOLETO** | No ejecutar después de la migración de auth |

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
