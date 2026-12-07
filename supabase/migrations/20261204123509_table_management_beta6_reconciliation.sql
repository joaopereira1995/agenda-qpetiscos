DO $reconcile$
DECLARE r record;
BEGIN
 FOR r IN SELECT * FROM (VALUES
 ('public.log_event_changes()','866fd227743187bd964fd4bac17cad7a'),
 ('public.qp_b5_read(date,text)','9e7718159bcb4b1437a79c945b3a514d'),
 ('public.qp_b6_read(date,text)','d10d8397fd3dd7faa4aa4dccf644dfdb'),
 ('public.qp_sync_service_status()','ae25fa9cfd7ec37bdd8c048da13bad86'),
 ('public.qp_auto_complete_events()','1435a2c6b4e0eef19ca5bfb00b207e8a'),
 ('public.qp_guard_event_table_group()','8426efd3f0bd5370d2e1327ab71c8d01'),
 ('qp_tables_b5_private.b6_now()','e2d25e15fcb990f5cb244b873c5d3042'),
 ('qp_tables_b5_private.actor(uuid)','66c2d68f1ea1b1550785b0e221a5483e'),
 ('qp_tables_b5_private.lock_owner(uuid)','31b8e54492695ab7a8a5e6300437620f'),
 ('qp_tables_b5_private.b6_close_due(uuid)','859ad8f07ec5f926a475cb7d1949e2af'),
 ('qp_tables_b5_private.b6_legacy_bridge()','acc4e4ccb4a4a10d17cd23722900c320'),
 ('qp_tables_b5_private.b6_cutoff(date,text)','5428925642a7c2996642f9231f8707df'),
 ('qp_tables_b5_private.b6_normalize_event()','18cbeb64ceaf77c448ee3497f91c8080'),
 ('qp_tables_b5_private.b6_event_transition()','15c27a35bbcefc814cdb6da6e3c17ceb'),
 ('public.qp_b6_release(date,text,uuid,bigint,uuid,uuid)','212afe6d3a3044079756535e0cc5c558'),
 ('qp_tables_b5_private.init_layout(date,text,uuid)','6c2861c08cdd40f7553c1f341365c2d0'),
 ('qp_tables_b5_private.b6_release(date,text,uuid,bigint,uuid,uuid)','59c6bcbec513690287c0b55df013ca71'),
 ('qp_tables_b5_private.save_layout(date,text,uuid,bigint,jsonb,text)','f43cca2da4f2a618e37f573968c17f55'),
 ('qp_tables_b5_private.b6_eligible(date,text,timestamp with time zone)','f79da0c3164ae87bb7f8297190e5642f'),
 ('qp_tables_b5_private.b6_occupy(uuid,uuid,uuid,uuid,uuid,timestamp with time zone)','24c1dfd45373f795f1944567efa78122')
 ) AS v(sig,hash) LOOP
  IF md5(pg_get_functiondef(to_regprocedure(r.sig))) IS DISTINCT FROM r.hash THEN RAISE EXCEPTION 'QP_B6_RECONCILE_HASH %',r.sig; END IF;
 END LOOP;
 IF (SELECT count(*) FROM qp_tables_b5_private.b6_original_functions WHERE (name='init' AND md5(definition)='73da602abf175c83b3f7f2b43b7dc5ab') OR (name='save' AND md5(definition)='f7e179f79c887823f8535e9a193fa765'))<>2 THEN RAISE EXCEPTION 'QP_B6_RECONCILE_ARCHIVE'; END IF;
 IF (SELECT count(*) FROM pg_trigger WHERE tgrelid='public.events'::regclass AND tgname IN ('qp_b6_event_transition','qp_b6_legacy_bridge','qp_zz_b6_normalize') AND tgenabled='O')<>3 THEN RAISE EXCEPTION 'QP_B6_RECONCILE_TRIGGERS'; END IF;
 IF (SELECT count(*) FROM information_schema.columns WHERE table_schema='public' AND table_name='table_occupancy' AND column_name IN ('release_reason','predecessor_id','invalidated_at','event_snapshot','group_snapshot','occupied_by','released_by'))<>7 THEN RAISE EXCEPTION 'QP_B6_RECONCILE_COLUMNS'; END IF;
 IF EXISTS(SELECT 1 FROM cron.job WHERE jobname='qpetiscos-test-close-table-services-b6') THEN RAISE EXCEPTION 'QP_B6_RECONCILE_CRON'; END IF;
END $reconcile$;