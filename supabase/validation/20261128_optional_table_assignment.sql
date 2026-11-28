-- Structural validation; does not read or modify restaurant events.
SELECT
  EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema='public' AND table_name='events' AND column_name='table_number' AND data_type='integer' AND is_nullable='YES') AS nullable_integer,
  EXISTS (SELECT 1 FROM pg_constraint WHERE conrelid='public.events'::regclass AND conname='events_table_number_check' AND convalidated) AS validated_constraint,
  EXISTS (SELECT 1 FROM pg_trigger WHERE tgrelid='public.events'::regclass AND tgname='qp_clear_table_on_takeaway' AND tgenabled='O') AS conversion_trigger,
  has_column_privilege('authenticated','public.events','table_number','SELECT') AS read_grant,
  has_column_privilege('authenticated','public.events','table_number','INSERT') AS insert_grant,
  has_column_privilege('authenticated','public.events','table_number','UPDATE') AS update_grant,
  (SELECT relrowsecurity FROM pg_class WHERE oid='public.events'::regclass) AS rls_enabled;
-- Test with isolated temporary data, no notifications and no live rows.
BEGIN;
CREATE TEMP TABLE qp_table_validation (type text NOT NULL, table_number integer,
 CHECK (table_number IS NULL OR (type='reserva' AND table_number BETWEEN 1 AND 9999))) ON COMMIT DROP;
CREATE TRIGGER qp_clear_table_on_takeaway BEFORE UPDATE OF type ON qp_table_validation
 FOR EACH ROW EXECUTE FUNCTION public.qp_clear_table_on_takeaway();
INSERT INTO qp_table_validation VALUES ('reserva',NULL),('reserva',8),('takeaway',NULL);
UPDATE qp_table_validation SET type='takeaway' WHERE table_number=8;
DO $$
BEGIN
 IF EXISTS (SELECT 1 FROM qp_table_validation WHERE table_number IS NOT NULL) THEN
   RAISE EXCEPTION 'Conversion failed';
 END IF;
 BEGIN
   INSERT INTO qp_table_validation VALUES ('reserva',0);
   RAISE EXCEPTION 'Invalid zero accepted';
 EXCEPTION WHEN check_violation THEN NULL;
 END;
 BEGIN
   INSERT INTO qp_table_validation VALUES ('takeaway',8);
   RAISE EXCEPTION 'Invalid takeaway table accepted';
 EXCEPTION WHEN check_violation THEN NULL;
 END;
 BEGIN
   INSERT INTO qp_table_validation VALUES ('reserva',10000);
   RAISE EXCEPTION 'Invalid upper bound accepted';
 EXCEPTION WHEN check_violation THEN NULL;
 END;
END $$;
SELECT true AS isolated_validation_passed;
ROLLBACK;
