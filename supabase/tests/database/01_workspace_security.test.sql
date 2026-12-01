begin;
select plan(11);

create function pg_temp.act_as(p_user uuid) returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claims', json_build_object('sub', p_user, 'role', 'authenticated')::text, true);
  set local role authenticated;
end $$;

-- A owns the workspace, B is admin, D is member, C is invited as guest, E is an outsider
insert into auth.users (id, email, raw_user_meta_data, aud, role) values
  ('00000000-0000-0000-0000-00000000000a', 'a@test.local', '{"full_name":"A"}', 'authenticated', 'authenticated'),
  ('00000000-0000-0000-0000-00000000000b', 'b@test.local', '{"full_name":"B"}', 'authenticated', 'authenticated'),
  ('00000000-0000-0000-0000-00000000000c', 'c@test.local', '{"full_name":"C"}', 'authenticated', 'authenticated'),
  ('00000000-0000-0000-0000-00000000000d', 'd@test.local', '{"full_name":"D"}', 'authenticated', 'authenticated'),
  ('00000000-0000-0000-0000-00000000000e', 'e@test.local', '{"full_name":"E"}', 'authenticated', 'authenticated');

insert into public.workspaces (id, owner_id, name)
values ('10000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-00000000000a', 'WS');
insert into public.workspace_members (workspace_id, id, role, joined_at) values
  ('10000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-00000000000b', 'admin', now()),
  ('10000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-00000000000d', 'member', now());
insert into public.workspace_invitations (workspace_id, email, role, status, token, expires_at, invited_by_id)
values ('10000000-0000-0000-0000-000000000001', 'c@test.local', 'guest', 'pending', 'tok-c', now() + interval '7 days', '00000000-0000-0000-0000-00000000000a');
insert into public.projects (id, workspace_id, name, created_by)
values ('20000000-0000-0000-0000-000000000001', '10000000-0000-0000-0000-000000000001', 'P', '00000000-0000-0000-0000-00000000000a');
insert into public.task_lists (id, project_id, name, created_by)
values ('30000000-0000-0000-0000-000000000001', '20000000-0000-0000-0000-000000000001', 'L', '00000000-0000-0000-0000-00000000000a');
insert into public.tasks (id, project_id, list_id, title, created_by)
values ('40000000-0000-0000-0000-000000000001', '20000000-0000-0000-0000-000000000001', '30000000-0000-0000-0000-000000000001', 'T', '00000000-0000-0000-0000-00000000000a');

-- an invitation for a guest cannot be used to join with a higher role
select pg_temp.act_as('00000000-0000-0000-0000-00000000000c');
select throws_ok(
  $$insert into public.workspace_members (workspace_id, id, role, joined_at)
    values ('10000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-00000000000c', 'admin', now())$$,
  '42501', null, 'invited guest cannot join as admin');

-- an admin cannot take over the workspace
select pg_temp.act_as('00000000-0000-0000-0000-00000000000b');
select throws_ok(
  $$update public.workspaces set owner_id = '00000000-0000-0000-0000-00000000000b'
    where id = '10000000-0000-0000-0000-000000000001'$$,
  '42501', null, 'admin cannot change workspaces.owner_id');

-- an admin cannot add somebody as owner
select throws_ok(
  $$insert into public.workspace_members (workspace_id, id, role, joined_at)
    values ('10000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-00000000000c', 'owner', now())$$,
  '42501', null, 'nobody can be added as owner through the API');

-- a member cannot promote themselves to owner
select pg_temp.act_as('00000000-0000-0000-0000-00000000000d');
select lives_ok(
  $$update public.workspace_members set role = 'owner'
    where id = '00000000-0000-0000-0000-00000000000d'$$,
  'self-promotion attempt does not raise');
reset role;
select is(
  (select role::text from public.workspace_members where id = '00000000-0000-0000-0000-00000000000d'),
  'member', 'the member is still a member');

-- a user cannot rewrite their own profile email (used to match invitations)
select pg_temp.act_as('00000000-0000-0000-0000-00000000000e');
select throws_ok(
  $$update public.profiles set email = 'c@test.local' where id = '00000000-0000-0000-0000-00000000000e'$$,
  '42501', null, 'profiles.email cannot be written through the API');

-- the activity log cannot be forged
select pg_temp.act_as('00000000-0000-0000-0000-00000000000d');
select throws_ok(
  $$insert into public.task_events (task_id, user_id, type, metadata)
    values ('40000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-00000000000d', 'status_changed', '{"from":"todo","to":"done"}')$$,
  '42501', null, 'task_events cannot be inserted by clients');

-- notifications cannot point outside the app
select throws_ok(
  $$select public.create_notification(
      '00000000-0000-0000-0000-00000000000a',
      (select e.enumlabel from pg_enum e join pg_type t on t.oid = e.enumtypid
        where t.typname = 'notification_type' order by e.enumsortorder limit 1)::public.notification_type,
      '{}'::jsonb, 'https://evil.example/login')$$,
  '23514', null, 'notification links must be internal paths');

-- an outsider sees nothing of the workspace
select pg_temp.act_as('00000000-0000-0000-0000-00000000000e');
select is((select count(*) from public.workspaces where id = '10000000-0000-0000-0000-000000000001'), 0::bigint, 'outsider cannot see the workspace');
select is((select count(*) from public.tasks where project_id = '20000000-0000-0000-0000-000000000001'), 0::bigint, 'outsider cannot see its tasks');

-- anonymous visitors cannot execute any function in the public schema
reset role;
select is(
  (select count(*) from pg_proc p join pg_namespace n on n.oid = p.pronamespace
    where n.nspname = 'public' and p.prokind = 'f' and has_function_privilege('anon', p.oid, 'EXECUTE')),
  0::bigint, 'anon has no EXECUTE on public functions');

select * from finish();
rollback;
