-- 0003: avisos, eventos personales, notificaciones in-app y sus triggers.

create type public.announcement_category as enum ('urgente', 'aviso', 'noticia');
create type public.notification_type as enum ('mass_updated', 'mass_cancelled', 'assigned', 'announcement');

-- announcements -------------------------------------------------------------------

create table public.announcements (
  id           uuid primary key default gen_random_uuid(),
  category     public.announcement_category not null default 'aviso',
  title        text not null check (length(trim(title)) > 0),
  body         text not null check (length(trim(body)) > 0),
  is_pinned    boolean not null default false,
  published_at timestamptz not null default now(),
  created_by   uuid references public.profiles (id) on delete set null default auth.uid(),
  created_at   timestamptz not null default now(),
  updated_at   timestamptz not null default now(),
  updated_by   uuid references public.profiles (id) on delete set null
);
create index announcements_published_idx on public.announcements (published_at desc);
-- Máximo un aviso fijado a la vez.
create unique index announcements_one_pinned on public.announcements (is_pinned) where is_pinned;

create trigger announcements_set_audit
  before update on public.announcements
  for each row execute function public.set_audit_fields();

-- Fija/desfija un aviso desfijando el anterior en la misma transacción.
create function public.set_announcement_pin(p_id uuid, p_pinned boolean) returns void
language plpgsql set search_path = '' as $$
begin
  if not public.is_admin() then
    raise exception 'Solo el administrador puede fijar avisos.' using errcode = '42501';
  end if;
  if p_pinned then
    update public.announcements set is_pinned = false where is_pinned and id <> p_id;
  end if;
  update public.announcements set is_pinned = p_pinned where id = p_id;
end $$;

-- personal_events (privados: ni el admin los lee) ------------------------------------

create table public.personal_events (
  id               uuid primary key default gen_random_uuid(),
  owner_id         uuid not null default auth.uid() references public.profiles (id) on delete cascade,
  title            text not null check (length(trim(title)) > 0),
  starts_at        timestamptz not null,
  location         text,
  reminder_minutes smallint check (reminder_minutes in (15, 60)),
  created_at       timestamptz not null default now(),
  updated_at       timestamptz not null default now()
);
create index personal_events_owner_idx on public.personal_events (owner_id, starts_at);

create trigger personal_events_set_updated_at
  before update on public.personal_events
  for each row execute function public.set_updated_at();

-- notifications -------------------------------------------------------------------------

create table public.notifications (
  id              uuid primary key default gen_random_uuid(),
  recipient_id    uuid not null references public.profiles (id) on delete cascade,
  type            public.notification_type not null,
  title           text not null,
  body            text not null default '',
  mass_id         uuid references public.masses (id) on delete set null,
  announcement_id uuid references public.announcements (id) on delete set null,
  read_at         timestamptz,
  created_at      timestamptz not null default now()
);
create index notifications_recipient_idx on public.notifications (recipient_id, created_at desc);
create index notifications_unread_idx on public.notifications (recipient_id) where read_at is null;

create function public.mark_all_notifications_read() returns void
language sql set search_path = '' as $$
  update public.notifications set read_at = now()
  where recipient_id = auth.uid() and read_at is null
$$;

-- Fan-out de notificaciones (SECURITY DEFINER: los clientes no pueden insertar) ------------

create function public.notify_mass_changed() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if tg_op = 'UPDATE' then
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
      where ma.mass_id = new.id;
    end if;
    return new;
  end if;

  insert into public.notifications (recipient_id, type, title, body, mass_id)
  select ma.acolyte_id, 'mass_cancelled'::public.notification_type, 'Misa cancelada',
         old.title || ' · ' || to_char(old.starts_at at time zone 'America/Lima', 'DD/MM HH24:MI'),
         null
  from public.mass_assignments ma
  where ma.mass_id = old.id;
  return old;
end $$;

create trigger masses_notify_update
  after update on public.masses
  for each row execute function public.notify_mass_changed();

create trigger masses_notify_delete
  before delete on public.masses
  for each row execute function public.notify_mass_changed();

create function public.notify_assignment() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  insert into public.notifications (recipient_id, type, title, body, mass_id)
  select new.acolyte_id, 'assigned'::public.notification_type, 'Nueva misa asignada',
         m.title || ' · ' || to_char(m.starts_at at time zone 'America/Lima', 'DD/MM HH24:MI'),
         m.id
  from public.masses m
  where m.id = new.mass_id;
  return new;
end $$;

create trigger mass_assignments_notify
  after insert on public.mass_assignments
  for each row execute function public.notify_assignment();

create function public.notify_announcement() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  insert into public.notifications (recipient_id, type, title, body, announcement_id)
  select p.id, 'announcement'::public.notification_type, new.title, left(new.body, 140), new.id
  from public.profiles p
  where p.is_active;
  return new;
end $$;

create trigger announcements_notify
  after insert on public.announcements
  for each row execute function public.notify_announcement();

-- RLS ------------------------------------------------------------------------------------------

alter table public.announcements enable row level security;
alter table public.personal_events enable row level security;
alter table public.notifications enable row level security;

create policy announcements_select on public.announcements
  for select to authenticated using (public.is_active_member());
create policy announcements_insert on public.announcements
  for insert to authenticated with check (public.is_admin());
create policy announcements_update on public.announcements
  for update to authenticated using (public.is_admin()) with check (public.is_admin());
create policy announcements_delete on public.announcements
  for delete to authenticated using (public.is_admin());

create policy personal_events_select on public.personal_events
  for select to authenticated using (owner_id = (select auth.uid()));
create policy personal_events_insert on public.personal_events
  for insert to authenticated with check (owner_id = (select auth.uid()));
create policy personal_events_update on public.personal_events
  for update to authenticated
  using (owner_id = (select auth.uid())) with check (owner_id = (select auth.uid()));
create policy personal_events_delete on public.personal_events
  for delete to authenticated using (owner_id = (select auth.uid()));

create policy notifications_select on public.notifications
  for select to authenticated using (recipient_id = (select auth.uid()));
create policy notifications_update on public.notifications
  for update to authenticated
  using (recipient_id = (select auth.uid())) with check (recipient_id = (select auth.uid()));
create policy notifications_delete on public.notifications
  for delete to authenticated using (recipient_id = (select auth.uid()));
