BEGIN READ ONLY;
WITH expected(name) AS (VALUES ('table_units'),('table_layouts'),('table_groups'),('table_group_members'),('table_occupancy'),('table_history'))
SELECT e.name, c.oid IS NOT NULL AS exists_ok, c.relrowsecurity AS rls_ok,
 has_table_privilege('authenticated',c.oid,'SELECT') AS read_ok,
 NOT has_table_privilege('authenticated',c.oid,'INSERT,UPDATE,DELETE') AS write_blocked,
 NOT has_table_privilege('anon',c.oid,'SELECT,INSERT,UPDATE,DELETE') AS anon_blocked
FROM expected e LEFT JOIN pg_class c ON c.relname=e.name AND c.relnamespace='public'::regnamespace;
SELECT tablename,policyname,roles,cmd,qual FROM pg_policies WHERE schemaname='public' AND tablename IN ('table_units','table_layouts','table_groups','table_group_members','table_occupancy','table_history');
SELECT conrelid::regclass,conname,pg_get_constraintdef(oid) FROM pg_constraint WHERE connamespace='public'::regnamespace AND (conrelid IN (SELECT c.oid FROM pg_class c WHERE c.relnamespace='public'::regnamespace AND c.relname IN ('table_units','table_layouts','table_groups','table_group_members','table_occupancy','table_history')) OR conname LIKE 'events_table_group%');
SELECT indexname,indexdef FROM pg_indexes WHERE schemaname='public' AND (tablename='table_occupancy' OR indexname='events_table_group_idx');
SELECT tgname,pg_get_triggerdef(oid) FROM pg_trigger WHERE tgrelid='public.events'::regclass AND tgname IN ('qp_clear_table_on_takeaway','qp_guard_event_table_group');
-- Explicit privilege matrix, including TRUNCATE and column grants.
SELECT c.relname, r.role_name, p.privilege,
 has_table_privilege(r.role_name,c.oid,p.privilege) AS actual,
 (r.role_name='authenticated' AND p.privilege='SELECT') AS expected
FROM pg_class c CROSS JOIN (VALUES ('anon'),('authenticated')) r(role_name)
CROSS JOIN (VALUES ('SELECT'),('INSERT'),('UPDATE'),('DELETE'),('TRUNCATE'),('REFERENCES'),('TRIGGER')) p(privilege)
WHERE c.relnamespace='public'::regnamespace AND c.relname IN ('table_units','table_layouts','table_groups','table_group_members','table_occupancy','table_history');
SELECT table_name,grantee,column_name,privilege_type FROM information_schema.column_privileges
WHERE table_schema='public' AND table_name IN ('table_units','table_layouts','table_groups','table_group_members','table_occupancy','table_history')
AND grantee IN ('anon','authenticated') AND (grantee='anon' OR privilege_type <> 'SELECT');
-- Expected zero rows: no incompatible linked events.
SELECT e.id FROM public.events e JOIN public.table_groups g ON g.id=e.table_group_id
JOIN public.table_layouts l ON l.id=g.layout_id
WHERE e.user_id<>g.user_id OR e.type<>'reserva' OR e.deleted_at IS NOT NULL
OR e.event_date<>l.service_date OR e.table_number IS DISTINCT FROM g.table_number
OR (CASE WHEN e.event_time < TIME '15:00' THEN 'lunch' ELSE 'dinner' END)<>l.service;
SELECT p.proname, p.prosecdef, has_function_privilege('authenticated',p.oid,'EXECUTE') AS auth_execute,
 has_function_privilege('anon',p.oid,'EXECUTE') AS anon_execute
FROM pg_proc p WHERE p.pronamespace='public'::regnamespace AND p.proname='qp_guard_event_table_group';
SELECT indexrelid::regclass AS index_name, indisvalid, indisready FROM pg_index WHERE indexrelid IN ('public.events_table_group_owner_idx'::regclass,'public.table_members_group_owner_idx'::regclass,'public.table_members_unit_owner_idx'::regclass,'public.table_groups_layout_owner_idx'::regclass,'public.table_history_device_owner_idx'::regclass,'public.table_history_layout_owner_idx'::regclass,'public.table_occupancy_event_owner_idx'::regclass,'public.table_occupancy_group_owner_idx'::regclass);
COMMIT;
