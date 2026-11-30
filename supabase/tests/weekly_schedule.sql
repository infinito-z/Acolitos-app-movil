-- Prueba del horario semanal: disponibilidad, borradores, publicación y descarte.
-- Termina SIEMPRE con una excepción que revierte todo; el informe va en el mensaje.
-- Éxito = "fallos" vacío.

do $do$
declare
  a uuid := gen_random_uuid(); b uuid := gen_random_uuid(); c uuid := gen_random_uuid();
  s_mon uuid; s_sun uuid; n int; res jsonb := '[]'::jsonb;
  w_from timestamptz := '2099-01-05 00:00-05'; w_to timestamptz := '2099-01-12 00:00-05';
begin
  execute $f$
    create function public.zz_try(p_sql text, p_state text default null)
    returns jsonb language plpgsql as $fn$
    begin
      execute p_sql;
      return jsonb_build_object('ok', p_state is null, 'got', 'success');
    exception when others then
      return jsonb_build_object('ok', p_state is not null and sqlstate = p_state, 'got', sqlstate,
                                'msg', sqlerrm);
    end $fn$
  $f$;
  grant execute on function public.zz_try(text, text) to authenticated;

  insert into auth.users (id, email, raw_user_meta_data, aud, role) values
    (a, 'a@t.local', '{"first_names":"Admin","last_names":"T"}', 'authenticated', 'authenticated'),
    (b, 'b@t.local', '{"first_names":"Beto","last_names":"T"}', 'authenticated', 'authenticated'),
    (c, 'c@t.local', '{"first_names":"Cesar","last_names":"T"}', 'authenticated', 'authenticated');
  update public.profiles set role = 'admin' where id = a;

  select id into s_mon from public.mass_slots where weekday = 1 and starts_at = '19:00';
  select id into s_sun from public.mass_slots where weekday = 7 and starts_at = '08:00';

  res := res || jsonb_build_array(jsonb_build_object('t', 'horario base: 6 misas de semana a las 19:00 y 5 dominicales',
    'ok', (select count(*) filter (where weekday < 7 and starts_at = '19:00') = 6
              and count(*) filter (where weekday = 7) = 5 from public.mass_slots)));

  -- Disponibilidad -----------------------------------------------------------------------
  perform set_config('request.jwt.claims', jsonb_build_object('sub', b, 'role', 'authenticated')::text, true);
  set local role authenticated;
  res := res || jsonb_build_array(jsonb_build_object('t', 'acólito marca su disponibilidad') ||
    public.zz_try(format($q$insert into public.acolyte_availability (acolyte_id, slot_id) values (%L, %L), (%L, %L)$q$, b, s_mon, b, s_sun)));
  res := res || jsonb_build_array(jsonb_build_object('t', 'acólito no marca la de otro') ||
    public.zz_try(format($q$insert into public.acolyte_availability (acolyte_id, slot_id) values (%L, %L)$q$, c, s_mon), '42501'));
  res := res || jsonb_build_array(jsonb_build_object('t', 'acólito no edita el horario base') ||
    public.zz_try($q$insert into public.mass_slots (weekday, starts_at, kind) values (3, '07:00', 'semana')$q$, '42501'));
  res := res || jsonb_build_array(jsonb_build_object('t', 'acólito no crea borradores') ||
    public.zz_try($q$select public.admin_create_draft_masses('[]')$q$, '42501'));
  reset role;

  perform set_config('request.jwt.claims', jsonb_build_object('sub', c, 'role', 'authenticated')::text, true);
  set local role authenticated;
  res := res || jsonb_build_array(jsonb_build_object('t', 'un acólito no ve la disponibilidad de otro',
    'ok', (select count(*) = 0 from public.acolyte_availability where acolyte_id = b)));
  reset role;

  perform set_config('request.jwt.claims', jsonb_build_object('sub', a, 'role', 'authenticated')::text, true);
  set local role authenticated;
  res := res || jsonb_build_array(jsonb_build_object('t', 'el admin ve la disponibilidad de todos',
    'ok', (select count(*) = 2 from public.acolyte_availability where acolyte_id = b)));
  res := res || jsonb_build_array(jsonb_build_object('t', 'el admin marca disponibilidad de un acólito') ||
    public.zz_try(format($q$insert into public.acolyte_availability (acolyte_id, slot_id) values (%L, %L)$q$, c, s_sun)));

  -- Borradores -----------------------------------------------------------------------------
  select public.admin_create_draft_masses(jsonb_build_array(
    jsonb_build_object('starts_at', '2099-01-05 19:00-05', 'kind', 'semana', 'title', 'Misa de semana',
                       'acolytes', jsonb_build_array(b)),
    jsonb_build_object('starts_at', '2099-01-11 08:00-05', 'kind', 'dominical', 'title', 'Domingo',
                       'acolytes', jsonb_build_array())
  )) into n;
  res := res || jsonb_build_array(jsonb_build_object('t', 'crea 2 borradores', 'ok', n = 2));
  select public.admin_create_draft_masses(jsonb_build_array(
    jsonb_build_object('starts_at', '2099-01-05 19:00-05', 'kind', 'semana', 'title', 'Otra vez')
  )) into n;
  res := res || jsonb_build_array(jsonb_build_object('t', 'no duplica una misa a la misma hora', 'ok', n = 0));
  reset role;

  res := res || jsonb_build_array(jsonb_build_object('t', 'un borrador no notifica a nadie',
    'ok', not exists (select 1 from public.notifications where recipient_id in (b, c))));

  perform set_config('request.jwt.claims', jsonb_build_object('sub', b, 'role', 'authenticated')::text, true);
  set local role authenticated;
  res := res || jsonb_build_array(jsonb_build_object('t', 'el acólito no ve los borradores ni sus asignaciones',
    'ok', (select count(*) = 0 from public.masses where starts_at >= w_from and starts_at < w_to)
      and (select count(*) = 0 from public.mass_assignments where acolyte_id = b)));
  res := res || jsonb_build_array(jsonb_build_object('t', 'borradores fuera de sus estadísticas',
    'ok', (select upcoming = 0 from public.my_attendance_stats())));
  reset role;

  -- Publicar -------------------------------------------------------------------------------
  perform set_config('request.jwt.claims', jsonb_build_object('sub', a, 'role', 'authenticated')::text, true);
  set local role authenticated;
  res := res || jsonb_build_array(jsonb_build_object('t', 'no publica si una misa no tiene acólitos') ||
    public.zz_try(format($q$select public.admin_publish_drafts(%L, %L)$q$, w_from, w_to), 'P0001'));
  reset role;
  res := res || jsonb_build_array(jsonb_build_object('t', 'tras el rechazo todo sigue en borrador',
    'ok', (select bool_and(is_draft) from public.masses where starts_at >= w_from and starts_at < w_to)));

  -- El admin completa el domingo con C (sigue siendo borrador: sin notificación).
  perform set_config('request.jwt.claims', jsonb_build_object('sub', a, 'role', 'authenticated')::text, true);
  set local role authenticated;
  perform public.admin_save_mass(m.id, m.starts_at, m.kind, m.title, null, null, array[c])
  from public.masses m where m.starts_at = '2099-01-11 08:00-05';
  reset role;
  res := res || jsonb_build_array(jsonb_build_object('t', 'editar un borrador no notifica',
    'ok', not exists (select 1 from public.notifications where recipient_id = c)));

  perform set_config('request.jwt.claims', jsonb_build_object('sub', a, 'role', 'authenticated')::text, true);
  set local role authenticated;
  select public.admin_publish_drafts(w_from, w_to) into n;
  reset role;
  res := res || jsonb_build_array(jsonb_build_object('t', 'publica las 2 misas', 'ok', n = 2));
  res := res || jsonb_build_array(jsonb_build_object('t', 'al publicar, B y C reciben "Nueva misa asignada" una vez',
    'ok', (select count(*) filter (where recipient_id = b) = 1 and count(*) filter (where recipient_id = c) = 1
                  and bool_and(type = 'assigned')
           from public.notifications where recipient_id in (b, c))));

  perform set_config('request.jwt.claims', jsonb_build_object('sub', b, 'role', 'authenticated')::text, true);
  set local role authenticated;
  res := res || jsonb_build_array(jsonb_build_object('t', 'publicadas: el acólito ya las ve',
    'ok', (select count(*) = 2 from public.masses where starts_at >= w_from and starts_at < w_to)));
  reset role;

  -- Asistencia: no en borradores -------------------------------------------------------------
  perform set_config('request.jwt.claims', jsonb_build_object('sub', a, 'role', 'authenticated')::text, true);
  set local role authenticated;
  perform public.admin_create_draft_masses(jsonb_build_array(
    jsonb_build_object('starts_at', now() - interval '1 minute', 'kind', 'semana', 'title', 'Hoy borrador',
                       'acolytes', jsonb_build_array(b))));
  reset role;
  res := res || jsonb_build_array(jsonb_build_object('t', 'en un borrador de hoy no se registra asistencia',
    'ok', not public.attendance_window_open((select id from public.masses where title = 'Hoy borrador'))));

  -- Descartar ----------------------------------------------------------------------------------
  perform set_config('request.jwt.claims', jsonb_build_object('sub', a, 'role', 'authenticated')::text, true);
  set local role authenticated;
  select public.admin_discard_drafts(now() - interval '1 day', now() + interval '1 day') into n;
  reset role;
  res := res || jsonb_build_array(jsonb_build_object('t', 'descartar borra solo el borrador y no avisa "cancelada"',
    'ok', n = 1 and not exists (select 1 from public.masses where title = 'Hoy borrador')
          and not exists (select 1 from public.notifications where type = 'mass_cancelled' and recipient_id = b)));

  -- Ninguna función del esquema public es ejecutable por anon (ni vía PUBLIC).
  res := res || jsonb_build_array(jsonb_build_object('t', 'anon no ejecuta ninguna función de public',
    'got', (select string_agg(p.proname, ',') from pg_proc p join pg_namespace n on n.oid = p.pronamespace
            where n.nspname = 'public' and p.proname <> 'zz_try'
              and has_function_privilege('anon', p.oid, 'execute')),
    'ok', not exists (select 1 from pg_proc p join pg_namespace n on n.oid = p.pronamespace
            where n.nspname = 'public' and p.proname <> 'zz_try'
              and has_function_privilege('anon', p.oid, 'execute'))));

  raise exception E'INFORME\nfallos: %\n%', jsonb_path_query_array(res, '$[*] ? (@.ok == false)'), jsonb_pretty(res);
end $do$;
