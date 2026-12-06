-- ARC-PERF-01 | RC.4 Build 959 | candidate rev.2 | NOT EXECUTED
-- Compensating rollback AFTER a committed installation, not the trial's ROLLBACK.
-- Owner must verify TEST project ooctwbyhlpifmldcbvzi externally and stop RC.4 writes.
-- BEGIN; SET LOCAL qp.perf_execution='TEST_RC4_959_ROLLBACK_APPROVED';
-- SELECT set_config('qp.perf_txid',pg_current_xact_id()::text,true);
-- Inspect result and separately authorize COMMIT. No COMMIT in this file.
DO $guard$
DECLARE r record;
BEGIN
 IF current_setting('qp.perf_execution',true) IS DISTINCT FROM 'TEST_RC4_959_ROLLBACK_APPROVED'
 OR current_setting('qp.perf_txid',true) IS DISTINCT FROM pg_current_xact_id()::text
 OR auth.uid() IS NOT NULL THEN
   RAISE EXCEPTION 'QP_PERF_ROLLBACK_NOT_AUTHORIZED';
 END IF;
 IF to_regclass('qp_tables_b5_private.perf_rc4_original_functions') IS NULL THEN
   RAISE EXCEPTION 'QP_PERF_ROLLBACK_SNAPSHOT_MISSING';
 END IF;
 IF (SELECT count(*) FROM qp_tables_b5_private.perf_rc4_original_functions)<>4 THEN
   RAISE EXCEPTION 'QP_PERF_ROLLBACK_SNAPSHOT_INCOMPLETE';
 END IF;
 FOR r IN SELECT * FROM qp_tables_b5_private.perf_rc4_original_functions LOOP
  IF r.signature NOT IN ('public.log_event_changes()','public.generate_event_notifications()',
    'public.qp_enrich_notice()','public.generate_internal_note_notifications()')
   OR r.definition_md5 IS DISTINCT FROM md5(r.definition)
   OR r.installed_md5 IS NULL
   OR to_regprocedure(r.signature) IS NULL
   OR md5(pg_get_functiondef(to_regprocedure(r.signature))) IS DISTINCT FROM r.installed_md5 THEN
    RAISE EXCEPTION 'QP_PERF_ROLLBACK_DEFINITION_MISMATCH: %',r.signature;
  END IF;
 END LOOP;
END $guard$;
SET LOCAL lock_timeout='3s';
SET LOCAL statement_timeout='60s';
-- Avoid racing queued work. Only under an explicitly authorized TEST maintenance window.
LOCK TABLE public.events,public.internal_notes,public.internal_note_comments IN SHARE ROW EXCLUSIVE MODE;
LOCK TABLE public.notification_queue,public.internal_note_notification_jobs IN SHARE ROW EXCLUSIVE MODE;
DO $pending$
BEGIN
 IF EXISTS(SELECT 1 FROM public.notification_queue WHERE status IS DISTINCT FROM 'sent' AND payload->>'source_profile' IS NOT NULL)
 OR EXISTS(SELECT 1 FROM public.internal_note_notification_jobs j JOIN public.internal_note_history h ON h.id=j.history_id
 WHERE j.processed_at IS NULL AND (h.new_data->>'author_profile' IS NOT NULL OR h.new_data->>'updated_by_profile' IS NOT NULL)) THEN
  RAISE EXCEPTION 'QP_PERF_PENDING_AUTHORED_NOTICES: resolve separately before rollback';
 END IF;
END $pending$;
-- Remove only new write endpoints. Existing legacy endpoints, permissions and UUIDs remain.
DROP FUNCTION public.qp_perf_event(uuid,text,uuid,jsonb,jsonb);
DROP FUNCTION public.qp_perf_note(uuid,text,uuid,jsonb,timestamptz);
DROP FUNCTION public.qp_perf_comment(uuid,text,uuid,text);
DROP FUNCTION public.qp_perf_require_actor(uuid,text);
DO $restore$
DECLARE r record;
BEGIN
 FOR r IN SELECT * FROM qp_tables_b5_private.perf_rc4_original_functions ORDER BY signature LOOP
  EXECUTE r.definition;
  IF md5(pg_get_functiondef(to_regprocedure(r.signature))) IS DISTINCT FROM r.definition_md5 THEN
   RAISE EXCEPTION 'QP_PERF_ROLLBACK_RESTORE_MISMATCH: %',r.signature;
  END IF;
 END LOOP;
END $restore$;
-- Retain attribution columns, profile catalogue, normalization triggers and snapshot table.
-- Freeze the new write contract too: direct REST must not create profiled actions after rollback.
-- Legacy operations continue to clear last-operation authorship without changing original authors.
CREATE OR REPLACE FUNCTION public.qp_perf_normalize_actor() RETURNS trigger
LANGUAGE plpgsql SECURITY INVOKER SET search_path TO '' AS $fn$
BEGIN
 IF TG_OP='INSERT' THEN
  IF NEW.profile_action_id IS NOT NULL OR NEW.created_by_profile IS NOT NULL OR NEW.updated_by_profile IS NOT NULL THEN
   RAISE EXCEPTION 'QP_PERF_ROLLED_BACK' USING ERRCODE='55000'; END IF;
  NEW.created_by_profile:=NULL; NEW.updated_by_profile:=NULL; NEW.profile_action_id:=NULL;
 ELSE
  IF NEW.profile_action_id IS DISTINCT FROM OLD.profile_action_id
   OR NEW.created_by_profile IS DISTINCT FROM OLD.created_by_profile
   OR (NEW.updated_by_profile IS NOT NULL AND NEW.updated_by_profile IS DISTINCT FROM OLD.updated_by_profile) THEN
   RAISE EXCEPTION 'QP_PERF_ROLLED_BACK' USING ERRCODE='55000'; END IF;
  IF OLD.created_by_profile IS NOT NULL AND NEW.created_by IS DISTINCT FROM OLD.created_by THEN
   RAISE EXCEPTION 'QP_PERF_CREATOR_IMMUTABLE' USING ERRCODE='42501'; END IF;
  NEW.created_by_profile:=OLD.created_by_profile;
  NEW.updated_by_profile:=NULL;
  NEW.profile_action_id:=OLD.profile_action_id;
 END IF;
 RETURN NEW;
END $fn$;
CREATE OR REPLACE FUNCTION public.qp_perf_comment_actor() RETURNS trigger
LANGUAGE plpgsql SECURITY INVOKER SET search_path TO '' AS $fn$
BEGIN
 IF NEW.author_profile IS NOT NULL THEN RAISE EXCEPTION 'QP_PERF_ROLLED_BACK' USING ERRCODE='55000'; END IF;
 RETURN NEW;
END $fn$;
-- Removing them would erase existing authorship, and may expose stale attribution on legacy writes.
-- IMPORTANT: original log_event_changes compares entire JSON rows; retaining the new fields could
-- affect renumber/service-only exclusions on the FIRST legacy write after a profiled edit.
-- Restore legacy behavior for the comparison only, while retaining historical authorship fields.
-- This is intentionally a compatibility rollback, not byte-identical schema rollback.
DO $compat$
DECLARE s text; a text; b text;
BEGIN
 SELECT definition INTO STRICT s FROM qp_tables_b5_private.perf_rc4_original_functions WHERE signature='public.log_event_changes()';
 a:='''updated_by'''||chr(13)||chr(10)||'    ];';
 b:='''updated_by'', ''created_by_profile'', ''updated_by_profile'', ''profile_action_id'''||chr(13)||chr(10)||'    ];';
 IF strpos(s,a)=0 THEN RAISE EXCEPTION 'QP_PERF_ROLLBACK_COMPAT_1'; END IF;
 s:=replace(s,a,b);
 a:='ARRAY[''table_group_id'',''table_number'',''updated_by'',''updated_at'']';
 b:='ARRAY[''table_group_id'',''table_number'',''updated_by'',''updated_at'',''created_by_profile'',''updated_by_profile'',''profile_action_id'']';
 IF (length(s)-length(replace(s,a,'')))/length(a)<>2 THEN RAISE EXCEPTION 'QP_PERF_ROLLBACK_COMPAT_2'; END IF;
 EXECUTE replace(s,a,b);
END $compat$;
-- No data deletion. No migration-history edits. No cron, Edge Functions, Auth or PROD changes.
-- Forward reinstall requires an explicitly reconciled candidate; do not rerun rev.2 blindly.
SELECT 'RC4_PERF_ROLLBACK_PREPARED' AS result, count(*) AS preserved_definitions
FROM qp_tables_b5_private.perf_rc4_original_functions;
-- NO COMMIT. The owner must validate the compensating state before any commit.
