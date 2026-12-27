-- 0007: guardado atómico de misas con sus acólitos asignados.

-- Crea (p_id null) o edita una misa y sincroniza sus asignaciones en una sola transacción.
-- Quitar a un acólito borra su registro de asistencia en esa misa (FK en cascada).
create function public.admin_save_mass(
  p_id        uuid,
  p_starts_at timestamptz,
  p_kind      public.mass_kind,
  p_title     text,
  p_location  text,
  p_notes     text,
  p_acolytes  uuid[]
) returns uuid
language plpgsql set search_path = '' as $$
declare
  v_id   uuid;
  v_ids  uuid[] := coalesce(p_acolytes, '{}');
  v_loc  text   := coalesce(nullif(trim(p_location), ''), 'Templo parroquial');
  v_note text   := nullif(trim(p_notes), '');
begin
  if not public.is_admin() then
    raise exception 'Solo el administrador puede gestionar misas.' using errcode = '42501';
  end if;

  if p_id is null then
    insert into public.masses (starts_at, kind, title, location, notes)
    values (p_starts_at, p_kind, p_title, v_loc, v_note)
    returning id into v_id;
  else
    -- Primero se quitan los que salen (no deben recibir "misa actualizada")...
    delete from public.mass_assignments
    where mass_id = p_id and acolyte_id <> all (v_ids);

    update public.masses
    set starts_at = p_starts_at, kind = p_kind, title = p_title,
        location = v_loc, notes = v_note
    where id = p_id
    returning id into v_id;

    if v_id is null then
      raise exception 'La misa no existe.' using errcode = 'P0002';
    end if;
  end if;

  -- ...y al final se agregan los nuevos (reciben solo "misa asignada").
  insert into public.mass_assignments (mass_id, acolyte_id)
  select v_id, p.id
  from public.profiles p
  where p.id = any (v_ids) and p.is_active
  on conflict do nothing;

  return v_id;
end $$;

grant execute on function public.admin_save_mass(uuid, timestamptz, public.mass_kind, text, text, text, uuid[])
  to authenticated;

-- "Misa actualizada" solo para quienes ya estaban asignados antes de esta transacción.
create or replace function public.notify_mass_changed() returns trigger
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
      where ma.mass_id = new.id
        and ma.created_at < now();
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

revoke execute on function public.notify_mass_changed() from public, anon, authenticated;
