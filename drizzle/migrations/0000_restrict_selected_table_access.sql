CREATE OR REPLACE FUNCTION public.access_is_approved()
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public
AS $$ SELECT EXISTS (SELECT 1 FROM public.profiles WHERE user_id = auth.uid() AND status = 'aprovado') $$;
CREATE OR REPLACE FUNCTION public.access_is_admin()
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public
AS $$ SELECT public.access_is_approved() AND public.has_role(auth.uid(), 'admin') $$;
CREATE OR REPLACE FUNCTION public.access_contract(target_obra uuid)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public
AS $$ SELECT public.access_is_admin() OR EXISTS (SELECT 1 FROM public.profiles WHERE user_id = auth.uid() AND status = 'aprovado' AND obra_id = target_obra) $$;
CREATE OR REPLACE FUNCTION public.access_can_observe(target_obra uuid)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public
AS $$ SELECT public.access_contract(target_obra) AND (public.access_is_admin() OR public.has_role(auth.uid(), 'apontador') OR public.has_role(auth.uid(), 'coordenador') OR public.has_role(auth.uid(), 'cobrador') OR NOT EXISTS (SELECT 1 FROM public.user_roles WHERE user_id = auth.uid())) $$;
REVOKE ALL ON FUNCTION public.access_is_approved(), public.access_is_admin(), public.access_contract(uuid), public.access_can_observe(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.access_is_approved(), public.access_is_admin(), public.access_contract(uuid), public.access_can_observe(uuid) TO authenticated, service_role;
DO $$
DECLARE t text; p record;
BEGIN
  FOREACH t IN ARRAY ARRAY['relatorios_salvos','funcoes','contratos','obras','profiles','categorias_observacao','rotas','user_roles','especialidades','observacoes'] LOOP
    FOR p IN SELECT policyname FROM pg_policies WHERE schemaname = 'public' AND tablename = t LOOP
      EXECUTE format('DROP POLICY %I ON public.%I', p.policyname, t);
    END LOOP;
    EXECUTE format('REVOKE ALL ON public.%I FROM PUBLIC, anon', t);
    EXECUTE format('GRANT SELECT, INSERT, UPDATE, DELETE ON public.%I TO authenticated', t);
    EXECUTE format('GRANT ALL ON public.%I TO service_role', t);
    EXECUTE format('ALTER TABLE public.%I ENABLE ROW LEVEL SECURITY', t);
  END LOOP;
  FOREACH t IN ARRAY ARRAY['funcoes','categorias_observacao','especialidades'] LOOP
    EXECUTE format('CREATE POLICY approved_read ON public.%I FOR SELECT TO authenticated USING ((SELECT public.access_is_approved()))', t);
    EXECUTE format('CREATE POLICY admin_insert ON public.%I FOR INSERT TO authenticated WITH CHECK ((SELECT public.access_is_admin()))', t);
    EXECUTE format('CREATE POLICY admin_update ON public.%I FOR UPDATE TO authenticated USING ((SELECT public.access_is_admin())) WITH CHECK ((SELECT public.access_is_admin()))', t);
    EXECUTE format('CREATE POLICY admin_delete ON public.%I FOR DELETE TO authenticated USING ((SELECT public.access_is_admin()))', t);
  END LOOP;
  FOREACH t IN ARRAY ARRAY['contratos','rotas'] LOOP
    EXECUTE format('CREATE POLICY contract_read ON public.%I FOR SELECT TO authenticated USING (public.access_contract(obra_id))', t);
    EXECUTE format('CREATE POLICY admin_insert ON public.%I FOR INSERT TO authenticated WITH CHECK ((SELECT public.access_is_admin()))', t);
    EXECUTE format('CREATE POLICY admin_update ON public.%I FOR UPDATE TO authenticated USING ((SELECT public.access_is_admin())) WITH CHECK ((SELECT public.access_is_admin()))', t);
    EXECUTE format('CREATE POLICY admin_delete ON public.%I FOR DELETE TO authenticated USING ((SELECT public.access_is_admin()))', t);
  END LOOP;
END $$;
CREATE POLICY contract_read ON public.obras FOR SELECT TO authenticated USING (public.access_contract(id));
CREATE POLICY signup_active_contracts ON public.obras FOR SELECT TO anon USING (status = 'Ativo');
GRANT SELECT (id, nome, status) ON public.obras TO anon;
CREATE POLICY admin_insert ON public.obras FOR INSERT TO authenticated WITH CHECK ((SELECT public.access_is_admin()));
CREATE POLICY admin_update ON public.obras FOR UPDATE TO authenticated USING ((SELECT public.access_is_admin())) WITH CHECK ((SELECT public.access_is_admin()));
CREATE POLICY admin_delete ON public.obras FOR DELETE TO authenticated USING ((SELECT public.access_is_admin()));
CREATE POLICY own_or_admin_read ON public.profiles FOR SELECT TO authenticated USING (user_id = (SELECT auth.uid()) OR (SELECT public.access_is_admin()));
CREATE POLICY admin_insert ON public.profiles FOR INSERT TO authenticated WITH CHECK ((SELECT public.access_is_admin()));
CREATE POLICY admin_update ON public.profiles FOR UPDATE TO authenticated USING ((SELECT public.access_is_admin())) WITH CHECK ((SELECT public.access_is_admin()));
CREATE POLICY admin_delete ON public.profiles FOR DELETE TO authenticated USING ((SELECT public.access_is_admin()));
CREATE POLICY own_or_admin_read ON public.user_roles FOR SELECT TO authenticated USING (user_id = (SELECT auth.uid()) OR (SELECT public.access_is_admin()));
CREATE POLICY admin_insert ON public.user_roles FOR INSERT TO authenticated WITH CHECK ((SELECT public.access_is_admin()));
CREATE POLICY admin_update ON public.user_roles FOR UPDATE TO authenticated USING ((SELECT public.access_is_admin())) WITH CHECK ((SELECT public.access_is_admin()));
CREATE POLICY admin_delete ON public.user_roles FOR DELETE TO authenticated USING ((SELECT public.access_is_admin()));
CREATE POLICY contract_read ON public.observacoes FOR SELECT TO authenticated USING (public.access_contract(obra_id));
CREATE POLICY observer_insert ON public.observacoes FOR INSERT TO authenticated WITH CHECK (public.access_can_observe(obra_id) AND EXISTS (SELECT 1 FROM public.rotas WHERE id = rota_id AND obra_id = observacoes.obra_id) AND (contrato_id IS NULL OR EXISTS (SELECT 1 FROM public.contratos WHERE id = contrato_id AND obra_id = observacoes.obra_id)));
CREATE POLICY observer_update ON public.observacoes FOR UPDATE TO authenticated USING (public.access_can_observe(obra_id)) WITH CHECK (public.access_can_observe(obra_id) AND EXISTS (SELECT 1 FROM public.rotas WHERE id = rota_id AND obra_id = observacoes.obra_id) AND (contrato_id IS NULL OR EXISTS (SELECT 1 FROM public.contratos WHERE id = contrato_id AND obra_id = observacoes.obra_id)));
CREATE POLICY observer_delete ON public.observacoes FOR DELETE TO authenticated USING (public.access_can_observe(obra_id));
CREATE POLICY contract_read ON public.relatorios_salvos FOR SELECT TO authenticated USING (public.access_contract(obra_id));
CREATE POLICY author_insert ON public.relatorios_salvos FOR INSERT TO authenticated WITH CHECK (criado_por = (SELECT auth.uid()) AND public.access_can_observe(obra_id));
CREATE POLICY author_or_admin_delete ON public.relatorios_salvos FOR DELETE TO authenticated USING ((SELECT public.access_is_admin()) OR (criado_por = (SELECT auth.uid()) AND public.access_can_observe(obra_id)));
REVOKE UPDATE ON public.relatorios_salvos FROM authenticated;