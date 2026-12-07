-- Rollback estrutural B6.1 só antes de existir qualquer grupo retirado. Não tocar na B6 original.
BEGIN;
SET LOCAL lock_timeout='5s';
LOCK TABLE public.events,public.table_layouts,public.table_groups,public.table_group_members,public.table_occupancy,public.table_history IN ACCESS EXCLUSIVE MODE;
DO $guard$ DECLARE r record; BEGIN
 IF current_user<>'postgres' OR to_regclass('qp_tables_b5_private.b61_original_functions') IS NULL OR EXISTS(SELECT 1 FROM public.table_groups WHERE retired_at IS NOT NULL) OR EXISTS(SELECT 1 FROM cron.job WHERE jobname='qpetiscos-test-close-table-services-b6') THEN RAISE EXCEPTION 'QP_B61_ROLLBACK_BLOCKED'; END IF;
 IF (SELECT count(*) FROM qp_tables_b5_private.b61_original_functions)<>5 THEN RAISE EXCEPTION 'QP_B61_ARCHIVE'; END IF;
 FOR r IN SELECT definition FROM qp_tables_b5_private.b61_original_functions LOOP EXECUTE r.definition; END LOOP;
END $guard$;
ALTER TABLE public.table_groups DROP CONSTRAINT qp_b61_group_lifecycle, DROP COLUMN retired_at, DROP COLUMN retired_snapshot, ALTER COLUMN table_number SET NOT NULL;
DROP TABLE qp_tables_b5_private.b61_original_functions;
COMMIT;
