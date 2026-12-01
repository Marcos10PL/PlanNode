begin;
select plan(8);

create function pg_temp.act_as(p_user uuid) returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claims', json_build_object('sub', p_user, 'role', 'authenticated')::text, true);
  set local role authenticated;
end $$;

-- A owns the workspace, D is a member, G a guest; C, X and E are outside it
insert into auth.users (id, email, raw_user_meta_data, aud, role) values
  ('00000000-0000-0000-0000-00000000000a', 'a@test.local', '{"full_name":"A"}', 'authenticated', 'authenticated'),
  ('00000000-0000-0000-0000-00000000000c', 'c@test.local', '{"full_name":"C"}', 'authenticated', 'authenticated'),
  ('00000000-0000-0000-0000-00000000000d', 'd@test.local', '{"full_name":"D"}', 'authenticated', 'authenticated'),
  ('00000000-0000-0000-0000-00000000000e', 'e@test.local', '{"full_name":"E"}', 'authenticated', 'authenticated'),
  ('00000000-0000-0000-0000-000000000010', 'g@test.local', '{"full_name":"G"}', 'authenticated', 'authenticated'),
  ('00000000-0000-0000-0000-000000000011', 'x@test.local', '{"full_name":"X"}', 'authenticated', 'authenticated');
insert into public.workspaces (id, owner_id, name)
values ('10000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-00000000000a', 'WS');
insert into public.workspace_members (workspace_id, id, role, joined_at) values
  ('10000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-00000000000d', 'member', now()),
  ('10000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000010', 'guest', now());
-- C has a valid invitation, X has an expired one
insert into public.workspace_invitations (workspace_id, email, role, status, token, expires_at) values
  ('10000000-0000-0000-0000-000000000001', 'c@test.local', 'guest', 'pending', 'tok-c', now() + interval '7 days'),
  ('10000000-0000-0000-0000-000000000001', 'x@test.local', 'guest', 'pending', 'tok-x', now() - interval '1 day');
insert into public.projects (id, workspace_id, name, is_private, created_by) values
  ('20000000-0000-0000-0000-000000000001', '10000000-0000-0000-0000-000000000001', 'P', false, '00000000-0000-0000-0000-00000000000a'),
  ('20000000-0000-0000-0000-000000000009', '10000000-0000-0000-0000-000000000001', 'Hidden', true, '00000000-0000-0000-0000-00000000000a');
insert into public.task_lists (id, project_id, name, created_by)
values ('30000000-0000-0000-0000-000000000001', '20000000-0000-0000-0000-000000000001', 'L', '00000000-0000-0000-0000-00000000000a');
insert into public.tasks (id, project_id, list_id, title, status, created_by)
values ('40000000-0000-0000-0000-000000000001', '20000000-0000-0000-0000-000000000001', '30000000-0000-0000-0000-000000000001', 'T', 'todo', '00000000-0000-0000-0000-00000000000a');

-- invitations
select pg_temp.act_as('00000000-0000-0000-0000-00000000000c');
select lives_ok(
  $$insert into public.workspace_members (workspace_id, id, role, joined_at)
    values ('10000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-00000000000c', 'guest', now())$$,
  'the invited person can join with the invited role');

select pg_temp.act_as('00000000-0000-0000-0000-000000000011');
select throws_ok(
  $$insert into public.workspace_members (workspace_id, id, role, joined_at)
    values ('10000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000011', 'guest', now())$$,
  '42501', null, 'an expired invitation cannot be used');

select pg_temp.act_as('00000000-0000-0000-0000-00000000000e');
select throws_ok(
  $$insert into public.workspace_members (workspace_id, id, role, joined_at)
    values ('10000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-00000000000e', 'guest', now())$$,
  '42501', null, 'an invitation meant for another account cannot be used');

-- tasks: a guest cannot change them, a member can
select pg_temp.act_as('00000000-0000-0000-0000-000000000010');
update public.tasks set status = 'done' where id = '40000000-0000-0000-0000-000000000001';
reset role;
select is((select status::text from public.tasks where id = '40000000-0000-0000-0000-000000000001'),
  'todo', 'a guest cannot change a task');

select pg_temp.act_as('00000000-0000-0000-0000-00000000000d');
update public.tasks set status = 'done' where id = '40000000-0000-0000-0000-000000000001';
select is((select count(*) from public.projects where id = '20000000-0000-0000-0000-000000000009'),
  0::bigint, 'a private project is hidden from members who were not added to it');

-- a task can only be assigned to somebody who has access to the project
select throws_ok(
  $$update public.tasks set assignee_id = '00000000-0000-0000-0000-00000000000e'
    where id = '40000000-0000-0000-0000-000000000001'$$,
  '42501', null, 'a task cannot be assigned to someone without access to the project');
select lives_ok(
  $$update public.tasks set assignee_id = '00000000-0000-0000-0000-00000000000d'
    where id = '40000000-0000-0000-0000-000000000001'$$,
  'a task can be assigned to a project member');
reset role;
select is((select status::text from public.tasks where id = '40000000-0000-0000-0000-000000000001'),
  'done', 'a member can change a task');

select * from finish();
rollback;
