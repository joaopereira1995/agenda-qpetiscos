-- Only before feature data exists. Otherwise stop and prepare a data-preserving recovery.
BEGIN;
LOCK TABLE public.events,public.table_units,public.table_layouts,public.table_groups,public.table_group_members,public.table_occupancy,public.table_history IN ACCESS EXCLUSIVE MODE;
DO $$ BEGIN
 IF EXISTS(SELECT 1 FROM public.events WHERE table_group_id IS NOT NULL) OR EXISTS(SELECT 1 FROM public.table_units) OR EXISTS(SELECT 1 FROM public.table_layouts) OR EXISTS(SELECT 1 FROM public.table_groups) OR EXISTS(SELECT 1 FROM public.table_group_members) OR EXISTS(SELECT 1 FROM public.table_occupancy) OR EXISTS(SELECT 1 FROM public.table_history) THEN RAISE EXCEPTION 'Rollback blocked: feature data exists'; END IF;
END $$;
DROP TRIGGER qp_guard_event_table_group ON public.events;
DROP FUNCTION public.qp_guard_event_table_group();
ALTER TABLE public.events DROP COLUMN table_group_id;
DROP TABLE public.table_history,public.table_occupancy,public.table_group_members,public.table_groups,public.table_layouts,public.table_units;
COMMIT;
