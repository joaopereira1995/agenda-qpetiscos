-- Reconciliation only: the exact rev.1 installation was executed and verified separately.
-- Installation SHA-256: c8754d3f286bc1b249999ba2cffe9d6725379465379f61ee94a171dee53c9be8
-- Never rerun installation SQL on an initialized database.
DO $reconcile$
DECLARE f record; t text;
BEGIN
 FOR f IN SELECT * FROM (VALUES
 ('public.qp_b5_read(date,text)','9e7718159bcb4b1437a79c945b3a514d'),
 ('public.qp_b5_init(date,text,uuid)','3a5d9c3dae0a9106a5bc5e5514282545'),
 ('public.qp_b5_save(date,text,uuid,bigint,jsonb,text)','b4d203b574f773fa56f50237982c5449'),
 ('qp_tables_b5_private.original_units()','51ee54198c4b29b39af8fe274aa4b185'),
 ('qp_tables_b5_private.service_for(time)','f6259b1fbdaae7c256eaac4239c7b015'),
 ('qp_tables_b5_private.lock_owner(uuid)','31b8e54492695ab7a8a5e6300437620f'),
 ('qp_tables_b5_private.actor(uuid)','66c2d68f1ea1b1550785b0e221a5483e'),
 ('qp_tables_b5_private.init_layout(date,text,uuid)','73da602abf175c83b3f7f2b43b7dc5ab'),
 ('qp_tables_b5_private.save_layout(date,text,uuid,bigint,jsonb,text)','f7e179f79c887823f8535e9a193fa765'),
 ('public.qp_guard_event_table_group()','8426efd3f0bd5370d2e1327ab71c8d01'),
 ('public.log_event_changes()','866fd227743187bd964fd4bac17cad7a')
 ) AS v(signature,hash) LOOP
 IF to_regprocedure(f.signature) IS NULL OR md5(pg_get_functiondef(to_regprocedure(f.signature))) IS DISTINCT FROM f.hash THEN RAISE EXCEPTION 'Beta5 rev1 function mismatch: %',f.signature; END IF;
 END LOOP;
 FOREACH t IN ARRAY ARRAY['table_units','table_layouts','table_groups','table_group_members','table_history','table_occupancy'] LOOP
 IF NOT EXISTS(SELECT 1 FROM pg_class WHERE oid=to_regclass('public.'||t) AND relrowsecurity) OR NOT has_table_privilege('authenticated','public.'||t,'SELECT') OR has_table_privilege('authenticated','public.'||t,'INSERT,UPDATE,DELETE') OR has_table_privilege('anon','public.'||t,'SELECT,INSERT,UPDATE,DELETE') THEN RAISE EXCEPTION 'Invalid grant/RLS %',t; END IF;
 END LOOP;
 IF NOT EXISTS(SELECT 1 FROM pg_publication_tables WHERE pubname='supabase_realtime' AND schemaname='public' AND tablename='table_layouts') THEN RAISE EXCEPTION 'Missing Realtime'; END IF;
 IF (SELECT md5(definition) FROM qp_tables_b5_private.original_functions WHERE name='guard') IS DISTINCT FROM '0de6eff975817de2c02a8365c634be3c' OR (SELECT md5(definition) FROM qp_tables_b5_private.original_functions WHERE name='history') IS DISTINCT FROM 'c11fbd8008365b59803aa479a1881492' THEN RAISE EXCEPTION 'Original function archive mismatch'; END IF;
 IF NOT EXISTS(SELECT 1 FROM pg_trigger WHERE tgrelid='public.notification_queue'::regclass AND tgname='qp_wake_notification_worker' AND tgenabled='O') THEN RAISE EXCEPTION 'Notification worker trigger not active'; END IF;
END $reconcile$;
