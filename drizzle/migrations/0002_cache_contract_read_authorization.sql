CREATE OR REPLACE FUNCTION public.access_approved_obra_id()
RETURNS uuid LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public
AS $$ SELECT obra_id FROM public.profiles WHERE user_id = auth.uid() AND status = 'aprovado' LIMIT 1 $$;
REVOKE ALL ON FUNCTION public.access_approved_obra_id() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.access_approved_obra_id() TO authenticated, service_role;
ALTER POLICY contract_read ON public.observacoes USING ((SELECT public.access_is_admin()) OR obra_id = (SELECT public.access_approved_obra_id()));
ALTER POLICY contract_read ON public.rotas USING ((SELECT public.access_is_admin()) OR obra_id = (SELECT public.access_approved_obra_id()));
ALTER POLICY contract_read ON public.contratos USING ((SELECT public.access_is_admin()) OR obra_id = (SELECT public.access_approved_obra_id()));
ALTER POLICY contract_read ON public.relatorios_salvos USING ((SELECT public.access_is_admin()) OR obra_id = (SELECT public.access_approved_obra_id()));
ALTER POLICY contract_read ON public.obras USING ((SELECT public.access_is_admin()) OR id = (SELECT public.access_approved_obra_id()));