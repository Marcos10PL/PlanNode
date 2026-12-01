begin;
select plan(9);

create function pg_temp.act_as(p_user uuid) returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claims', json_build_object('sub', p_user, 'role', 'authenticated')::text, true);
  set local role authenticated;
end $$;

-- A owns WS1 (hidden private project + member D), F owns WS2 (tasks, invitations), G owns nothing yet
insert into auth.users (id, email, raw_user_meta_data, aud, role) values
  ('00000000-0000-0000-0000-00000000000a', 'a@test.local', '{"full_name":"A"}', 'authenticated', 'authenticated'),
  ('00000000-0000-0000-0000-00000000000d', 'd@test.local', '{"full_name":"D"}', 'authenticated', 'authenticated'),
  ('00000000-0000-0000-0000-00000000000f', 'f@test.local', '{"full_name":"F"}', 'authenticated', 'authenticated'),
  ('00000000-0000-0000-0000-000000000017', 'g@test.local', '{"full_name":"G"}', 'authenticated', 'authenticated');

insert into public.workspaces (id, owner_id, name) values
  ('10000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-00000000000a', 'WS1'),
  ('10000000-0000-0000-0000-000000000002', '00000000-0000-0000-0000-00000000000f', 'WS2');
insert into public.workspace_members (workspace_id, id, role, joined_at)
values ('10000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-00000000000d', 'member', now());
insert into public.projects (id, workspace_id, name, is_private, created_by) values
  ('20000000-0000-0000-0000-000000000009', '10000000-0000-0000-0000-000000000001', 'Hidden', true, '00000000-0000-0000-0000-00000000000a'),
  ('20000000-0000-0000-0000-000000000002', '10000000-0000-0000-0000-000000000002', 'P2', false, '00000000-0000-0000-0000-00000000000f');
insert into public.task_lists (id, project_id, name, created_by)
values ('30000000-0000-0000-0000-000000000002', '20000000-0000-0000-0000-000000000002', 'L2', '00000000-0000-0000-0000-00000000000f');

-- tiny limits so the tests stay short
insert into public.app_config (key, value) values
  ('max_projects_per_workspace', '2'),
  ('max_tasks_per_project', '3'),
  ('max_pending_invitations_per_workspace', '2'),
  ('max_workspaces_per_user', '1')
on conflict (key) do update set value = excluded.value;

-- projects: the hidden private project already uses one of the two slots
select pg_temp.act_as('00000000-0000-0000-0000-00000000000d');
select lives_ok(
  $$select public.create_project_with_default_list('10000000-0000-0000-0000-000000000001', 'P1', '', false, 'rocket', 'blue', 0, 'List')$$,
  'second project is allowed (limit counts projects the member cannot see)');
select throws_ok(
  $$select public.create_project_with_default_list('10000000-0000-0000-0000-000000000001', 'P3', '', false, 'rocket', 'blue', 1, 'List')$$,
  'P0001', 'project_limit_reached', 'third project is blocked');

reset role;
update public.projects set deleted_at = now() where name = 'P1';
select pg_temp.act_as('00000000-0000-0000-0000-00000000000d');
select throws_ok(
  $$select public.create_project_with_default_list('10000000-0000-0000-0000-000000000001', 'P3', '', false, 'rocket', 'blue', 1, 'List')$$,
  'P0001', 'project_limit_reached', 'a trashed project still uses its slot');
reset role;

-- tasks: subtasks count too
select lives_ok($$
  insert into public.tasks (id, project_id, list_id, title, created_by)
  values ('40000000-0000-0000-0000-000000000001', '20000000-0000-0000-0000-000000000002', '30000000-0000-0000-0000-000000000002', 'T1', '00000000-0000-0000-0000-00000000000f');
  insert into public.tasks (project_id, list_id, title, created_by)
  values ('20000000-0000-0000-0000-000000000002', '30000000-0000-0000-0000-000000000002', 'T2', '00000000-0000-0000-0000-00000000000f');
  insert into public.tasks (project_id, list_id, parent_task_id, title, created_by)
  values ('20000000-0000-0000-0000-000000000002', '30000000-0000-0000-0000-000000000002', '40000000-0000-0000-0000-000000000001', 'sub', '00000000-0000-0000-0000-00000000000f')$$,
  'two tasks and a subtask fit in a limit of three');
select throws_ok(
  $$insert into public.tasks (project_id, list_id, parent_task_id, title, created_by)
    values ('20000000-0000-0000-0000-000000000002', '30000000-0000-0000-0000-000000000002', '40000000-0000-0000-0000-000000000001', 'sub 2', '00000000-0000-0000-0000-00000000000f')$$,
  'P0001', 'task_limit_reached', 'a fourth task row (a subtask) is blocked');

-- invitations: expired and accepted ones do not count
select lives_ok($$
  insert into public.workspace_invitations (workspace_id, email, status, token, expires_at)
  values ('10000000-0000-0000-0000-000000000002', 'old@x.test', 'pending', 'tk-old', now() - interval '1 day');
  insert into public.workspace_invitations (workspace_id, email, status, token, expires_at)
  values ('10000000-0000-0000-0000-000000000002', 'acc@x.test', 'accepted', 'tk-acc', now() + interval '1 day');
  insert into public.workspace_invitations (workspace_id, email, status, token, expires_at)
  values ('10000000-0000-0000-0000-000000000002', 'p1@x.test', 'pending', 'tk-p1', now() + interval '1 day');
  insert into public.workspace_invitations (workspace_id, email, status, token, expires_at)
  values ('10000000-0000-0000-0000-000000000002', 'p2@x.test', 'pending', 'tk-p2', now() + interval '1 day')$$,
  'expired and accepted invitations do not use the limit');
select throws_ok(
  $$insert into public.workspace_invitations (workspace_id, email, status, token, expires_at)
    values ('10000000-0000-0000-0000-000000000002', 'p3@x.test', 'pending', 'tk-p3', now() + interval '1 day')$$,
  'P0001', 'invitation_limit_reached', 'a third pending invitation is blocked');

-- workspaces per user
select lives_ok(
  $$insert into public.workspaces (owner_id, name) values ('00000000-0000-0000-0000-000000000017', 'G1')$$,
  'first workspace of a user is allowed');
select throws_ok(
  $$insert into public.workspaces (owner_id, name) values ('00000000-0000-0000-0000-000000000017', 'G2')$$,
  'P0001', 'workspace_limit_reached', 'a second workspace is blocked');

select * from finish();
rollback;
