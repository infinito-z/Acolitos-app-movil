-- 0005: bucket de avatares, Realtime y endurecimiento de privilegios.

-- Storage: bucket privado, ruta {uid}/avatar.ext ------------------------------------------
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('avatars', 'avatars', false, 2097152, array['image/jpeg', 'image/png', 'image/webp'])
on conflict (id) do update
  set public = false,
      file_size_limit = excluded.file_size_limit,
      allowed_mime_types = excluded.allowed_mime_types;

create policy avatars_select on storage.objects
  for select to authenticated
  using (bucket_id = 'avatars' and public.is_active_member());

create policy avatars_insert on storage.objects
  for insert to authenticated
  with check (bucket_id = 'avatars' and (storage.foldername(name))[1] = (select auth.uid())::text);

create policy avatars_update on storage.objects
  for update to authenticated
  using (bucket_id = 'avatars' and (storage.foldername(name))[1] = (select auth.uid())::text)
  with check (bucket_id = 'avatars' and (storage.foldername(name))[1] = (select auth.uid())::text);

create policy avatars_delete on storage.objects
  for delete to authenticated
  using (bucket_id = 'avatars' and (storage.foldername(name))[1] = (select auth.uid())::text);

-- Realtime (respeta RLS) ---------------------------------------------------------------------
alter publication supabase_realtime add table
  public.masses, public.mass_assignments, public.announcements,
  public.notifications, public.attendance;

-- Privilegios -----------------------------------------------------------------------------------
-- anon no toca nada del esquema public.
revoke all on all tables in schema public from anon;
revoke all on all sequences in schema public from anon;

-- Las funciones nacen ejecutables por PUBLIC: se cierra y se abre solo lo necesario.
revoke execute on all functions in schema public from public, anon;

grant execute on function
  public.is_admin(),
  public.is_active_member(),
  public.lima_date(timestamptz),
  public.attendance_window_open(uuid),
  public.my_attendance_stats(),
  public.monthly_participation(uuid, int),
  public.mass_roster(uuid),
  public.admin_dashboard(),
  public.set_announcement_pin(uuid, boolean),
  public.mark_all_notifications_read()
to authenticated;

-- Defensa en profundidad además de RLS.
revoke insert, delete on public.profiles, public.profile_private from authenticated;
revoke insert on public.notifications from authenticated;
revoke update on public.notifications from authenticated;
grant update (read_at) on public.notifications to authenticated;
