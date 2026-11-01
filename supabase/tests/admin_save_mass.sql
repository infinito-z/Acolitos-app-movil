-- Prueba de admin_save_mass y de las notificaciones asociadas.
-- Termina SIEMPRE con una excepción que revierte todo; el informe va en el mensaje.
-- Éxito = "fallos" vacío.

do $do$
declare
  a uuid := gen_random_uuid(); b uuid := gen_random_uuid(); c uuid := gen_random_uuid();
  d uuid := gen_random_uuid(); e uuid := gen_random_uuid();
  m uuid; prev uuid[]; res jsonb := '[]'::jsonb;
begin
  execute $f$
    create function public.zz_try(p_sql text, p_state text default null)
    returns jsonb language plpgsql as $fn$
    begin
      execute p_sql;
      return jsonb_build_object('ok', p_state is null, 'got', 'success');
    exception when others then
      return jsonb_build_object('ok', p_state is not null and sqlstate = p_state, 'got', sqlstate);
    end $fn$
  $f$;
  grant execute on function public.zz_try(text, text) to authenticated;

  insert into auth.users (id, email, raw_user_meta_data, aud, role) values
    (a, 'a@t.local', '{"first_names":"Admin","last_names":"T"}', 'authenticated', 'authenticated'),
    (b, 'b@t.local', '{"first_names":"Beto","last_names":"T"}', 'authenticated', 'authenticated'),
    (c, 'c@t.local', '{"first_names":"Cesar","last_names":"T"}', 'authenticated', 'authenticated'),
    (d, 'd@t.local', '{"first_names":"Dani","last_names":"T"}', 'authenticated', 'authenticated'),
    (e, 'e@t.local', '{"first_names":"Eli","last_names":"T"}', 'authenticated', 'authenticated');
  update public.profiles set role = 'admin' where id = a;
  update public.profiles set is_active = false where id = d;

  -- Un acólito no puede usar la función.
  perform set_config('request.jwt.claims', jsonb_build_object('sub', b, 'role', 'authenticated')::text, true);
  set local role authenticated;
  res := res || jsonb_build_array(jsonb_build_object('t', 'acólito no ejecuta admin_save_mass') ||
    public.zz_try(format($q$select public.admin_save_mass(null, now(), 'dominical', 'x', null, null, array[%L]::uuid[])$q$, b), '42501'));
  reset role;

  -- Crear con B, C y D (inactivo).
  perform set_config('request.jwt.claims', jsonb_build_object('sub', a, 'role', 'authenticated')::text, true);
  set local role authenticated;
  select public.admin_save_mass(null, now() + interval '1 day', 'vigilia', 'Vigilia', '  ', ' Llegar temprano ', array[b, c, d]) into m;
  reset role;

  res := res || jsonb_build_array(jsonb_build_object('t', 'lugar por defecto y notas recortadas',
    'ok', (select location = 'Templo parroquial' and notes = 'Llegar temprano' from public.masses where id = m)));
  res := res || jsonb_build_array(jsonb_build_object('t', 'asigna a B y C, ignora al inactivo D',
    'ok', (select array_agg(acolyte_id order by acolyte_id) = (select array_agg(x order by x) from unnest(array[b, c]) x) from public.mass_assignments where mass_id = m)));
  res := res || jsonb_build_array(jsonb_build_object('t', 'al crear: 2 assigned y 0 mass_updated',
    'ok', (select count(*) filter (where type = 'assigned') = 2 and count(*) filter (where type = 'mass_updated') = 0 from public.notifications where mass_id = m)));

  -- C registró asistencia; B y C llevan asignados "desde antes" (otra transacción en la vida real).
  insert into public.attendance (mass_id, acolyte_id, status) values (m, c, 'asistio');
  update public.mass_assignments set created_at = now() - interval '1 hour' where mass_id = m;
  select array_agg(id) into prev from public.notifications;

  -- Editar: quita a C, agrega a E, cambia título y lugar.
  perform set_config('request.jwt.claims', jsonb_build_object('sub', a, 'role', 'authenticated')::text, true);
  set local role authenticated;
  perform public.admin_save_mass(m, now() + interval '1 day', 'vigilia', 'Vigilia (editada)', 'Capilla', null, array[b, e]);
  reset role;

  res := res || jsonb_build_array(jsonb_build_object('t', 'asignados ahora B y E',
    'ok', (select array_agg(acolyte_id order by acolyte_id) = (select array_agg(x order by x) from unnest(array[b, e]) x) from public.mass_assignments where mass_id = m)));
  res := res || jsonb_build_array(jsonb_build_object('t', 'quitar a C borra su asistencia (cascade)',
    'ok', not exists (select 1 from public.attendance where mass_id = m and acolyte_id = c)));
  res := res || jsonb_build_array(jsonb_build_object('t', 'B (ya asignado) recibe mass_updated',
    'ok', exists (select 1 from public.notifications where recipient_id = b and type = 'mass_updated' and id <> all (prev))));
  res := res || jsonb_build_array(jsonb_build_object('t', 'C (quitado) no recibe nada nuevo',
    'ok', not exists (select 1 from public.notifications where recipient_id = c and id <> all (prev))));
  res := res || jsonb_build_array(jsonb_build_object('t', 'E (nuevo) recibe solo assigned',
    'ok', (select count(*) filter (where type = 'assigned') = 1 and count(*) filter (where type = 'mass_updated') = 0 from public.notifications where recipient_id = e)));
  res := res || jsonb_build_array(jsonb_build_object('t', 'lugar y notas actualizados',
    'ok', (select location = 'Capilla' and notes is null from public.masses where id = m)));

  perform set_config('request.jwt.claims', jsonb_build_object('sub', a, 'role', 'authenticated')::text, true);
  set local role authenticated;
  res := res || jsonb_build_array(jsonb_build_object('t', 'editar misa inexistente -> P0002') ||
    public.zz_try($q$select public.admin_save_mass(gen_random_uuid(), now(), 'dominical', 'x', null, null, '{}')$q$, 'P0002'));
  res := res || jsonb_build_array(jsonb_build_object('t', 'título vacío -> check violation') ||
    public.zz_try($q$select public.admin_save_mass(null, now(), 'dominical', '  ', null, null, '{}')$q$, '23514'));
  reset role;

  raise exception E'INFORME\nfallos: %\n%', jsonb_path_query_array(res, '$[*] ? (@.ok == false)'), jsonb_pretty(res);
end $do$;
