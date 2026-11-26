-- Run with psql -X -v ON_ERROR_STOP=1 -f supabase/tests/selected_access.sql.
-- Uses existing accounts; all test writes are denied and the transaction rolls back.
BEGIN;
CREATE TEMP TABLE access_test_accounts AS
SELECT p.user_id, p.obra_id, r.role::text AS role
FROM public.profiles p JOIN public.user_roles r USING (user_id)
WHERE p.status = 'aprovado';
GRANT SELECT ON access_test_accounts TO authenticated;

-- Prevent the per-row authorization regression that timed out large pages.
DO $$
DECLARE t text; expression text;
BEGIN
  FOREACH t IN ARRAY ARRAY['observacoes','rotas','contratos','relatorios_salvos','obras'] LOOP
    SELECT qual INTO STRICT expression FROM pg_policies
    WHERE schemaname = 'public' AND tablename = t AND policyname = 'contract_read';
    IF expression LIKE '%access_contract(%' OR expression NOT LIKE '%SELECT access_is_admin()%'
       OR expression NOT LIKE '%SELECT access_approved_obra_id()%' THEN
      RAISE EXCEPTION 'Read authorization is not cached for %', t;
    END IF;
  END LOOP;
END $$;

SET LOCAL ROLE anon;
DO $$
DECLARE t text;
BEGIN
  FOREACH t IN ARRAY ARRAY['relatorios_salvos','funcoes','contratos','profiles','categorias_observacao','rotas','user_roles','especialidades','observacoes'] LOOP
    BEGIN
      EXECUTE format('SELECT 1 FROM public.%I LIMIT 1', t);
      RAISE EXCEPTION 'Anonymous access allowed to %', t;
    EXCEPTION WHEN insufficient_privilege THEN NULL;
    END;
  END LOOP;
  PERFORM id, nome FROM public.obras WHERE status = 'Ativo';
  BEGIN
    PERFORM criado_por FROM public.obras;
    RAISE EXCEPTION 'Signup exposes contract audit details';
  EXCEPTION WHEN insufficient_privilege THEN NULL;
  END;
END $$;
RESET ROLE;

SET LOCAL ROLE authenticated;
DO $$
DECLARE account record; t text; unauthorized bigint; affected bigint;
BEGIN
  SELECT * INTO STRICT account FROM access_test_accounts WHERE role = 'apontador' AND obra_id IS NOT NULL LIMIT 1;
  PERFORM set_config('request.jwt.claim.sub', account.user_id::text, true);
  IF NOT public.access_can_observe(account.obra_id) THEN RAISE EXCEPTION 'Observer cannot access own contract'; END IF;
  IF public.access_contract(gen_random_uuid()) THEN RAISE EXCEPTION 'Observer can access another contract'; END IF;
  FOREACH t IN ARRAY ARRAY['observacoes','rotas','contratos','relatorios_salvos'] LOOP
    EXECUTE format('SELECT count(*) FROM public.%I WHERE obra_id <> $1', t) INTO unauthorized USING account.obra_id;
    IF unauthorized <> 0 THEN RAISE EXCEPTION 'Cross-contract rows visible in %', t; END IF;
  END LOOP;
  SELECT count(*) INTO unauthorized FROM public.obras WHERE id <> account.obra_id;
  IF unauthorized <> 0 THEN RAISE EXCEPTION 'Other contracts visible'; END IF;
  FOREACH t IN ARRAY ARRAY['funcoes','categorias_observacao','especialidades','rotas','contratos','obras'] LOOP
    EXECUTE format('UPDATE public.%I SET nome = nome', t);
    GET DIAGNOSTICS affected = ROW_COUNT;
    IF affected <> 0 THEN RAISE EXCEPTION 'Observer can change configuration %', t; END IF;
  END LOOP;
  UPDATE public.profiles SET status = 'aprovado';
  GET DIAGNOSTICS affected = ROW_COUNT;
  IF affected <> 0 THEN RAISE EXCEPTION 'Observer can change approval'; END IF;
  UPDATE public.user_roles SET role = 'admin';
  GET DIAGNOSTICS affected = ROW_COUNT;
  IF affected <> 0 THEN RAISE EXCEPTION 'Observer can elevate role'; END IF;
  SELECT count(*) INTO unauthorized FROM public.profiles WHERE user_id <> account.user_id;
  IF unauthorized <> 0 THEN RAISE EXCEPTION 'Other profiles visible'; END IF;
  SELECT count(*) INTO unauthorized FROM public.user_roles WHERE user_id <> account.user_id;
  IF unauthorized <> 0 THEN RAISE EXCEPTION 'Other roles visible'; END IF;

  SELECT * INTO STRICT account FROM access_test_accounts WHERE role = 'visualizador' AND obra_id IS NOT NULL LIMIT 1;
  PERFORM set_config('request.jwt.claim.sub', account.user_id::text, true);
  IF NOT public.access_contract(account.obra_id) THEN RAISE EXCEPTION 'Viewer cannot read own contract'; END IF;
  IF public.access_can_observe(account.obra_id) THEN RAISE EXCEPTION 'Viewer can write observations'; END IF;
  UPDATE public.observacoes SET notas = notas;
  GET DIAGNOSTICS affected = ROW_COUNT;
  IF affected <> 0 THEN RAISE EXCEPTION 'Viewer can update observations'; END IF;
  DELETE FROM public.observacoes WHERE id = gen_random_uuid();

  PERFORM set_config('request.jwt.claim.sub', gen_random_uuid()::text, true);
  FOREACH t IN ARRAY ARRAY['relatorios_salvos','funcoes','contratos','obras','profiles','categorias_observacao','rotas','user_roles','especialidades','observacoes'] LOOP
    EXECUTE format('SELECT count(*) FROM public.%I', t) INTO unauthorized;
    IF unauthorized <> 0 THEN RAISE EXCEPTION 'Unapproved account can read %', t; END IF;
  END LOOP;

  SELECT * INTO STRICT account FROM access_test_accounts WHERE role = 'admin' LIMIT 1;
  PERFORM set_config('request.jwt.claim.sub', account.user_id::text, true);
  IF NOT public.access_is_admin() OR NOT public.access_contract(gen_random_uuid()) THEN RAISE EXCEPTION 'Administrator access lost'; END IF;
  SELECT count(*) INTO unauthorized FROM public.profiles;
  IF unauthorized < 2 THEN RAISE EXCEPTION 'Administrator cannot list accounts'; END IF;
END $$;
ROLLBACK;
\echo Selected table access tests passed.