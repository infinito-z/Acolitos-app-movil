-- 0001: enums base, helpers, profiles, profile_private, roles protegidos, RLS.

create type public.app_role as enum ('acolito', 'admin');
create type public.acolyte_category as enum ('menores', 'intermedios', 'mayores', 'coordinacion');

-- Helpers genéricos ---------------------------------------------------------

create function public.set_updated_at() returns trigger
language plpgsql set search_path = '' as $$
begin
  new.updated_at := now();
  return new;
end $$;

-- Para tablas con columna updated_by (auditoría).
create function public.set_audit_fields() returns trigger
language plpgsql set search_path = '' as $$
begin
  new.updated_at := now();
  new.updated_by := auth.uid();
  return new;
end $$;

-- Fecha calendario en Lima (el "día de la misa" se calcula siempre en esta zona).
create function public.lima_date(ts timestamptz) returns date
language sql immutable set search_path = '' as $$
  select (ts at time zone 'America/Lima')::date
$$;

-- profiles --------------------------------------------------------------------

create table public.profiles (
  id          uuid primary key references auth.users (id) on delete cascade,
  first_names text not null check (length(trim(first_names)) > 0),
  last_names  text not null check (length(trim(last_names)) > 0),
  category    public.acolyte_category not null default 'menores',
  role        public.app_role not null default 'acolito',
  joined_on   date not null default current_date,
  avatar_path text,
  is_active   boolean not null default true,
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now(),
  updated_by  uuid references public.profiles (id) on delete set null
);

create index profiles_active_idx on public.profiles (is_active, role);

-- Datos personales: solo el dueño y los administradores (RLS es por fila, no por columna).
create table public.profile_private (
  id         uuid primary key references public.profiles (id) on delete cascade,
  birth_date date,
  phone      text,
  address    text,
  updated_at timestamptz not null default now()
);

-- Funciones de autorización ---------------------------------------------------
-- SECURITY DEFINER para no provocar recursión de RLS sobre profiles.

create function public.is_admin() returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from public.profiles
    where id = auth.uid() and role = 'admin' and is_active
  )
$$;

create function public.is_active_member() returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from public.profiles
    where id = auth.uid() and is_active
  )
$$;

-- Alta automática de perfil al crear el usuario en auth.users ---------------------
-- Siempre role = 'acolito'. El rol NUNCA se lee de raw_user_meta_data.
-- Las altas las hace la Edge Function admin-users (invitación); signups públicos deshabilitados.

create function public.handle_new_user() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  insert into public.profiles (id, first_names, last_names, category, joined_on)
  values (
    new.id,
    coalesce(nullif(trim(new.raw_user_meta_data ->> 'first_names'), ''), 'Sin nombre'),
    coalesce(nullif(trim(new.raw_user_meta_data ->> 'last_names'), ''), 'Sin apellido'),
    coalesce((new.raw_user_meta_data ->> 'category')::public.acolyte_category, 'menores'),
    coalesce((new.raw_user_meta_data ->> 'joined_on')::date, current_date)
  );
  insert into public.profile_private (id, birth_date)
  values (new.id, (new.raw_user_meta_data ->> 'birth_date')::date);
  return new;
end $$;

create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

-- Columnas protegidas -----------------------------------------------------------
-- uid nulo = contexto de servidor (service_role / SQL editor): permitido.

create function public.protect_profile_columns() returns trigger
language plpgsql set search_path = '' as $$
declare
  v_uid uuid := auth.uid();
begin
  if v_uid is null then
    return new;
  end if;

  if public.is_admin() then
    if new.id = v_uid
       and (new.role is distinct from old.role or new.is_active is distinct from old.is_active) then
      raise exception 'No puedes cambiar tu propio rol ni desactivarte.' using errcode = '42501';
    end if;
    new.updated_by := v_uid;
    return new;
  end if;

  if new.id is distinct from old.id
     or new.role is distinct from old.role
     or new.category is distinct from old.category
     or new.first_names is distinct from old.first_names
     or new.last_names is distinct from old.last_names
     or new.joined_on is distinct from old.joined_on
     or new.is_active is distinct from old.is_active then
    raise exception 'Solo el administrador puede modificar estos datos.' using errcode = '42501';
  end if;

  new.updated_by := v_uid;
  return new;
end $$;

create trigger profiles_protect_columns
  before update on public.profiles
  for each row execute function public.protect_profile_columns();

create trigger profiles_set_updated_at
  before update on public.profiles
  for each row execute function public.set_updated_at();

create function public.protect_profile_private_columns() returns trigger
language plpgsql set search_path = '' as $$
begin
  if auth.uid() is null or public.is_admin() then
    return new;
  end if;
  if new.id is distinct from old.id or new.birth_date is distinct from old.birth_date then
    raise exception 'La fecha de nacimiento la modifica el administrador.' using errcode = '42501';
  end if;
  return new;
end $$;

create trigger profile_private_protect_columns
  before update on public.profile_private
  for each row execute function public.protect_profile_private_columns();

create trigger profile_private_set_updated_at
  before update on public.profile_private
  for each row execute function public.set_updated_at();

-- RLS ------------------------------------------------------------------------------

alter table public.profiles enable row level security;
alter table public.profile_private enable row level security;

-- Sin políticas de INSERT/DELETE: solo el trigger handle_new_user crea perfiles.
create policy profiles_select on public.profiles
  for select to authenticated
  using (id = (select auth.uid()) or public.is_active_member());

create policy profiles_update on public.profiles
  for update to authenticated
  using (id = (select auth.uid()) or public.is_admin())
  with check (id = (select auth.uid()) or public.is_admin());

create policy profile_private_select on public.profile_private
  for select to authenticated
  using (id = (select auth.uid()) or public.is_admin());

create policy profile_private_update on public.profile_private
  for update to authenticated
  using (id = (select auth.uid()) or public.is_admin())
  with check (id = (select auth.uid()) or public.is_admin());
