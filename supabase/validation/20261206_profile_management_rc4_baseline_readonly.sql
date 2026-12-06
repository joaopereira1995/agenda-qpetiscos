-- RC.4 candidate rev.2 | Read-only fingerprint accessory for the isolated clone.
-- Run before BEGIN/installation, and again after ROLLBACK, same clone, no concurrent writers.
-- Compare all table counts and digests, including existing histories and queues. No raw row output.
-- MD5 here detects accidental row changes, not a cryptographic security guarantee.
SELECT 'devices' AS object_name,count(*) AS row_count,md5(COALESCE(jsonb_agg(to_jsonb(t) ORDER BY to_jsonb(t)::text)::text,'[]')) AS digest FROM public.devices t
UNION ALL
SELECT 'event_history' AS object_name,count(*) AS row_count,md5(COALESCE(jsonb_agg(to_jsonb(t) ORDER BY to_jsonb(t)::text)::text,'[]')) AS digest FROM public.event_history t
UNION ALL
SELECT 'events' AS object_name,count(*) AS row_count,md5(COALESCE(jsonb_agg(to_jsonb(t) ORDER BY to_jsonb(t)::text)::text,'[]')) AS digest FROM public.events t
UNION ALL
SELECT 'internal_note_comments' AS object_name,count(*) AS row_count,md5(COALESCE(jsonb_agg(to_jsonb(t) ORDER BY to_jsonb(t)::text)::text,'[]')) AS digest FROM public.internal_note_comments t
UNION ALL
SELECT 'internal_note_history' AS object_name,count(*) AS row_count,md5(COALESCE(jsonb_agg(to_jsonb(t) ORDER BY to_jsonb(t)::text)::text,'[]')) AS digest FROM public.internal_note_history t
UNION ALL
SELECT 'internal_note_notification_jobs' AS object_name,count(*) AS row_count,md5(COALESCE(jsonb_agg(to_jsonb(t) ORDER BY to_jsonb(t)::text)::text,'[]')) AS digest FROM public.internal_note_notification_jobs t
UNION ALL
SELECT 'internal_note_reads' AS object_name,count(*) AS row_count,md5(COALESCE(jsonb_agg(to_jsonb(t) ORDER BY to_jsonb(t)::text)::text,'[]')) AS digest FROM public.internal_note_reads t
UNION ALL
SELECT 'internal_notes' AS object_name,count(*) AS row_count,md5(COALESCE(jsonb_agg(to_jsonb(t) ORDER BY to_jsonb(t)::text)::text,'[]')) AS digest FROM public.internal_notes t
UNION ALL
SELECT 'notification_deliveries' AS object_name,count(*) AS row_count,md5(COALESCE(jsonb_agg(to_jsonb(t) ORDER BY to_jsonb(t)::text)::text,'[]')) AS digest FROM public.notification_deliveries t
UNION ALL
SELECT 'notification_preferences' AS object_name,count(*) AS row_count,md5(COALESCE(jsonb_agg(to_jsonb(t) ORDER BY to_jsonb(t)::text)::text,'[]')) AS digest FROM public.notification_preferences t
UNION ALL
SELECT 'notification_queue' AS object_name,count(*) AS row_count,md5(COALESCE(jsonb_agg(to_jsonb(t) ORDER BY to_jsonb(t)::text)::text,'[]')) AS digest FROM public.notification_queue t
UNION ALL
SELECT 'notifications' AS object_name,count(*) AS row_count,md5(COALESCE(jsonb_agg(to_jsonb(t) ORDER BY to_jsonb(t)::text)::text,'[]')) AS digest FROM public.notifications t
UNION ALL
SELECT 'table_group_members' AS object_name,count(*) AS row_count,md5(COALESCE(jsonb_agg(to_jsonb(t) ORDER BY to_jsonb(t)::text)::text,'[]')) AS digest FROM public.table_group_members t
UNION ALL
SELECT 'table_groups' AS object_name,count(*) AS row_count,md5(COALESCE(jsonb_agg(to_jsonb(t) ORDER BY to_jsonb(t)::text)::text,'[]')) AS digest FROM public.table_groups t
UNION ALL
SELECT 'table_history' AS object_name,count(*) AS row_count,md5(COALESCE(jsonb_agg(to_jsonb(t) ORDER BY to_jsonb(t)::text)::text,'[]')) AS digest FROM public.table_history t
UNION ALL
SELECT 'table_layouts' AS object_name,count(*) AS row_count,md5(COALESCE(jsonb_agg(to_jsonb(t) ORDER BY to_jsonb(t)::text)::text,'[]')) AS digest FROM public.table_layouts t
UNION ALL
SELECT 'table_occupancy' AS object_name,count(*) AS row_count,md5(COALESCE(jsonb_agg(to_jsonb(t) ORDER BY to_jsonb(t)::text)::text,'[]')) AS digest FROM public.table_occupancy t
UNION ALL
SELECT 'table_units' AS object_name,count(*) AS row_count,md5(COALESCE(jsonb_agg(to_jsonb(t) ORDER BY to_jsonb(t)::text)::text,'[]')) AS digest FROM public.table_units t
UNION ALL
SELECT 'auth.users',count(*),md5(COALESCE(jsonb_agg(to_jsonb(t) ORDER BY to_jsonb(t)::text)::text,'[]')) FROM auth.users t
UNION ALL
SELECT 'qp_tables_b5_private.original_functions',count(*),md5(COALESCE(jsonb_agg(to_jsonb(t) ORDER BY to_jsonb(t)::text)::text,'[]')) FROM qp_tables_b5_private.original_functions t
UNION ALL
SELECT 'qp_tables_b5_private.b61_original_functions',count(*),md5(COALESCE(jsonb_agg(to_jsonb(t) ORDER BY to_jsonb(t)::text)::text,'[]')) FROM qp_tables_b5_private.b61_original_functions t
ORDER BY object_name;

-- Functions and triggers fingerprint; run before and after outer rollback.
SELECT n.nspname||'.'||p.oid::regprocedure::text AS object_name, md5(pg_get_functiondef(p.oid)) AS definition_md5, p.proacl::text AS acl
FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
WHERE n.nspname IN ('public','qp_tables_b5_private') AND p.prokind='f' ORDER BY object_name;
SELECT n.nspname||'.'||c.relname||'.'||t.tgname AS object_name, t.tgenabled,md5(pg_get_triggerdef(t.oid)) AS definition_md5
FROM pg_trigger t JOIN pg_class c ON c.oid=t.tgrelid JOIN pg_namespace n ON n.oid=c.relnamespace
WHERE NOT t.tgisinternal AND n.nspname IN ('public','qp_tables_b5_private') ORDER BY object_name;
SELECT table_schema,table_name,column_name,ordinal_position,data_type,is_nullable,column_default FROM information_schema.columns WHERE table_schema IN ('public','qp_tables_b5_private') ORDER BY table_schema,table_name,ordinal_position;
SELECT schemaname,tablename,policyname,roles,cmd,qual,with_check FROM pg_policies WHERE schemaname IN ('public','qp_tables_b5_private') ORDER BY schemaname,tablename,policyname;
SELECT n.nspname,c.relname,c.relrowsecurity,c.relforcerowsecurity,c.relacl::text FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace WHERE n.nspname IN ('public','qp_tables_b5_private') AND c.relkind IN ('r','p') ORDER BY 1,2;
SELECT n.nspname,c.relname,k.conname,k.convalidated,md5(pg_get_constraintdef(k.oid)) AS definition_md5 FROM pg_constraint k JOIN pg_class c ON c.oid=k.conrelid JOIN pg_namespace n ON n.oid=c.relnamespace WHERE n.nspname IN ('public','qp_tables_b5_private') ORDER BY 1,2,3;
SELECT to_regclass('supabase_migrations.schema_migrations') IS NOT NULL AS migration_registry_available;
-- If available, separately compare versions and md5(to_jsonb(m)::text) ordered by version.
-- If absent, SQL-PERF-20 remains BLOCKED until an authorized read-only TEST comparison.

