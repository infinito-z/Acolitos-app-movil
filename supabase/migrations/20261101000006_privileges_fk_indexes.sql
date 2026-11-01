-- 0006: cierra EXECUTE explícito a authenticated (grant por defecto de Supabase) y
-- vuelve a abrir solo lo necesario; indexa FKs de auditoría.

revoke execute on all functions in schema public from authenticated;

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

-- Funciones futuras no nacen ejecutables por los roles de la API.
alter default privileges in schema public revoke execute on functions from public, anon, authenticated;

create index announcements_created_by_idx on public.announcements (created_by);
create index announcements_updated_by_idx on public.announcements (updated_by);
create index attendance_recorded_by_idx on public.attendance (recorded_by);
create index mass_assignments_assigned_by_idx on public.mass_assignments (assigned_by);
create index masses_created_by_idx on public.masses (created_by);
create index masses_updated_by_idx on public.masses (updated_by);
create index notifications_announcement_idx on public.notifications (announcement_id);
create index notifications_mass_idx on public.notifications (mass_id);
create index profiles_updated_by_idx on public.profiles (updated_by);
