-- CANDIDATO; rollback do schema antes da primeira ocupação/fecho B6, preservando todos os dados B5.
-- Após uso: NÃO executar. Requer recuperação forward ou restauro isolado aprovado.
BEGIN;
SET LOCAL lock_timeout='5s';
LOCK TABLE public.events,public.table_layouts,public.table_groups,public.table_occupancy,public.table_history IN ACCESS EXCLUSIVE MODE;
DO $guard$ BEGIN
 IF current_user<>'postgres' OR to_regclass('qp_tables_b5_private.b6_original_functions') IS NULL THEN RAISE EXCEPTION 'QP_B6_ROLLBACK_BASE'; END IF;
 IF EXISTS(SELECT 1 FROM public.table_occupancy) OR EXISTS(SELECT 1 FROM public.table_history WHERE action IN ('close_service','occupy','release','reopened','deleted') AND new_data ? 'occupancy_id') OR EXISTS(SELECT 1 FROM public.table_history WHERE action='close_service') THEN RAISE EXCEPTION 'QP_B6_NO_GO_DATA_EXISTS'; END IF;
 IF EXISTS(SELECT 1 FROM cron.job WHERE jobname='qpetiscos-test-close-table-services-b6') THEN RAISE EXCEPTION 'QP_B6_STOP_CRON_FIRST'; END IF;
 IF (SELECT count(*) FROM qp_tables_b5_private.b6_original_functions WHERE (name='init' AND md5(definition)='73da602abf175c83b3f7f2b43b7dc5ab') OR (name='save' AND md5(definition)='f7e179f79c887823f8535e9a193fa765'))<>2 THEN RAISE EXCEPTION 'QP_B6_ARCHIVE_MISMATCH'; END IF;
END $guard$;
DROP TRIGGER qp_b6_event_transition ON public.events;
DROP TRIGGER qp_zz_b6_normalize ON public.events;
DROP TRIGGER qp_b6_legacy_bridge ON public.events;
DROP FUNCTION public.qp_b6_release(date,text,uuid,bigint,uuid,uuid);
DROP FUNCTION qp_tables_b5_private.b6_release(date,text,uuid,bigint,uuid,uuid);
DROP FUNCTION public.qp_b6_read(date,text);
DROP FUNCTION qp_tables_b5_private.b6_event_transition();
DROP FUNCTION qp_tables_b5_private.b6_normalize_event();
DROP FUNCTION qp_tables_b5_private.b6_legacy_bridge();
DROP FUNCTION qp_tables_b5_private.b6_occupy(uuid,uuid,uuid,uuid,uuid,timestamptz);
DROP FUNCTION qp_tables_b5_private.b6_close_due(uuid);
DO $restore$ DECLARE src text; BEGIN
 FOR src IN SELECT definition FROM qp_tables_b5_private.b6_original_functions ORDER BY name LOOP EXECUTE src; END LOOP;
END $restore$;
DROP FUNCTION qp_tables_b5_private.b6_eligible(date,text,timestamptz);
DROP FUNCTION qp_tables_b5_private.b6_cutoff(date,text);
DROP FUNCTION qp_tables_b5_private.b6_now();
ALTER TABLE public.table_history DROP CONSTRAINT qp_b6_history_actor_check, ALTER COLUMN device_id SET NOT NULL;
DROP INDEX public.qp_b6_predecessor_idx;
DROP INDEX public.qp_b6_open_layout_idx;
ALTER TABLE public.table_occupancy DROP CONSTRAINT qp_b6_predecessor_fk, DROP CONSTRAINT qp_b6_occupied_by_fk, DROP CONSTRAINT qp_b6_released_by_fk, DROP CONSTRAINT qp_b6_release_reason_check, DROP CONSTRAINT qp_b6_snapshot_check, DROP CONSTRAINT qp_b6_predecessor_check, DROP CONSTRAINT qp_b6_occupancy_owner_key;
ALTER TABLE public.table_occupancy DROP COLUMN release_reason, DROP COLUMN predecessor_id, DROP COLUMN invalidated_at, DROP COLUMN event_snapshot, DROP COLUMN group_snapshot, DROP COLUMN occupied_by, DROP COLUMN released_by;
DROP TABLE qp_tables_b5_private.b6_original_functions;
COMMIT;
