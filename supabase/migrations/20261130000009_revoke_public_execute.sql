-- 0009: las funciones de admin creadas en 0007 y 0008 quedaron ejecutables por PUBLIC
-- (y por tanto por anon). `alter default privileges ... in schema public` (0006) no
-- quita el EXECUTE que Postgres concede a PUBLIC por defecto, así que cada función
-- nueva necesita su propio revoke. No era explotable (todas exigen is_admin()), pero
-- rompe la regla del proyecto: anon no ejecuta nada del esquema public.

revoke execute on function
  public.admin_save_mass(uuid, timestamptz, public.mass_kind, text, text, text, uuid[]),
  public.admin_create_draft_masses(jsonb),
  public.admin_publish_drafts(timestamptz, timestamptz),
  public.admin_discard_drafts(timestamptz, timestamptz)
from public, anon;

grant execute on function
  public.admin_save_mass(uuid, timestamptz, public.mass_kind, text, text, text, uuid[]),
  public.admin_create_draft_masses(jsonb),
  public.admin_publish_drafts(timestamptz, timestamptz),
  public.admin_discard_drafts(timestamptz, timestamptz)
to authenticated;
