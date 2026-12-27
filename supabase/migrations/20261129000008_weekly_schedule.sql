-- 0008: horario base semanal, disponibilidad de los acólitos y misas en borrador.
--
-- Flujo: el admin genera la semana (lunes a domingo) a partir del horario base,
-- la app reparte a los acólitos según su disponibilidad, el admin ajusta el
-- borrador y lo publica. Mientras es borrador los acólitos no lo ven y nadie
-- recibe notificaciones; al publicar cada asignado recibe "Nueva misa asignada".

-- Horario base ----------------------------------------------------------------------

create table public.mass_slots (
  id         uuid primary key default gen_random_uuid(),
  -- ISO 8601: 1 = lunes … 7 = domingo.
  weekday    smallint not null check (weekday between 1 and 7),
  -- Hora de Lima.
  starts_at  time not null,
  kind       public.mass_kind not null,
  created_at timestamptz not null default now(),
  constraint mass_slots_unique unique (weekday, starts_at)
);

insert into public.mass_slots (weekday, starts_at, kind)
select d, time '19:00', 'semana'::public.mass_kind from generate_series(1, 6) d
union all
select 7, t, 'dominical'::public.mass_kind
from unnest(array[time '08:00', time '10:00', time '12:00', time '18:00', time '19:30']) t;

-- Disponibilidad (por horario exacto) ----------------------------------------------------

create table public.acolyte_availability (
  acolyte_id uuid not null references public.profiles (id) on delete cascade,
  slot_id    uuid not null references public.mass_slots (id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (acolyte_id, slot_id)
);
create index acolyte_availability_slot_idx on public.acolyte_availability (slot_id);

-- Misas en borrador -----------------------------------------------------------------------

alter table public.masses add column is_draft boolean not null default false;
create index masses_draft_idx on public.masses (starts_at) where is_draft;

-- RLS -------------------------------------------------------------------------------------

alter table public.mass_slots enable row level security;
alter table public.acolyte_availability enable row level security;

create policy mass_slots_select on public.mass_slots
  for select to authenticated using (public.is_active_member());
create policy mass_slots_insert on public.mass_slots
  for insert to authenticated with check (public.is_admin());
create policy mass_slots_update on public.mass_slots
  for update to authenticated using (public.is_admin()) with check (public.is_admin());
create policy mass_slots_delete on public.mass_slots
  for delete to authenticated using (public.is_admin());

-- Cada acólito ve y marca la suya; el admin, la de todos.
create policy acolyte_availability_select on public.acolyte_availability
  for select to authenticated
  using (acolyte_id = (select auth.uid()) or public.is_admin());
create policy acolyte_availability_insert on public.acolyte_availability
  for insert to authenticated
  with check ((acolyte_id = (select auth.uid()) and public.is_active_member()) or public.is_admin());
create policy acolyte_availability_delete on public.acolyte_availability
  for delete to authenticated
  using ((acolyte_id = (select auth.uid()) and public.is_active_member()) or public.is_admin());

-- Los borradores (y sus asignaciones) solo los ve el admin.
drop policy masses_select on public.masses;
create policy masses_select on public.masses
  for select to authenticated
  using (public.is_admin() or (public.is_active_member() and not is_draft));

drop policy mass_assignments_select on public.mass_assignments;
create policy mass_assignments_select on public.mass_assignments
  for select to authenticated
  using (
    public.is_admin()
    or (public.is_active_member()
        and exists (select 1 from public.masses m where m.id = mass_id and not m.is_draft))
  );

revoke all on public.mass_slots, public.acolyte_availability from anon;
revoke update on public.acolyte_availability from authenticated;

alter publication supabase_realtime add table public.acolyte_availability;

-- En un borrador no se registra asistencia.
create or replace function public.attendance_window_open(p_mass uuid) returns boolean
language sql stable set search_path = '' as $$
  select exists (
    select 1 from public.masses m
    where m.id = p_mass
      and not m.is_draft
      and public.lima_date(now()) between public.lima_date(m.starts_at)
                                      and public.lima_date(m.starts_at) + 7
  )
$$;

-- Notificaciones: nada mientras es borrador; al publicar, "Nueva misa asignada" ---------------

create or replace function public.notify_assignment() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  insert into public.notifications (recipient_id, type, title, body, mass_id)
  select new.acolyte_id, 'assigned'::public.notification_type, 'Nueva misa asignada',
         m.title || ' · ' || to_char(m.starts_at at time zone 'America/Lima', 'DD/MM HH24:MI'),
         m.id
  from public.masses m
  where m.id = new.mass_id and not m.is_draft;
  return new;
end $$;

create or replace function public.notify_mass_changed() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if tg_op = 'UPDATE' then
    if new.is_draft then
      return new;
    end if;
    -- Publicación: todos los asignados reciben la asignación.
    if old.is_draft then
      insert into public.notifications (recipient_id, type, title, body, mass_id)
      select ma.acolyte_id, 'assigned'::public.notification_type, 'Nueva misa asignada',
             new.title || ' · ' || to_char(new.starts_at at time zone 'America/Lima', 'DD/MM HH24:MI'),
             new.id
      from public.mass_assignments ma
      where ma.mass_id = new.id;
      return new;
    end if;
    if new.starts_at is distinct from old.starts_at
       or new.title is distinct from old.title
       or new.kind is distinct from old.kind
       or new.location is distinct from old.location
       or new.notes is distinct from old.notes then
      insert into public.notifications (recipient_id, type, title, body, mass_id)
      select ma.acolyte_id, 'mass_updated'::public.notification_type, 'Misa actualizada',
             new.title || ' · ' || to_char(new.starts_at at time zone 'America/Lima', 'DD/MM HH24:MI'),
             new.id
      from public.mass_assignments ma
      where ma.mass_id = new.id
        and ma.created_at < now();
    end if;
    return new;
  end if;

  if old.is_draft then
    return old;
  end if;
  insert into public.notifications (recipient_id, type, title, body, mass_id)
  select ma.acolyte_id, 'mass_cancelled'::public.notification_type, 'Misa cancelada',
         old.title || ' · ' || to_char(old.starts_at at time zone 'America/Lima', 'DD/MM HH24:MI'),
         null
  from public.mass_assignments ma
  where ma.mass_id = old.id;
  return old;
end $$;

-- Estadísticas: los borradores no cuentan ----------------------------------------------------

create or replace function public.my_attendance_stats()
returns table (attended int, missed int, pending int, upcoming int, pct int)
language sql stable set search_path = '' as $$
  with mine as (
    select m.starts_at, a.status
    from public.mass_assignments ma
    join public.masses m on m.id = ma.mass_id and not m.is_draft
    left join public.attendance a
      on a.mass_id = ma.mass_id and a.acolyte_id = ma.acolyte_id
    where ma.acolyte_id = auth.uid()
  ), agg as (
    select
      (count(*) filter (where status = 'asistio'))::int    as attended,
      (count(*) filter (where status = 'no_asistio'))::int as missed,
      (count(*) filter (where status is null
                          and public.lima_date(starts_at) <= public.lima_date(now())))::int as pending,
      (count(*) filter (where status is null
                          and public.lima_date(starts_at) >  public.lima_date(now())))::int as upcoming
    from mine
  )
  select attended, missed, pending, upcoming,
         case when attended + missed > 0
              then round(attended * 100.0 / (attended + missed))::int else 0 end
  from agg
$$;

create or replace function public.admin_dashboard()
returns table (active_acolytes int, avg_attendance int, masses_this_month int, announcements int)
language plpgsql stable set search_path = '' as $$
begin
  if not public.is_admin() then
    raise exception 'No autorizado.' using errcode = '42501';
  end if;

  return query
  select
    (select count(*)::int from public.profiles where is_active and role = 'acolito'),
    coalesce((
      select round((count(*) filter (where a.status = 'asistio')) * 100.0 / nullif(count(*), 0))::int
      from public.attendance a
      join public.masses m on m.id = a.mass_id
      where m.starts_at >= now() - interval '1 year'
    ), 0),
    (select count(*)::int from public.masses
      where not is_draft
        and date_trunc('month', starts_at at time zone 'America/Lima')
          = date_trunc('month', now() at time zone 'America/Lima')),
    (select count(*)::int from public.announcements);
end $$;

-- RPCs de la semana --------------------------------------------------------------------------

-- Crea misas en borrador con sus asignados. p_masses:
--   [{"starts_at": timestamptz, "kind": mass_kind, "title": text, "acolytes": [uuid]}]
-- No duplica: si ya hay una misa (publicada o borrador) a esa hora, la omite.
create function public.admin_create_draft_masses(p_masses jsonb) returns int
language plpgsql set search_path = '' as $$
declare
  v_item  jsonb;
  v_id    uuid;
  v_count int := 0;
begin
  if not public.is_admin() then
    raise exception 'Solo el administrador puede armar el horario.' using errcode = '42501';
  end if;

  for v_item in select * from jsonb_array_elements(coalesce(p_masses, '[]'::jsonb)) loop
    if exists (
      select 1 from public.masses where starts_at = (v_item ->> 'starts_at')::timestamptz
    ) then
      continue;
    end if;

    insert into public.masses (starts_at, kind, title, is_draft)
    values ((v_item ->> 'starts_at')::timestamptz,
            (v_item ->> 'kind')::public.mass_kind,
            v_item ->> 'title',
            true)
    returning id into v_id;

    insert into public.mass_assignments (mass_id, acolyte_id)
    select v_id, p.id
    from public.profiles p
    where p.is_active
      and p.id in (
        select x::uuid from jsonb_array_elements_text(coalesce(v_item -> 'acolytes', '[]'::jsonb)) x
      );

    v_count := v_count + 1;
  end loop;

  return v_count;
end $$;

-- Publica los borradores del rango [p_from, p_to). Cada misa necesita al menos un acólito.
create function public.admin_publish_drafts(p_from timestamptz, p_to timestamptz) returns int
language plpgsql set search_path = '' as $$
declare
  v_missing text;
  v_count   int;
begin
  if not public.is_admin() then
    raise exception 'Solo el administrador puede publicar el horario.' using errcode = '42501';
  end if;

  select string_agg(to_char(m.starts_at at time zone 'America/Lima', 'DD/MM HH24:MI'), ', '
                    order by m.starts_at)
    into v_missing
  from public.masses m
  where m.is_draft and m.starts_at >= p_from and m.starts_at < p_to
    and not exists (select 1 from public.mass_assignments ma where ma.mass_id = m.id);

  if v_missing is not null then
    raise exception 'Cada misa necesita al menos un acólito. Falta en: %.', v_missing
      using errcode = 'P0001';
  end if;

  update public.masses set is_draft = false
  where is_draft and starts_at >= p_from and starts_at < p_to;
  get diagnostics v_count = row_count;
  return v_count;
end $$;

-- Borra los borradores del rango (las misas publicadas no se tocan).
create function public.admin_discard_drafts(p_from timestamptz, p_to timestamptz) returns int
language plpgsql set search_path = '' as $$
declare
  v_count int;
begin
  if not public.is_admin() then
    raise exception 'Solo el administrador puede descartar el horario.' using errcode = '42501';
  end if;
  delete from public.masses where is_draft and starts_at >= p_from and starts_at < p_to;
  get diagnostics v_count = row_count;
  return v_count;
end $$;

grant execute on function
  public.admin_create_draft_masses(jsonb),
  public.admin_publish_drafts(timestamptz, timestamptz),
  public.admin_discard_drafts(timestamptz, timestamptz)
to authenticated;

revoke execute on function public.notify_mass_changed(), public.notify_assignment()
  from public, anon, authenticated;
