-- Prueba de matriz RLS. Crea usuarios temporales y termina SIEMPRE con una excepción
-- que revierte todo; el mensaje de la excepción contiene el informe en JSON.
-- Ejecutar con: supabase db query -f supabase/tests/rls_matrix.sql   (o execute_sql en el MCP)
-- Éxito = lista "fallos" vacía.

do $do$
declare
  a uuid := gen_random_uuid();  -- admin
  b uuid := gen_random_uuid();  -- acólito asignado a M1..M4
  c uuid := gen_random_uuid();  -- acólito asignado solo a M1
  d uuid := gen_random_uuid();  -- intenta autoasignarse admin vía metadata
  m1 uuid; m2 uuid; m3 uuid; m4 uuid; id1 uuid; id2 uuid;
  res jsonb := '[]'::jsonb;
  v int;
begin
  execute $f$
    create function public.zz_try(p_sql text, p_state text default null, p_rows int default null)
    returns jsonb language plpgsql as $fn$
    declare n bigint;
    begin
      execute p_sql;
      get diagnostics n = row_count;
      return jsonb_build_object('ok',
        case when p_state is not null then false
             when p_rows is not null then n = p_rows
             else true end, 'got', 'success', 'rows', n);
    exception when others then
      return jsonb_build_object('ok', p_state is not null and sqlstate = p_state,
                                'got', sqlstate, 'msg', left(sqlerrm, 90));
    end $fn$
  $f$;
  grant execute on function public.zz_try(text, text, int) to authenticated, anon;

  insert into auth.users (id, email, raw_user_meta_data, aud, role) values
    (a, 'a@test.local', '{"first_names":"Admin","last_names":"Prueba"}', 'authenticated', 'authenticated'),
    (b, 'b@test.local', '{"first_names":"Beto","last_names":"Prueba"}', 'authenticated', 'authenticated'),
    (c, 'c@test.local', '{"first_names":"Cesar","last_names":"Prueba"}', 'authenticated', 'authenticated'),
    (d, 'd@test.local', '{"first_names":"Hack","last_names":"Er","role":"admin"}', 'authenticated', 'authenticated');
  update public.profiles set role = 'admin' where id = a;  -- bootstrap (contexto de servidor)

  res := res || jsonb_build_array(jsonb_build_object('t', 'metadata role=admin se ignora',
    'ok', (select role = 'acolito' from public.profiles where id = d)));
  res := res || jsonb_build_array(jsonb_build_object('t', 'perfiles creados por trigger',
    'ok', (select count(*) = 4 from public.profiles where id in (a, b, c, d))));

  insert into public.masses (starts_at, kind, title) values (now(), 'dominical', 'M1 hoy') returning id into m1;
  insert into public.masses (starts_at, kind, title) values (now() + interval '10 days', 'dominical', 'M2 futura') returning id into m2;
  insert into public.masses (starts_at, kind, title) values (now() - interval '10 days', 'dominical', 'M3 pasada') returning id into m3;
  insert into public.masses (starts_at, kind, title) values (now(), 'semana', 'M4 solo B') returning id into m4;
  insert into public.mass_assignments (mass_id, acolyte_id) values (m1, b), (m1, c), (m2, b), (m3, b), (m4, b);
  -- notify_mass_changed solo avisa a quienes ya estaban asignados antes de la transacción.
  update public.mass_assignments set created_at = now() - interval '1 hour';

  -- ===== Acólito B =====
  perform set_config('request.jwt.claims', jsonb_build_object('sub', b, 'role', 'authenticated')::text, true);
  set local role authenticated;
  res := res || jsonb_build_array(jsonb_build_object('t', 'B actualiza su avatar') ||
    public.zz_try(format('update public.profiles set avatar_path=%L where id=%L', 'x/a.jpg', b), null, 1));
  res := res || jsonb_build_array(jsonb_build_object('t', 'B no puede hacerse admin') ||
    public.zz_try(format('update public.profiles set role=%L where id=%L', 'admin', b), '42501'));
  res := res || jsonb_build_array(jsonb_build_object('t', 'B no puede cambiar su nombre') ||
    public.zz_try(format('update public.profiles set first_names=%L where id=%L', 'Otro', b), '42501'));
  res := res || jsonb_build_array(jsonb_build_object('t', 'B no ve datos privados de C') ||
    public.zz_try(format('select 1 from public.profile_private where id=%L', c), null, 0));
  res := res || jsonb_build_array(jsonb_build_object('t', 'B ve sus datos privados') ||
    public.zz_try(format('select 1 from public.profile_private where id=%L', b), null, 1));
  res := res || jsonb_build_array(jsonb_build_object('t', 'B no puede cambiar su fecha de nacimiento') ||
    public.zz_try(format('update public.profile_private set birth_date=%L where id=%L', '2000-01-01', b), '42501'));
  res := res || jsonb_build_array(jsonb_build_object('t', 'B no crea misas') ||
    public.zz_try($$insert into public.masses (starts_at, kind, title) values (now(), 'dominical', 'x')$$, '42501'));
  res := res || jsonb_build_array(jsonb_build_object('t', 'B no crea avisos') ||
    public.zz_try($$insert into public.announcements (title, body) values ('x', 'y')$$, '42501'));
  res := res || jsonb_build_array(jsonb_build_object('t', 'B no borra misas (0 filas)') ||
    public.zz_try(format('delete from public.masses where id=%L', m1), null, 0));
  res := res || jsonb_build_array(jsonb_build_object('t', 'B registra asistencia en M1 (hoy)') ||
    public.zz_try(format('insert into public.attendance (mass_id, acolyte_id, status) values (%L,%L,%L)', m1, b, 'asistio'), null, 1));
  res := res || jsonb_build_array(jsonb_build_object('t', 'B duplicado -> unique violation') ||
    public.zz_try(format('insert into public.attendance (mass_id, acolyte_id, status) values (%L,%L,%L)', m1, b, 'asistio'), '23505'));
  res := res || jsonb_build_array(jsonb_build_object('t', 'B no registra a nombre de C') ||
    public.zz_try(format('insert into public.attendance (mass_id, acolyte_id, status) values (%L,%L,%L)', m1, c, 'asistio'), '42501'));
  res := res || jsonb_build_array(jsonb_build_object('t', 'B no registra misa futura') ||
    public.zz_try(format('insert into public.attendance (mass_id, acolyte_id, status) values (%L,%L,%L)', m2, b, 'asistio'), '42501'));
  res := res || jsonb_build_array(jsonb_build_object('t', 'B no registra fuera de ventana (10 dias)') ||
    public.zz_try(format('insert into public.attendance (mass_id, acolyte_id, status) values (%L,%L,%L)', m3, b, 'asistio'), '42501'));
  res := res || jsonb_build_array(jsonb_build_object('t', 'B cambia su registro (deshacer/editar)') ||
    public.zz_try(format('update public.attendance set status=%L where mass_id=%L and acolyte_id=%L', 'no_asistio', m1, b), null, 1));
  res := res || jsonb_build_array(jsonb_build_object('t', 'B crea evento personal') ||
    public.zz_try($$insert into public.personal_events (title, starts_at) values ('Examen', now())$$, null, 1));
  res := res || jsonb_build_array(jsonb_build_object('t', 'B no crea evento a nombre de C') ||
    public.zz_try(format('insert into public.personal_events (owner_id, title, starts_at) values (%L, %L, now())', c, 'x'), '42501'));
  res := res || jsonb_build_array(jsonb_build_object('t', 'B sube su foto a su carpeta') ||
    public.zz_try(format('insert into storage.objects (bucket_id, name) values (%L, %L)', 'avatars', b::text || '/avatar.jpg'), null, 1));
  res := res || jsonb_build_array(jsonb_build_object('t', 'B no sube foto en carpeta de C') ||
    public.zz_try(format('insert into storage.objects (bucket_id, name) values (%L, %L)', 'avatars', c::text || '/avatar.jpg'), '42501'));
  res := res || jsonb_build_array(jsonb_build_object('t', 'B no sube a la raiz del bucket') ||
    public.zz_try(format('insert into storage.objects (bucket_id, name) values (%L, %L)', 'avatars', 'avatar.jpg'), '42501'));
  res := res || jsonb_build_array(jsonb_build_object('t', 'B no ejecuta mass_roster') ||
    public.zz_try(format('select * from public.mass_roster(%L)', m1), '42501'));
  res := res || jsonb_build_array(jsonb_build_object('t', 'B no fija avisos') ||
    public.zz_try(format('select public.set_announcement_pin(%L, true)', gen_random_uuid()), '42501'));
  res := res || jsonb_build_array(jsonb_build_object('t', 'B no ejecuta admin_dashboard') ||
    public.zz_try('select * from public.admin_dashboard()', '42501'));
  res := res || jsonb_build_array(jsonb_build_object('t', 'B no ve participacion del grupo') ||
    public.zz_try('select * from public.monthly_participation(null, 3)', '42501'));
  res := res || jsonb_build_array(jsonb_build_object('t', 'B marca notificacion como leida') ||
    public.zz_try(format('update public.notifications set read_at=now() where recipient_id=%L', b)));
  res := res || jsonb_build_array(jsonb_build_object('t', 'B no edita titulo de notificacion') ||
    public.zz_try(format('update public.notifications set title=%L where recipient_id=%L', 'x', b), '42501'));
  res := res || jsonb_build_array(jsonb_build_object('t', 'B no inserta notificaciones') ||
    public.zz_try(format('insert into public.notifications (recipient_id, type, title) values (%L, %L, %L)', b, 'assigned', 'x'), '42501'));
  select attended into v from public.my_attendance_stats();
  res := res || jsonb_build_array(jsonb_build_object('t', 'stats B: 0 asistio tras cambiar a no_asistio', 'ok', v = 0));
  reset role;

  -- ===== Acólito C =====
  perform set_config('request.jwt.claims', jsonb_build_object('sub', c, 'role', 'authenticated')::text, true);
  set local role authenticated;
  res := res || jsonb_build_array(jsonb_build_object('t', 'C no registra en misa no asignada (FK)') ||
    public.zz_try(format('insert into public.attendance (mass_id, acolyte_id, status) values (%L,%L,%L)', m4, c, 'asistio'), '23503'));
  res := res || jsonb_build_array(jsonb_build_object('t', 'C no ve eventos personales de B') ||
    public.zz_try('select 1 from public.personal_events', null, 0));
  res := res || jsonb_build_array(jsonb_build_object('t', 'C no ve asistencias de B') ||
    public.zz_try('select 1 from public.attendance', null, 0));
  reset role;

  -- ===== Administrador A =====
  perform set_config('request.jwt.claims', jsonb_build_object('sub', a, 'role', 'authenticated')::text, true);
  set local role authenticated;
  res := res || jsonb_build_array(jsonb_build_object('t', 'A ve asistencias de otros') ||
    public.zz_try(format('select 1 from public.attendance where acolyte_id in (%L, %L)', b, c), null, 1));
  res := res || jsonb_build_array(jsonb_build_object('t', 'A NO ve eventos personales de B') ||
    public.zz_try('select 1 from public.personal_events', null, 0));
  res := res || jsonb_build_array(jsonb_build_object('t', 'A no puede quitarse su rol') ||
    public.zz_try(format('update public.profiles set role=%L where id=%L', 'acolito', a), '42501'));
  res := res || jsonb_build_array(jsonb_build_object('t', 'A no puede desactivarse') ||
    public.zz_try(format('update public.profiles set is_active=false where id=%L', a), '42501'));
  res := res || jsonb_build_array(jsonb_build_object('t', 'A cambia categoria de C') ||
    public.zz_try(format('update public.profiles set category=%L where id=%L', 'mayores', c), null, 1));
  res := res || jsonb_build_array(jsonb_build_object('t', 'A corrige asistencia fuera de ventana') ||
    public.zz_try(format('insert into public.attendance (mass_id, acolyte_id, status) values (%L,%L,%L)', m3, b, 'no_asistio'), null, 1));
  res := res || jsonb_build_array(jsonb_build_object('t', 'A mass_roster M1 devuelve 2 asignados') ||
    public.zz_try(format('select * from public.mass_roster(%L)', m1), null, 2));
  res := res || jsonb_build_array(jsonb_build_object('t', 'A admin_dashboard') ||
    public.zz_try('select * from public.admin_dashboard()', null, 1));
  res := res || jsonb_build_array(jsonb_build_object('t', 'A participacion del grupo') ||
    public.zz_try('select * from public.monthly_participation(null, 3)', null, 3));

  insert into public.announcements (title, body) values ('Aviso 1', 'x') returning id into id1;
  insert into public.announcements (title, body) values ('Aviso 2', 'y') returning id into id2;
  perform public.set_announcement_pin(id1, true);
  perform public.set_announcement_pin(id2, true);
  res := res || jsonb_build_array(jsonb_build_object('t', 'un solo aviso fijado (el ultimo)',
    'ok', (select count(*) = 1 and bool_and(id = id2) from public.announcements where is_pinned)));

  update public.masses set title = 'M2 futura (editada)' where id = m2;
  reset role;

  -- Efectos de triggers (se leen como postgres)
  res := res || jsonb_build_array(jsonb_build_object('t', 'notifica a B al editar M2 asignada',
    'ok', exists (select 1 from public.notifications where recipient_id = b and type = 'mass_updated' and mass_id = m2)));
  res := res || jsonb_build_array(jsonb_build_object('t', 'aviso nuevo notifica a todos los activos',
    'ok', (select count(*) = (select count(*) from public.profiles where is_active)
                from public.notifications where announcement_id = id1)));

  delete from public.masses where id = m1;
  res := res || jsonb_build_array(jsonb_build_object('t', 'borrar misa borra su asistencia (cascade)',
    'ok', not exists (select 1 from public.attendance where mass_id = m1)));
  res := res || jsonb_build_array(jsonb_build_object('t', 'borrar misa notifica cancelacion',
    'ok', (select count(*) = 2 from public.notifications where type = 'mass_cancelled' and recipient_id in (b, c))));

  -- ===== anon =====
  perform set_config('request.jwt.claims', jsonb_build_object('role', 'anon')::text, true);
  set local role anon;
  res := res || jsonb_build_array(jsonb_build_object('t', 'anon no lee misas') ||
    public.zz_try('select 1 from public.masses', '42501'));
  res := res || jsonb_build_array(jsonb_build_object('t', 'anon no lee perfiles') ||
    public.zz_try('select 1 from public.profiles', '42501'));
  res := res || jsonb_build_array(jsonb_build_object('t', 'anon no ejecuta is_admin') ||
    public.zz_try('select public.is_admin()', '42501'));
  reset role;

  raise exception E'INFORME RLS\ntotal: %\nfallos: %\n%',
    jsonb_array_length(res),
    jsonb_path_query_array(res, '$[*] ? (@.ok == false)'),
    jsonb_pretty(res);
end $do$;
