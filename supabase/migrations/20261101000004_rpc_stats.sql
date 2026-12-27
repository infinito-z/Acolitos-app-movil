-- 0004: RPCs de estadísticas y consulta administrativa.

-- Estadísticas del acólito actual. % = asistió / (asistió + no asistió).
create function public.my_attendance_stats()
returns table (attended int, missed int, pending int, upcoming int, pct int)
language sql stable set search_path = '' as $$
  with mine as (
    select m.starts_at, a.status
    from public.mass_assignments ma
    join public.masses m on m.id = ma.mass_id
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

-- Participación mensual. p_acolyte = null => todo el grupo (solo admin).
create function public.monthly_participation(p_acolyte uuid default auth.uid(), p_months int default 5)
returns table (month_start date, attended int, missed int, pct int)
language plpgsql stable set search_path = '' as $$
begin
  if (p_acolyte is null or p_acolyte <> auth.uid()) and not public.is_admin() then
    raise exception 'No autorizado.' using errcode = '42501';
  end if;

  return query
  with months as (
    select (date_trunc('month', now() at time zone 'America/Lima')
            - make_interval(months => g))::date as ms
    from generate_series(0, greatest(p_months, 1) - 1) g
  ), recs as (
    select date_trunc('month', m.starts_at at time zone 'America/Lima')::date as ms, a.status
    from public.attendance a
    join public.masses m on m.id = a.mass_id
    where p_acolyte is null or a.acolyte_id = p_acolyte
  )
  select mo.ms,
         (count(*) filter (where r.status = 'asistio'))::int,
         (count(*) filter (where r.status = 'no_asistio'))::int,
         case when count(r.status) > 0
              then round((count(*) filter (where r.status = 'asistio')) * 100.0 / count(r.status))::int
              else 0 end
  from months mo
  left join recs r on r.ms = mo.ms
  group by mo.ms
  order by mo.ms;
end $$;

-- Roster de una misa (admin): acólitos asignados + estado + % de los últimos 12 meses.
create function public.mass_roster(p_mass uuid)
returns table (acolyte_id uuid, first_names text, last_names text,
               category public.acolyte_category, status public.attendance_status, yearly_pct int)
language plpgsql stable set search_path = '' as $$
begin
  if not public.is_admin() then
    raise exception 'No autorizado.' using errcode = '42501';
  end if;

  return query
  select p.id, p.first_names, p.last_names, p.category, a.status,
         coalesce((
           select round((count(*) filter (where x.status = 'asistio')) * 100.0 / nullif(count(*), 0))::int
           from public.attendance x
           join public.masses mm on mm.id = x.mass_id
           where x.acolyte_id = p.id and mm.starts_at >= now() - interval '1 year'
         ), 0)
  from public.mass_assignments ma
  join public.profiles p on p.id = ma.acolyte_id
  left join public.attendance a on a.mass_id = ma.mass_id and a.acolyte_id = ma.acolyte_id
  where ma.mass_id = p_mass
  order by p.first_names, p.last_names;
end $$;

-- KPIs del panel de administración.
create function public.admin_dashboard()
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
      where date_trunc('month', starts_at at time zone 'America/Lima')
          = date_trunc('month', now() at time zone 'America/Lima')),
    (select count(*)::int from public.announcements);
end $$;
