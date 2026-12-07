-- PASSO 158: leitura apenas; executar exclusivamente em TEST após verificar ref externamente.
BEGIN READ ONLY;
DO $$
DECLARE t text; n integer;
BEGIN
 IF to_regnamespace('qp_tables_b5_private') IS NOT NULL THEN RAISE EXCEPTION 'Beta5 already present'; END IF;
 FOREACH t IN ARRAY ARRAY['table_units','table_layouts','table_groups','table_group_members','table_history','table_occupancy'] LOOP
  IF NOT EXISTS (SELECT 1 FROM pg_class WHERE oid=to_regclass('public.'||t) AND relrowsecurity) THEN RAISE EXCEPTION 'Missing protected table %',t; END IF;
  IF has_table_privilege('authenticated','public.'||t,'INSERT,UPDATE,DELETE') OR has_table_privilege('anon','public.'||t,'SELECT,INSERT,UPDATE,DELETE') THEN RAISE EXCEPTION 'Unexpected grants on %',t; END IF;
 END LOOP;
 IF NOT EXISTS(SELECT 1 FROM information_schema.columns WHERE table_schema='public' AND table_name='events' AND column_name='table_group_id' AND data_type='uuid') THEN RAISE EXCEPTION 'Missing Beta1 event group'; END IF;
 IF NOT EXISTS(SELECT 1 FROM pg_trigger WHERE tgrelid='public.events'::regclass AND tgname='qp_guard_event_table_group' AND tgenabled='O') THEN RAISE EXCEPTION 'Missing Beta1 guard'; END IF;
 IF EXISTS(SELECT 1 FROM public.table_layouts UNION ALL SELECT 1 FROM public.table_units UNION ALL SELECT 1 FROM public.table_groups UNION ALL SELECT 1 FROM public.table_group_members UNION ALL SELECT 1 FROM public.table_history UNION ALL SELECT 1 FROM public.table_occupancy UNION ALL SELECT 1 FROM public.events WHERE table_group_id IS NOT NULL) THEN RAISE EXCEPTION 'Non-empty Beta1 foundation; reconcile before applying'; END IF;
 IF NOT EXISTS (SELECT 1 FROM pg_publication WHERE pubname='supabase_realtime' AND NOT puballtables) OR EXISTS(SELECT 1 FROM pg_publication_tables WHERE pubname='supabase_realtime' AND schemaname='public' AND tablename='table_layouts') THEN RAISE EXCEPTION 'Unexpected Realtime configuration'; END IF;
END $$;
SELECT count(*) AS legacy_outside_original_range FROM public.events WHERE type='reserva' AND table_number NOT BETWEEN 1 AND 8;
ROLLBACK;
