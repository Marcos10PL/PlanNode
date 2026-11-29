alter table "public"."app_config" add constraint "app_config_max_value_check" CHECK (((NOT starts_with(key, 'max_'::text)) OR ((value)::text ~ '^[0-9]{1,9}$'::text))) not valid;

alter table "public"."app_config" validate constraint "app_config_max_value_check";

grant delete on table "public"."app_config" to "authenticated";

grant insert on table "public"."app_config" to "authenticated";

grant update on table "public"."app_config" to "authenticated";

create policy "admin can manage app_config"
  on "public"."app_config"
  as permissive
  for all
  to authenticated
using (public.is_admin())
with check (public.is_admin());
