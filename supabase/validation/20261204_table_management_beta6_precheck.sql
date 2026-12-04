-- PASSO 170: somente leitura. Executar no TEST identificado pelo conector antes de qualquer ensaio.
BEGIN READ ONLY;
SELECT jsonb_build_object(
 'layouts',(SELECT count(*) FROM public.table_layouts),
 'linked_events',(SELECT count(*) FROM public.events WHERE table_group_id IS NOT NULL),
 'occupancy',(SELECT count(*) FROM public.table_occupancy),
 'legacy_open_future',(SELECT count(*) FROM public.events WHERE type='reserva' AND table_number IS NOT NULL AND table_group_id IS NULL AND (event_date+CASE WHEN event_time<TIME '15:00' THEN TIME '15:00' ELSE TIME '22:00' END) AT TIME ZONE 'Europe/Lisbon'>clock_timestamp()),
 'legacy_invalid',(SELECT count(*) FROM public.events WHERE type='reserva' AND table_number IS NOT NULL AND table_group_id IS NULL AND table_number NOT BETWEEN 1 AND 8),
 'bad_links',(SELECT count(*) FROM public.events e JOIN public.table_groups g ON g.id=e.table_group_id AND g.user_id=e.user_id JOIN public.table_layouts l ON l.id=g.layout_id AND l.user_id=g.user_id WHERE e.type<>'reserva' OR e.table_number IS DISTINCT FROM g.table_number OR e.event_date IS DISTINCT FROM l.service_date OR (CASE WHEN e.event_time<TIME '15:00' THEN 'lunch' ELSE 'dinner' END) IS DISTINCT FROM l.service),
 'system_missing',(SELECT count(*) FROM public.table_layouts l WHERE NOT EXISTS(SELECT 1 FROM public.devices d WHERE d.user_id=l.user_id AND d.platform='system')),
 'hashes',(SELECT jsonb_object_agg(n.nspname||'.'||p.proname,md5(pg_get_functiondef(p.oid))) FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace WHERE (n.nspname='qp_tables_b5_private' AND p.proname IN ('init_layout','save_layout','actor','lock_owner')) OR (n.nspname='public' AND p.proname IN ('qp_b5_read','qp_guard_event_table_group','qp_sync_service_status','qp_auto_complete_events','log_event_changes'))),
 'cron',(SELECT jsonb_agg(jsonb_build_object('name',jobname,'active',active,'schedule',schedule)) FROM cron.job),
 'protected',(SELECT count(*) FROM pg_class WHERE relnamespace='public'::regnamespace AND relname IN ('table_units','table_layouts','table_groups','table_group_members','table_history','table_occupancy') AND relrowsecurity)
) AS precheck;
ROLLBACK;
