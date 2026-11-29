-- Table
CREATE TABLE public.app_config (
  key   text PRIMARY KEY,
  value jsonb NOT NULL,
  CONSTRAINT app_config_max_value_check
    CHECK (NOT starts_with(key, 'max_') OR value::text ~ '^[0-9]{1,9}$')
);

-- RLS
ALTER TABLE public.app_config ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Authenticated users can read app_config"
  ON public.app_config
  FOR SELECT
  TO authenticated
  USING (true);

CREATE POLICY "admin can manage app_config"
  ON public.app_config
  FOR ALL
  TO authenticated
  USING (public.is_admin())
  WITH CHECK (public.is_admin());

-- Permissions
REVOKE ALL ON public.app_config FROM anon;
REVOKE ALL ON public.app_config FROM authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.app_config TO authenticated;
GRANT ALL ON public.app_config TO service_role;
