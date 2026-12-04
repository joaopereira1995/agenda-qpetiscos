-- Read-only postmigration structural validation. Must fail closed if any assertion fails.
BEGIN READ ONLY;
DO $$ DECLARE t text; f regprocedure; BEGIN
 FOREACH t IN ARRAY ARRAY['table_units','table_layouts','table_groups','table_group_members','table_history','table_occupancy'] LOOP
  IF NOT EXISTS(SELECT 1 FROM pg_class WHERE oid=to_regclass('public.'||t) AND relrowsecurity) OR NOT has_table_privilege('authenticated','public.'||t,'SELECT') OR has_table_privilege('authenticated','public.'||t,'INSERT,UPDATE,DELETE') OR has_table_privilege('anon','public.'||t,'SELECT,INSERT,UPDATE,DELETE') THEN RAISE EXCEPTION 'Invalid grant/RLS %',t; END IF;
 END LOOP;
 FOREACH f IN ARRAY ARRAY['public.qp_b5_read(date,text)'::regprocedure,'public.qp_b5_init(date,text,uuid)'::regprocedure,'public.qp_b5_save(date,text,uuid,bigint,jsonb,text)'::regprocedure] LOOP
  IF NOT has_function_privilege('authenticated',f,'EXECUTE') OR has_function_privilege('anon',f,'EXECUTE') OR EXISTS(SELECT 1 FROM pg_proc WHERE oid=f AND prosecdef) THEN RAISE EXCEPTION 'Invalid RPC privileges %',f; END IF;
 END LOOP;
 IF has_schema_privilege('anon','qp_tables_b5_private','USAGE') OR has_table_privilege('authenticated','qp_tables_b5_private.original_functions','SELECT') THEN RAISE EXCEPTION 'Private schema exposed'; END IF;
 IF NOT EXISTS(SELECT 1 FROM pg_publication_tables WHERE pubname='supabase_realtime' AND schemaname='public' AND tablename='table_layouts') THEN RAISE EXCEPTION 'Missing Realtime'; END IF;
 IF EXISTS(SELECT 1 FROM public.table_layouts l WHERE (SELECT count(*) FROM public.table_group_members m WHERE m.layout_id=l.id)<>9) THEN RAISE EXCEPTION 'Missing physical component'; END IF;
 IF EXISTS(SELECT 1 FROM public.table_groups GROUP BY layout_id HAVING min(table_number)<>1 OR max(table_number)<>count(*)) THEN RAISE EXCEPTION 'Noncontiguous numbers'; END IF;
 IF EXISTS(SELECT 1 FROM public.events e JOIN public.table_groups g ON g.id=e.table_group_id AND g.user_id=e.user_id JOIN public.table_layouts l ON l.id=g.layout_id AND l.user_id=g.user_id WHERE e.table_number IS DISTINCT FROM g.table_number OR e.event_date IS DISTINCT FROM l.service_date OR l.service IS DISTINCT FROM CASE WHEN e.event_time<TIME '15:00' THEN 'lunch' ELSE 'dinner' END) THEN RAISE EXCEPTION 'Inconsistent event association'; END IF;
 IF EXISTS(SELECT 1 FROM public.events e JOIN public.table_layouts l ON l.user_id=e.user_id AND l.service_date=e.event_date AND l.service=CASE WHEN e.event_time<TIME '15:00' THEN 'lunch' ELSE 'dinner' END WHERE e.type='reserva' AND e.table_number IS NOT NULL AND e.table_group_id IS NULL) THEN RAISE EXCEPTION 'Unlinked managed reservation'; END IF;
END $$;
SELECT 'Structural assertions PASS if no exception occurred' AS result;
ROLLBACK;
