begin;
select plan(8);

create function pg_temp.act_as(p_user uuid) returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claims', json_build_object('sub', p_user, 'role', 'authenticated')::text, true);
  set local role authenticated;
end $$;

insert into auth.users (id, email, raw_user_meta_data, aud, role) values
  ('00000000-0000-0000-0000-0000000000a1', 'admin@test.local', '{"full_name":"Admin"}', 'authenticated', 'authenticated'),
  ('00000000-0000-0000-0000-0000000000a2', 'user@test.local', '{"full_name":"User"}', 'authenticated', 'authenticated');
update public.profiles set role = 'admin' where id = '00000000-0000-0000-0000-0000000000a1';
insert into public.app_config (key, value) values ('test_key', '1');

-- a regular user
select pg_temp.act_as('00000000-0000-0000-0000-0000000000a2');
select is((select count(*) from public.app_config where key = 'test_key'), 1::bigint, 'any signed-in user can read the config');
select throws_ok(
  $$insert into public.app_config (key, value) values ('other_key', '1')$$,
  '42501', null, 'a regular user cannot add config');
select lives_ok(
  $$update public.app_config set value = '99' where key = 'test_key';
    delete from public.app_config where key = 'test_key'$$,
  'update and delete by a regular user do not raise');
select throws_ok(
  $$update public.profiles set role = 'admin' where id = '00000000-0000-0000-0000-0000000000a2'$$,
  '42501', null, 'a user cannot make themselves a platform admin');

reset role;
select is((select value from public.app_config where key = 'test_key'), '1'::jsonb, 'the config row was neither changed nor deleted');

-- a platform admin
select pg_temp.act_as('00000000-0000-0000-0000-0000000000a1');
select lives_ok(
  $$update public.app_config set value = '2' where key = 'test_key'$$,
  'an admin can update the config');
reset role;
select is((select value from public.app_config where key = 'test_key'), '2'::jsonb, 'the admin change was saved');

-- a bad limit would make every guarded insert fail
select throws_ok(
  $$insert into public.app_config (key, value) values ('max_tasks_per_project', '"abc"')
    on conflict (key) do update set value = excluded.value$$,
  '23514', null, 'max_* keys must be non-negative integers');

select * from finish();
rollback;
