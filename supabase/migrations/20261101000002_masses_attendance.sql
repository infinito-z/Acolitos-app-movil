-- 0002: misas, asignaciones y asistencia.

create type public.mass_kind as enum ('dominical', 'semana', 'solemnidad', 'difuntos', 'vigilia', 'sacramento');
create type public.attendance_status as enum ('asistio', 'no_asistio');

create table public.masses (
  id         uuid primary key default gen_random_uuid(),
  starts_at  timestamptz not null,
  kind       public.mass_kind not null,
  title      text not null check (length(trim(title)) > 0),
  location   text not null default 'Templo parroquial',
  notes      text,
  created_by uuid references public.profiles (id) on delete set null default auth.uid(),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  updated_by uuid references public.profiles (id) on delete set null
);
create index masses_starts_at_idx on public.masses (starts_at);

create trigger masses_set_audit
  before update on public.masses
  for each row execute function public.set_audit_fields();

create table public.mass_assignments (
  mass_id     uuid not null references public.masses (id) on delete cascade,
  acolyte_id  uuid not null references public.profiles (id) on delete cascade,
  assigned_by uuid references public.profiles (id) on delete set null default auth.uid(),
  created_at  timestamptz not null default now(),
  primary key (mass_id, acolyte_id)
);
create index mass_assignments_acolyte_idx on public.mass_assignments (acolyte_id, mass_id);

-- "Pendiente" = asignación sin fila en attendance (estado derivado, no se guarda).
create table public.attendance (
  id          uuid primary key default gen_random_uuid(),
  mass_id     uuid not null,
  acolyte_id  uuid not null,
  status      public.attendance_status not null,
  recorded_by uuid references public.profiles (id) on delete set null default auth.uid(),
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now(),
  constraint attendance_unique_per_mass unique (mass_id, acolyte_id),
  -- Solo acólitos asignados pueden tener registro; si se borra la misa o la asignación, se borra el registro.
  constraint attendance_assignment_fk foreign key (mass_id, acolyte_id)
    references public.mass_assignments (mass_id, acolyte_id) on delete cascade
);
create index attendance_acolyte_idx on public.attendance (acolyte_id, created_at);

create function public.stamp_attendance() returns trigger
language plpgsql set search_path = '' as $$
begin
  new.updated_at := now();
  if auth.uid() is not null then
    new.recorded_by := auth.uid();
  end if;
  return new;
end $$;

create trigger attendance_stamp
  before insert or update on public.attendance
  for each row execute function public.stamp_attendance();

-- Ventana de registro: desde el día de la misa hasta 7 días después (zona Lima).
create function public.attendance_window_open(p_mass uuid) returns boolean
language sql stable set search_path = '' as $$
  select exists (
    select 1 from public.masses m
    where m.id = p_mass
      and public.lima_date(now()) between public.lima_date(m.starts_at)
                                      and public.lima_date(m.starts_at) + 7
  )
$$;

-- RLS ------------------------------------------------------------------------------

alter table public.masses enable row level security;
alter table public.mass_assignments enable row level security;
alter table public.attendance enable row level security;

create policy masses_select on public.masses
  for select to authenticated using (public.is_active_member());
create policy masses_insert on public.masses
  for insert to authenticated with check (public.is_admin());
create policy masses_update on public.masses
  for update to authenticated using (public.is_admin()) with check (public.is_admin());
create policy masses_delete on public.masses
  for delete to authenticated using (public.is_admin());

create policy mass_assignments_select on public.mass_assignments
  for select to authenticated using (public.is_active_member());
create policy mass_assignments_insert on public.mass_assignments
  for insert to authenticated with check (public.is_admin());
create policy mass_assignments_delete on public.mass_assignments
  for delete to authenticated using (public.is_admin());

create policy attendance_select on public.attendance
  for select to authenticated
  using (acolyte_id = (select auth.uid()) or public.is_admin());

create policy attendance_insert on public.attendance
  for insert to authenticated
  with check (
    public.is_admin()
    or (acolyte_id = (select auth.uid()) and public.attendance_window_open(mass_id))
  );

create policy attendance_update on public.attendance
  for update to authenticated
  using (
    public.is_admin()
    or (acolyte_id = (select auth.uid()) and public.attendance_window_open(mass_id))
  )
  with check (
    public.is_admin()
    or (acolyte_id = (select auth.uid()) and public.attendance_window_open(mass_id))
  );

create policy attendance_delete on public.attendance
  for delete to authenticated
  using (
    public.is_admin()
    or (acolyte_id = (select auth.uid()) and public.attendance_window_open(mass_id))
  );
