-- STRICT rollback only before any Beta5 data exists. Never delete operational data or use CASCADE.
BEGIN;
SET LOCAL lock_timeout='5s';
LOCK TABLE public.events,public.table_units,public.table_layouts,public.table_groups,public.table_group_members,public.table_history,public.table_occupancy IN ACCESS EXCLUSIVE MODE;
DO $$ DECLARE src text; BEGIN
 IF EXISTS(SELECT 1 FROM public.table_layouts UNION ALL SELECT 1 FROM public.table_units UNION ALL SELECT 1 FROM public.table_groups UNION ALL SELECT 1 FROM public.table_group_members UNION ALL SELECT 1 FROM public.table_history UNION ALL SELECT 1 FROM public.table_occupancy UNION ALL SELECT 1 FROM public.events WHERE table_group_id IS NOT NULL) THEN RAISE EXCEPTION 'NO-GO: Beta5 data exists; use reviewed forward recovery or isolated backup restore'; END IF;
 SELECT definition INTO STRICT src FROM qp_tables_b5_private.original_functions WHERE name='guard'; EXECUTE src;
 SELECT definition INTO STRICT src FROM qp_tables_b5_private.original_functions WHERE name='history'; EXECUTE src;
END $$;
ALTER PUBLICATION supabase_realtime DROP TABLE public.table_layouts;
DROP FUNCTION public.qp_b5_save(date,text,uuid,bigint,jsonb,text);
DROP FUNCTION public.qp_b5_init(date,text,uuid);
DROP FUNCTION qp_tables_b5_private.save_layout(date,text,uuid,bigint,jsonb,text);
DROP FUNCTION qp_tables_b5_private.init_layout(date,text,uuid);
DROP FUNCTION public.qp_b5_read(date,text);
DROP FUNCTION qp_tables_b5_private.actor(uuid);
DROP FUNCTION qp_tables_b5_private.lock_owner(uuid);
DROP FUNCTION qp_tables_b5_private.service_for(time);
DROP FUNCTION qp_tables_b5_private.original_units();
DROP TABLE qp_tables_b5_private.original_functions;
DROP SCHEMA qp_tables_b5_private;
COMMIT;
