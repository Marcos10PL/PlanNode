begin;
select plan(5);

create function pg_temp.act_as(p_user uuid) returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claims', json_build_object('sub', p_user, 'role', 'authenticated')::text, true);
  set local role authenticated;
end $$;

insert into auth.users (id, email, raw_user_meta_data, aud, role) values
  ('00000000-0000-0000-0000-00000000000a', 'a@test.local', '{"full_name":"A"}', 'authenticated', 'authenticated'),
  ('00000000-0000-0000-0000-00000000000d', 'd@test.local', '{"full_name":"D"}', 'authenticated', 'authenticated');
insert into public.workspaces (id, owner_id, name)
values ('10000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-00000000000a', 'WS');
insert into public.workspace_members (workspace_id, id, role, joined_at)
values ('10000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-00000000000d', 'member', now());
insert into public.projects (id, workspace_id, name, created_by)
values ('20000000-0000-0000-0000-000000000001', '10000000-0000-0000-0000-000000000001', 'P', '00000000-0000-0000-0000-00000000000a');
insert into public.task_lists (id, project_id, name, created_by)
values ('30000000-0000-0000-0000-000000000001', '20000000-0000-0000-0000-000000000001', 'L', '00000000-0000-0000-0000-00000000000a');
insert into public.tasks (id, project_id, list_id, title, status, created_by)
values ('40000000-0000-0000-0000-000000000001', '20000000-0000-0000-0000-000000000001', '30000000-0000-0000-0000-000000000001', 'T', 'todo', '00000000-0000-0000-0000-00000000000a');

select pg_temp.act_as('00000000-0000-0000-0000-00000000000d');

-- creating a task is logged
select lives_ok(
  $$insert into public.tasks (id, project_id, list_id, title, created_by)
    values ('40000000-0000-0000-0000-000000000002', '20000000-0000-0000-0000-000000000001', '30000000-0000-0000-0000-000000000001', 'New', '00000000-0000-0000-0000-00000000000d')$$,
  'a member can create a task');

-- changing the status is logged once
update public.tasks set status = 'done' where id = '40000000-0000-0000-0000-000000000001';

-- reordering without a status change writes nothing
select public.reorder_tasks(
  '30000000-0000-0000-0000-000000000001',
  '[{"id":"40000000-0000-0000-0000-000000000001","position":5}]'::jsonb);

reset role;
select is(
  (select count(*) from public.task_events where task_id = '40000000-0000-0000-0000-000000000002' and type = 'task_created'),
  1::bigint, 'task creation produced one task_created event');
select is(
  (select count(*) from public.task_events where task_id = '40000000-0000-0000-0000-000000000001' and type = 'status_changed'),
  1::bigint, 'the status change produced one status_changed event');
select is(
  (select count(*) from public.task_events where task_id = '40000000-0000-0000-0000-000000000001'),
  1::bigint, 'reordering alone added no event');

-- a status change made by dragging (reorder_tasks with a status) is logged too
select pg_temp.act_as('00000000-0000-0000-0000-00000000000d');
select public.reorder_tasks(
  '30000000-0000-0000-0000-000000000001',
  '[{"id":"40000000-0000-0000-0000-000000000001","position":0,"status":"in_progress"}]'::jsonb);
reset role;
select is(
  (select count(*) from public.task_events where task_id = '40000000-0000-0000-0000-000000000001' and type = 'status_changed'),
  2::bigint, 'a status change through reorder_tasks is logged');

select * from finish();
rollback;
