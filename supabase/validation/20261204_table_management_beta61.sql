BEGIN READ ONLY;
SELECT jsonb_build_object(
 'active_groups',(SELECT count(*) FROM public.table_groups WHERE retired_at IS NULL),
 'retired_groups',(SELECT count(*) FROM public.table_groups WHERE retired_at IS NOT NULL),
 'retired_with_members',(SELECT count(*) FROM public.table_groups g JOIN public.table_group_members m ON m.group_id=g.id AND m.user_id=g.user_id WHERE g.retired_at IS NOT NULL),
 'retired_with_pending',(SELECT count(*) FROM public.table_groups g JOIN public.events e ON e.table_group_id=g.id AND e.user_id=g.user_id WHERE g.retired_at IS NOT NULL AND NOT e.completed AND e.deleted_at IS NULL),
 'retired_with_occupancy',(SELECT count(*) FROM public.table_groups g JOIN public.table_occupancy o ON o.group_id=g.id AND o.user_id=g.user_id WHERE g.retired_at IS NOT NULL AND o.released_at IS NULL),
 'bad_active_numbers',(SELECT count(*) FROM public.events e JOIN public.table_groups g ON g.id=e.table_group_id AND g.user_id=e.user_id WHERE g.retired_at IS NULL AND e.table_number IS DISTINCT FROM g.table_number),
 'bad_history_numbers',(SELECT count(*) FROM public.events e JOIN public.table_groups g ON g.id=e.table_group_id AND g.user_id=e.user_id WHERE g.retired_at IS NOT NULL AND e.table_number IS DISTINCT FROM (g.retired_snapshot->>'number')::int),
 'bad_layouts',(SELECT count(*) FROM (SELECT l.id,count(DISTINCT g.id) AS n,count(DISTINCT g.table_number) AS ns,min(g.table_number) AS lo,max(g.table_number) AS hi,count(DISTINCT m.unit_id) AS units FROM public.table_layouts l LEFT JOIN public.table_groups g ON g.layout_id=l.id AND g.user_id=l.user_id AND g.retired_at IS NULL LEFT JOIN public.table_group_members m ON m.group_id=g.id AND m.user_id=g.user_id GROUP BY l.id) q WHERE n<>ns OR lo IS DISTINCT FROM 1 OR hi IS DISTINCT FROM n OR units<>9),
 'archive_private',NOT has_table_privilege('authenticated','qp_tables_b5_private.b61_original_functions','SELECT') AND NOT has_table_privilege('anon','qp_tables_b5_private.b61_original_functions','SELECT'),
 'archive_count',(SELECT count(*) FROM qp_tables_b5_private.b61_original_functions),
 'protected',(SELECT count(*) FROM pg_class WHERE relnamespace='public'::regnamespace AND relname IN ('table_layouts','table_units','table_groups','table_group_members','table_occupancy','table_history') AND relrowsecurity AND NOT has_table_privilege('authenticated',oid,'UPDATE') AND NOT has_table_privilege('authenticated',oid,'INSERT') AND NOT has_table_privilege('authenticated',oid,'DELETE')),
 'cron_b6',(SELECT count(*) FROM cron.job WHERE jobname='qpetiscos-test-close-table-services-b6'),
 'notification_worker',(SELECT tgenabled FROM pg_trigger WHERE tgrelid='public.notification_queue'::regclass AND tgname='qp_wake_notification_worker')
) AS validation;
ROLLBACK;
