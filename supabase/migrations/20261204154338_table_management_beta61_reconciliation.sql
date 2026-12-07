DO $reconcile$
DECLARE r record;
BEGIN
 FOR r IN SELECT * FROM (VALUES
 ('public.qp_b5_read(date,text)','aad9a9fcabd09a8b0b12c2169833d668','9e7718159bcb4b1437a79c945b3a514d'),
 ('public.qp_guard_event_table_group()','35c829d296c0224e031e36aaea684fe3','8426efd3f0bd5370d2e1327ab71c8d01'),
 ('qp_tables_b5_private.save_layout(date,text,uuid,bigint,jsonb,text)','baac2e9d22b4d8174430995e4772fd55','f43cca2da4f2a618e37f573968c17f55'),
 ('qp_tables_b5_private.b6_normalize_event()','a4ff19a4fd5f23fae083357d8a80ba9e','18cbeb64ceaf77c448ee3497f91c8080'),
 ('qp_tables_b5_private.b6_occupy(uuid,uuid,uuid,uuid,uuid,timestamp with time zone)','a0f5259a4d5931aa4815845e67b1d7a7','24c1dfd45373f795f1944567efa78122')
 ) AS v(sig,installed_hash,original_hash) LOOP
 IF md5(pg_get_functiondef(to_regprocedure(r.sig))) IS DISTINCT FROM r.installed_hash THEN RAISE EXCEPTION 'QP_B61_RECONCILE_HASH %',r.sig; END IF;
 IF (SELECT md5(definition) FROM qp_tables_b5_private.b61_original_functions WHERE sig=r.sig) IS DISTINCT FROM r.original_hash THEN RAISE EXCEPTION 'QP_B61_RECONCILE_ARCHIVE %',r.sig; END IF;
 END LOOP;
 IF (SELECT count(*) FROM qp_tables_b5_private.b61_original_functions)<>5 OR has_table_privilege('authenticated','qp_tables_b5_private.b61_original_functions','SELECT') OR has_table_privilege('anon','qp_tables_b5_private.b61_original_functions','SELECT') THEN RAISE EXCEPTION 'QP_B61_RECONCILE_ACL'; END IF;
 IF (SELECT count(*) FROM information_schema.columns WHERE table_schema='public' AND table_name='table_groups' AND ((column_name='table_number' AND is_nullable='YES') OR column_name IN ('retired_at','retired_snapshot')))<>3 OR NOT EXISTS(SELECT 1 FROM pg_constraint WHERE conrelid='public.table_groups'::regclass AND conname='qp_b61_group_lifecycle' AND convalidated) THEN RAISE EXCEPTION 'QP_B61_RECONCILE_SCHEMA'; END IF;
 IF EXISTS(SELECT 1 FROM cron.job WHERE jobname='qpetiscos-test-close-table-services-b6') THEN RAISE EXCEPTION 'QP_B61_RECONCILE_CRON'; END IF;
END $reconcile$;