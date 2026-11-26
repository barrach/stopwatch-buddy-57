DO $$ DECLARE t text; expression text; BEGIN
FOREACH t IN ARRAY ARRAY['observacoes','rotas','contratos','relatorios_salvos','obras'] LOOP
SELECT qual INTO STRICT expression FROM pg_policies WHERE schemaname = 'public' AND tablename = t AND policyname = 'contract_read';
IF expression LIKE '%access_contract(%' OR expression NOT LIKE '%SELECT access_is_admin()%' OR expression NOT LIKE '%SELECT access_approved_obra_id()%' THEN RAISE EXCEPTION 'Read authorization is not cached for %', t; END IF;
END LOOP; END $$;
CREATE TEMP TABLE read_test_accounts ON COMMIT DROP AS SELECT p.user_id, p.obra_id, r.role::text AS role FROM public.profiles p JOIN public.user_roles r USING (user_id) WHERE p.status = 'aprovado';
CREATE TEMP TABLE read_test_total ON COMMIT DROP AS SELECT count(*) AS total FROM public.observacoes WHERE deleted_at IS NULL;
GRANT SELECT ON read_test_accounts, read_test_total TO authenticated;
SET LOCAL ROLE authenticated;
SET LOCAL statement_timeout = '3s';
DO $$ DECLARE account record; t text; unauthorized bigint; loaded bigint; BEGIN
FOR account IN SELECT * FROM read_test_accounts WHERE role IN ('apontador','visualizador') AND obra_id IS NOT NULL LOOP
PERFORM set_config('request.jwt.claim.sub', account.user_id::text, true);
IF public.access_approved_obra_id() IS DISTINCT FROM account.obra_id THEN RAISE EXCEPTION 'Wrong assigned contract'; END IF;
FOREACH t IN ARRAY ARRAY['observacoes','rotas','contratos','relatorios_salvos'] LOOP
EXECUTE format('SELECT count(*) FROM public.%I WHERE obra_id <> $1',t) INTO unauthorized USING account.obra_id;
IF unauthorized <> 0 THEN RAISE EXCEPTION 'Cross-contract access in %',t; END IF;
END LOOP;
END LOOP;
SELECT * INTO STRICT account FROM read_test_accounts WHERE role = 'admin' LIMIT 1;
PERFORM set_config('request.jwt.claim.sub',account.user_id::text,true);
SELECT count(*) INTO loaded FROM public.observacoes WHERE deleted_at IS NULL;
IF loaded <> (SELECT total FROM read_test_total) THEN RAISE EXCEPTION 'Administrator observations missing'; END IF;
PERFORM * FROM public.observacoes WHERE deleted_at IS NULL ORDER BY data DESC,id ASC OFFSET 9000 LIMIT 1000;
END $$;
RESET ROLE;