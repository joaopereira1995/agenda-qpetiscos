-- PASSO 193.3 | TEST-only installation envelope; candidate SHA-256 7e9c0b517c474f51250fd72879ffa9e7c5e8cdc12888934487b1e7bbf2fe89ae
-- All steps execute in the migration transaction; no independent COMMIT.
SET LOCAL lock_timeout='3s';
SET LOCAL statement_timeout='60s';
SET LOCAL qp.perf_execution='TEST_RC4_959_APPROVED';
SELECT set_config('qp.perf_txid',pg_current_xact_id()::text,true);
LOCK TABLE public.devices, public.event_history, public.events, public.internal_note_comments, public.internal_note_history, public.internal_note_notification_jobs, public.internal_note_reads, public.internal_notes, public.notification_deliveries, public.notification_preferences, public.notification_queue, public.notifications, public.table_group_members, public.table_groups, public.table_history, public.table_layouts, public.table_occupancy, public.table_units, qp_tables_b5_private.original_functions, qp_tables_b5_private.b61_original_functions IN SHARE ROW EXCLUSIVE MODE;
DO $pre1933$
BEGIN
 IF auth.uid() IS NOT NULL OR current_setting('qp.perf_execution',true) IS DISTINCT FROM 'TEST_RC4_959_APPROVED'
 OR current_setting('qp.perf_txid',true) IS DISTINCT FROM pg_current_xact_id()::text THEN RAISE EXCEPTION 'QP_1933_TRANSACTION_GUARD'; END IF;
 IF (SELECT array_agg(version::text ORDER BY version) FROM supabase_migrations.schema_migrations) IS DISTINCT FROM ARRAY['20261128101425','20261128192303','20261203142654','20261204081054','20261204123509','20261204154338','20261204211347'] THEN RAISE EXCEPTION 'QP_1933_MIGRATION_DRIFT'; END IF;
 IF EXISTS(SELECT 1 FROM public.notification_queue WHERE status='pending') OR EXISTS(SELECT 1 FROM public.internal_note_notification_jobs WHERE processed_at IS NULL) THEN RAISE EXCEPTION 'QP_1933_PENDING_QUEUE'; END IF;
END $pre1933$;
CREATE TEMP TABLE qp_1933_rows ON COMMIT DROP AS SELECT 'public.devices' AS rel, count(*) AS n, md5(COALESCE(jsonb_agg(j ORDER BY j::text)::text,'[]')) AS digest FROM (SELECT to_jsonb(t) AS j FROM public.devices t) q
UNION ALL
SELECT 'public.event_history' AS rel, count(*) AS n, md5(COALESCE(jsonb_agg(j ORDER BY j::text)::text,'[]')) AS digest FROM (SELECT to_jsonb(t) AS j FROM public.event_history t) q
UNION ALL
SELECT 'public.events' AS rel, count(*) AS n, md5(COALESCE(jsonb_agg(j ORDER BY j::text)::text,'[]')) AS digest FROM (SELECT to_jsonb(t)-ARRAY['created_by_profile','updated_by_profile','profile_action_id'] AS j FROM public.events t) q
UNION ALL
SELECT 'public.internal_note_comments' AS rel, count(*) AS n, md5(COALESCE(jsonb_agg(j ORDER BY j::text)::text,'[]')) AS digest FROM (SELECT to_jsonb(t)-'author_profile' AS j FROM public.internal_note_comments t) q
UNION ALL
SELECT 'public.internal_note_history' AS rel, count(*) AS n, md5(COALESCE(jsonb_agg(j ORDER BY j::text)::text,'[]')) AS digest FROM (SELECT to_jsonb(t) AS j FROM public.internal_note_history t) q
UNION ALL
SELECT 'public.internal_note_notification_jobs' AS rel, count(*) AS n, md5(COALESCE(jsonb_agg(j ORDER BY j::text)::text,'[]')) AS digest FROM (SELECT to_jsonb(t) AS j FROM public.internal_note_notification_jobs t) q
UNION ALL
SELECT 'public.internal_note_reads' AS rel, count(*) AS n, md5(COALESCE(jsonb_agg(j ORDER BY j::text)::text,'[]')) AS digest FROM (SELECT to_jsonb(t) AS j FROM public.internal_note_reads t) q
UNION ALL
SELECT 'public.internal_notes' AS rel, count(*) AS n, md5(COALESCE(jsonb_agg(j ORDER BY j::text)::text,'[]')) AS digest FROM (SELECT to_jsonb(t)-ARRAY['created_by_profile','updated_by_profile','profile_action_id'] AS j FROM public.internal_notes t) q
UNION ALL
SELECT 'public.notification_deliveries' AS rel, count(*) AS n, md5(COALESCE(jsonb_agg(j ORDER BY j::text)::text,'[]')) AS digest FROM (SELECT to_jsonb(t) AS j FROM public.notification_deliveries t) q
UNION ALL
SELECT 'public.notification_preferences' AS rel, count(*) AS n, md5(COALESCE(jsonb_agg(j ORDER BY j::text)::text,'[]')) AS digest FROM (SELECT to_jsonb(t) AS j FROM public.notification_preferences t) q
UNION ALL
SELECT 'public.notification_queue' AS rel, count(*) AS n, md5(COALESCE(jsonb_agg(j ORDER BY j::text)::text,'[]')) AS digest FROM (SELECT to_jsonb(t) AS j FROM public.notification_queue t) q
UNION ALL
SELECT 'public.notifications' AS rel, count(*) AS n, md5(COALESCE(jsonb_agg(j ORDER BY j::text)::text,'[]')) AS digest FROM (SELECT to_jsonb(t) AS j FROM public.notifications t) q
UNION ALL
SELECT 'public.table_group_members' AS rel, count(*) AS n, md5(COALESCE(jsonb_agg(j ORDER BY j::text)::text,'[]')) AS digest FROM (SELECT to_jsonb(t) AS j FROM public.table_group_members t) q
UNION ALL
SELECT 'public.table_groups' AS rel, count(*) AS n, md5(COALESCE(jsonb_agg(j ORDER BY j::text)::text,'[]')) AS digest FROM (SELECT to_jsonb(t) AS j FROM public.table_groups t) q
UNION ALL
SELECT 'public.table_history' AS rel, count(*) AS n, md5(COALESCE(jsonb_agg(j ORDER BY j::text)::text,'[]')) AS digest FROM (SELECT to_jsonb(t) AS j FROM public.table_history t) q
UNION ALL
SELECT 'public.table_layouts' AS rel, count(*) AS n, md5(COALESCE(jsonb_agg(j ORDER BY j::text)::text,'[]')) AS digest FROM (SELECT to_jsonb(t) AS j FROM public.table_layouts t) q
UNION ALL
SELECT 'public.table_occupancy' AS rel, count(*) AS n, md5(COALESCE(jsonb_agg(j ORDER BY j::text)::text,'[]')) AS digest FROM (SELECT to_jsonb(t) AS j FROM public.table_occupancy t) q
UNION ALL
SELECT 'public.table_units' AS rel, count(*) AS n, md5(COALESCE(jsonb_agg(j ORDER BY j::text)::text,'[]')) AS digest FROM (SELECT to_jsonb(t) AS j FROM public.table_units t) q
UNION ALL
SELECT 'qp_tables_b5_private.original_functions' AS rel, count(*) AS n, md5(COALESCE(jsonb_agg(j ORDER BY j::text)::text,'[]')) AS digest FROM (SELECT to_jsonb(t) AS j FROM qp_tables_b5_private.original_functions t) q
UNION ALL
SELECT 'qp_tables_b5_private.b61_original_functions' AS rel, count(*) AS n, md5(COALESCE(jsonb_agg(j ORDER BY j::text)::text,'[]')) AS digest FROM (SELECT to_jsonb(t) AS j FROM qp_tables_b5_private.b61_original_functions t) q;
CREATE TEMP TABLE qp_1933_ledger ON COMMIT DROP AS SELECT version,md5(to_jsonb(m)::text) AS digest FROM supabase_migrations.schema_migrations m;
CREATE TEMP TABLE qp_1933_policies ON COMMIT DROP AS SELECT schemaname,tablename,policyname,to_jsonb(p) AS definition FROM pg_policies p WHERE schemaname IN ('public','qp_tables_b5_private');
CREATE TEMP TABLE qp_1933_relacl ON COMMIT DROP AS SELECT c.oid,c.relrowsecurity,c.relforcerowsecurity,c.relacl::text AS acl FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace WHERE n.nspname IN ('public','qp_tables_b5_private') AND c.relkind IN ('r','p');
CREATE TEMP TABLE qp_1933_functions ON COMMIT DROP AS SELECT p.oid,p.oid::regprocedure::text AS sig,md5(pg_get_functiondef(p.oid)) AS digest,p.proacl::text AS acl,p.prosecdef,p.proowner FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace WHERE n.nspname IN ('public','qp_tables_b5_private') AND p.prokind='f';
CREATE TEMP TABLE qp_1933_triggers ON COMMIT DROP AS SELECT t.oid,md5(pg_get_triggerdef(t.oid)) AS digest,t.tgenabled FROM pg_trigger t JOIN pg_class c ON c.oid=t.tgrelid JOIN pg_namespace n ON n.oid=c.relnamespace WHERE NOT t.tgisinternal AND n.nspname IN ('public','qp_tables_b5_private');
CREATE TEMP TABLE qp_1933_constraints ON COMMIT DROP AS SELECT k.oid,md5(pg_get_constraintdef(k.oid)) AS digest,k.convalidated FROM pg_constraint k JOIN pg_namespace n ON n.oid=k.connamespace WHERE n.nspname IN ('public','qp_tables_b5_private');
-- BEGIN byte-identical candidate
-- ARC-PERF-01 | RC.4 Build 959 | candidate rev.2 | NOT EXECUTED
-- Transaction-neutral. Operator must verify TEST project ooctwbyhlpifmldcbvzi externally.
-- In an authorized session: BEGIN; SET LOCAL qp.perf_execution = 'TEST_RC4_959_APPROVED';
-- SELECT set_config('qp.perf_txid',pg_current_xact_id()::text,true);
-- Trial only on a verified network-isolated disposable RC.3 clone.
-- Run this file, then the validation in the same transaction, then ROLLBACK for the trial.
-- No COMMIT here. Never use in PROD. The setting is an operator interlock, not authentication.
DO $guard$
BEGIN
 IF current_setting('qp.perf_execution',true) IS DISTINCT FROM 'TEST_RC4_959_APPROVED'
 OR current_setting('qp.perf_txid',true) IS DISTINCT FROM pg_current_xact_id()::text
 OR auth.uid() IS NOT NULL THEN
   RAISE EXCEPTION 'QP_PERF_EXECUTION_NOT_AUTHORIZED';
 END IF;
 IF to_regclass('qp_tables_b5_private.perf_rc4_original_functions') IS NOT NULL THEN
   RAISE EXCEPTION 'QP_PERF_ALREADY_INSTALLED_OR_ROLLED_BACK';
 END IF;
 IF EXISTS (SELECT 1 FROM (VALUES
 ('public.log_event_changes()','866fd227743187bd964fd4bac17cad7a'),
 ('public.generate_event_notifications()','6082a53f94ab25741d9ced93b517e782'),
 ('public.qp_enrich_notice()','00da6fdad6c9e7a2b9144c8586356d47'),
 ('public.generate_internal_note_notifications()','3b95c85f43b1d682cf092c6c4bb21cbe'),
 ('public.qp_note_audit()','9c14034b7037bf89d59a4a343c273429'),
 ('public.qp_note_interaction()','02f0a43441c2976fe842bbbc40ec6177'),
 ('public.qp_queue_notice_details()','03fc161351e44de360dff8fc0f913e98'),
 ('public.qp_auto_complete_events()','1435a2c6b4e0eef19ca5bfb00b207e8a'),
 ('public.qp_b63_occupy(date,text,uuid,integer,bigint,uuid)','e589cbf78f61d2c787fe17856221bb9f'),
 ('public.qp_b6_read(date,text)','00d45aaa18f27869f450d14e77e946ae'),
 ('qp_tables_b5_private.b63_occupy(date,text,uuid,integer,bigint,uuid)','109254f6074c89a0b2b8465e3b2782ef'),
 ('qp_tables_b5_private.b6_event_transition()','62fab855d94d573074d2ec0f0234b3b9'),
 ('qp_tables_b5_private.save_layout(date,text,uuid,bigint,jsonb,text)','baac2e9d22b4d8174430995e4772fd55')
 ) AS expected(sig,hash) WHERE to_regprocedure(sig) IS NULL OR md5(pg_get_functiondef(to_regprocedure(sig))) IS DISTINCT FROM hash) THEN
   RAISE EXCEPTION 'QP_PERF_BASELINE_DEFINITION_MISMATCH';
 END IF;
 IF EXISTS (SELECT 1 FROM (VALUES ('public.log_event_changes()'),('public.generate_event_notifications()'),('public.qp_enrich_notice()'),('public.generate_internal_note_notifications()')) f(sig)
 WHERE has_function_privilege('anon',to_regprocedure(sig),'EXECUTE') OR has_function_privilege('authenticated',to_regprocedure(sig),'EXECUTE') OR NOT has_function_privilege('service_role',to_regprocedure(sig),'EXECUTE')) THEN
  RAISE EXCEPTION 'QP_PERF_BASELINE_FUNCTION_ACL_MISMATCH';
 END IF;
 IF (SELECT count(*) FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace WHERE n.nspname='public' AND c.relrowsecurity AND c.relname IN ('devices','events','internal_notes','internal_note_comments','event_history','internal_note_history','notification_queue'))<>7 THEN
  RAISE EXCEPTION 'QP_PERF_BASELINE_RLS_MISMATCH';
 END IF;
END $guard$;
SET LOCAL lock_timeout='3s';
SET LOCAL statement_timeout='60s';

-- Fixed catalogue. No profile is an authentication identity or a permission.
-- SECURITY INVOKER RPCs validate actor and rely on existing RLS. Direct authorized
-- clients can also send a fresh nonce and a valid profile; the trigger applies identical validation.
-- The nonce is not a security credential or a globally enforced idempotency key.
CREATE FUNCTION public.qp_perf_name(p_profile text) RETURNS text
LANGUAGE sql IMMUTABLE STRICT SECURITY INVOKER SET search_path TO '' AS $fn$
 SELECT CASE p_profile WHEN 'pc' THEN 'PC' WHEN 'joao' THEN 'JOÃO'
 WHEN 'miguel' THEN 'MIGUEL' WHEN 'dores' THEN 'DORES' WHEN 'carlos' THEN 'CARLOS' END
$fn$;
REVOKE ALL ON FUNCTION public.qp_perf_name(text) FROM PUBLIC,anon,authenticated,service_role;
GRANT EXECUTE ON FUNCTION public.qp_perf_name(text) TO authenticated,service_role;

-- Snapshot only the functions changed below, for exact compensating rollback.
-- Private existing schema already covered by the TEST backup. No user activity table.
CREATE TABLE qp_tables_b5_private.perf_rc4_original_functions (
 signature text PRIMARY KEY, definition text NOT NULL, definition_md5 text NOT NULL,
 installed_md5 text
);
ALTER TABLE qp_tables_b5_private.perf_rc4_original_functions ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE qp_tables_b5_private.perf_rc4_original_functions FROM PUBLIC,anon,authenticated,service_role;
INSERT INTO qp_tables_b5_private.perf_rc4_original_functions(signature,definition,definition_md5)
SELECT sig,pg_get_functiondef(to_regprocedure(sig)),md5(pg_get_functiondef(to_regprocedure(sig)))
FROM (VALUES ('public.log_event_changes()'),('public.generate_event_notifications()'),
 ('public.qp_enrich_notice()'),('public.generate_internal_note_notifications()')) s(sig);

ALTER TABLE public.events
 ADD COLUMN created_by_profile text CHECK (created_by_profile IN ('pc','joao','miguel','dores','carlos')),
 ADD COLUMN updated_by_profile text CHECK (updated_by_profile IN ('pc','joao','miguel','dores','carlos')),
 ADD COLUMN profile_action_id uuid;
ALTER TABLE public.internal_notes
 ADD COLUMN created_by_profile text CHECK (created_by_profile IN ('pc','joao','miguel','dores','carlos')),
 ADD COLUMN updated_by_profile text CHECK (updated_by_profile IN ('pc','joao','miguel','dores','carlos')),
 ADD COLUMN profile_action_id uuid;
ALTER TABLE public.internal_note_comments
 ADD COLUMN author_profile text CHECK (author_profile IN ('pc','joao','miguel','dores','carlos'));

-- An operation carries its own nonce. A legacy/technical/system UPDATE cannot inherit a prior actor.
-- Created profile is immutable. A nonce is not an authorization credential or an idempotency key.
CREATE FUNCTION public.qp_perf_normalize_actor() RETURNS trigger
LANGUAGE plpgsql SECURITY INVOKER SET search_path TO '' AS $fn$
DECLARE explicit_actor boolean;
BEGIN
 IF TG_OP='INSERT' THEN
  explicit_actor:=NEW.profile_action_id IS NOT NULL;
 ELSE
  explicit_actor:=NEW.profile_action_id IS NOT NULL AND NEW.profile_action_id IS DISTINCT FROM OLD.profile_action_id;
  IF OLD.created_by_profile IS NOT NULL AND NEW.created_by IS DISTINCT FROM OLD.created_by THEN
   RAISE EXCEPTION 'QP_PERF_CREATOR_IMMUTABLE' USING ERRCODE='42501';
  END IF;
  NEW.created_by_profile:=OLD.created_by_profile;
 END IF;
 IF explicit_actor THEN
  IF public.qp_perf_name(NEW.updated_by_profile) IS NULL OR auth.uid() IS DISTINCT FROM NEW.user_id
   OR NOT EXISTS(SELECT 1 FROM public.devices d WHERE d.id=NEW.updated_by AND d.user_id=NEW.user_id AND d.platform<>'system') THEN
   RAISE EXCEPTION 'QP_PERF_INVALID_ACTOR' USING ERRCODE='42501';
  END IF;
  IF TG_OP='INSERT' THEN
   IF NEW.created_by IS DISTINCT FROM NEW.updated_by THEN RAISE EXCEPTION 'QP_PERF_INVALID_CREATOR' USING ERRCODE='42501'; END IF;
   NEW.created_by_profile:=NEW.updated_by_profile;
  END IF;
 ELSE
  NEW.updated_by_profile:=NULL;
  IF TG_OP='INSERT' THEN NEW.created_by_profile:=NULL; NEW.profile_action_id:=NULL;
  ELSE NEW.profile_action_id:=OLD.profile_action_id; END IF;
 END IF;
 RETURN NEW;
END $fn$;
REVOKE ALL ON FUNCTION public.qp_perf_normalize_actor() FROM PUBLIC,anon,authenticated,service_role;
-- After existing BEFORE normalization, before AFTER history. Trigger name sorts after trg_event_timestamp.
CREATE TRIGGER zzz_qp_perf_actor BEFORE INSERT OR UPDATE ON public.events
 FOR EACH ROW EXECUTE FUNCTION public.qp_perf_normalize_actor();
CREATE TRIGGER zzz_qp_perf_actor BEFORE INSERT OR UPDATE ON public.internal_notes
 FOR EACH ROW EXECUTE FUNCTION public.qp_perf_normalize_actor();

CREATE FUNCTION public.qp_perf_comment_actor() RETURNS trigger
LANGUAGE plpgsql SECURITY INVOKER SET search_path TO '' AS $fn$
BEGIN
 IF NEW.author_profile IS NOT NULL AND (public.qp_perf_name(NEW.author_profile) IS NULL
  OR auth.uid() IS DISTINCT FROM NEW.user_id OR NOT EXISTS(SELECT 1 FROM public.devices d
  WHERE d.id=NEW.device_id AND d.user_id=NEW.user_id AND d.platform<>'system')) THEN
  RAISE EXCEPTION 'QP_PERF_INVALID_COMMENT_ACTOR' USING ERRCODE='42501';
 END IF;
 RETURN NEW;
END $fn$;
REVOKE ALL ON FUNCTION public.qp_perf_comment_actor() FROM PUBLIC,anon,authenticated,service_role;
-- Must run before qp_note_comment (which snapshots NEW). Read confirmation trigger is unchanged.
CREATE TRIGGER qp_00_perf_comment BEFORE INSERT ON public.internal_note_comments
 FOR EACH ROW EXECUTE FUNCTION public.qp_perf_comment_actor();

-- Exact-source patches: original bodies are read at installation only after fingerprint guard.
-- Existing ownership, ACL, SECURITY mode, trigger names and worker routing are preserved.
DO $patch$
DECLARE s text; original text; r record; a text; b text;
BEGIN
 FOR r IN SELECT * FROM qp_tables_b5_private.perf_rc4_original_functions ORDER BY signature LOOP
  original:=r.definition; s:=original;
  CASE r.signature
   WHEN 'public.log_event_changes()' THEN
    a:='''updated_by'''||chr(13)||chr(10)||'    ];';
    b:='''updated_by'', ''created_by_profile'', ''updated_by_profile'', ''profile_action_id'''||chr(13)||chr(10)||'    ];';
    IF (length(s)-length(replace(s,a,'')))/length(a)<>1 THEN RAISE EXCEPTION 'QP_PERF_PATCH_1'; END IF;
    s:=replace(s,a,b);
    a:='ARRAY[''table_group_id'',''table_number'',''updated_by'',''updated_at'']';
    b:='ARRAY[''table_group_id'',''table_number'',''updated_by'',''updated_at'',''created_by_profile'',''updated_by_profile'',''profile_action_id'']';
    IF (length(s)-length(replace(s,a,'')))/length(a)<>2 THEN RAISE EXCEPTION 'QP_PERF_PATCH_2'; END IF;
    s:=replace(s,a,b);
    a:='''time'', NEW.event_time'; b:=a||', ''source_profile'', NEW.updated_by_profile';
    IF (length(s)-length(replace(s,a,'')))/length(a)<>1 THEN RAISE EXCEPTION 'QP_PERF_PATCH_3'; END IF; s:=replace(s,a,b);
   WHEN 'public.generate_event_notifications()' THEN
    a:='source.name'; b:='COALESCE(public.qp_perf_name(q.payload->>''source_profile''), source.name)';
    IF (length(s)-length(replace(s,a,'')))/length(a)<>1 THEN RAISE EXCEPTION 'QP_PERF_PATCH_4'; END IF; s:=replace(s,a,b);
   WHEN 'public.qp_enrich_notice()' THEN
    a:='SELECT name INTO source_name FROM public.devices WHERE id=q.source_device_id AND user_id=e.user_id;';
    b:='SELECT COALESCE(public.qp_perf_name(q.payload->>''source_profile''),name) INTO source_name FROM public.devices WHERE id=q.source_device_id AND user_id=e.user_id;';
    IF (length(s)-length(replace(s,a,'')))/length(a)<>1 THEN RAISE EXCEPTION 'QP_PERF_PATCH_5'; END IF; s:=replace(s,a,b);
   WHEN 'public.generate_internal_note_notifications()' THEN
    a:='SELECT name INTO source_name FROM public.devices WHERE id=h.device_id AND user_id=h.user_id;';
    b:='SELECT COALESCE(public.qp_perf_name(CASE WHEN h.action=''commented'' THEN h.new_data->>''author_profile'' ELSE h.new_data->>''updated_by_profile'' END),name) INTO source_name FROM public.devices WHERE id=h.device_id AND user_id=h.user_id;';
    IF (length(s)-length(replace(s,a,'')))/length(a)<>1 THEN RAISE EXCEPTION 'QP_PERF_PATCH_6'; END IF; s:=replace(s,a,b);
   ELSE RAISE EXCEPTION 'QP_PERF_UNKNOWN_PATCH';
  END CASE;
  IF s=original THEN RAISE EXCEPTION 'QP_PERF_EMPTY_PATCH'; END IF;
  EXECUTE s;
  UPDATE qp_tables_b5_private.perf_rc4_original_functions SET installed_md5=md5(pg_get_functiondef(to_regprocedure(r.signature))) WHERE signature=r.signature;
 END LOOP;
END $patch$;

-- RPC contracts, SECURITY INVOKER; existing RLS is authoritative. Explicit allowlists.
CREATE FUNCTION public.qp_perf_require_actor(p_device uuid,p_profile text) RETURNS uuid
LANGUAGE plpgsql SECURITY INVOKER SET search_path TO '' AS $fn$
DECLARE u uuid:=auth.uid();
BEGIN
 IF u IS NULL OR public.qp_perf_name(p_profile) IS NULL OR NOT EXISTS(SELECT 1 FROM public.devices d WHERE d.id=p_device AND d.user_id=u AND d.platform<>'system') THEN
  RAISE EXCEPTION 'QP_PERF_INVALID_ACTOR' USING ERRCODE='42501'; END IF;
 RETURN u;
END $fn$;
REVOKE ALL ON FUNCTION public.qp_perf_require_actor(uuid,text) FROM PUBLIC,anon,authenticated,service_role;
GRANT EXECUTE ON FUNCTION public.qp_perf_require_actor(uuid,text) TO authenticated;

CREATE FUNCTION public.qp_perf_event(p_device uuid,p_profile text,p_id uuid,p_patch jsonb,p_guards jsonb DEFAULT '{}'::jsonb)
RETURNS public.events LANGUAGE plpgsql SECURITY INVOKER SET search_path TO '' AS $fn$
DECLARE u uuid:=public.qp_perf_require_actor(p_device,p_profile); e public.events%ROWTYPE; v public.events%ROWTYPE; g public.events%ROWTYPE;
BEGIN
 IF jsonb_typeof(p_patch) IS DISTINCT FROM 'object' OR p_patch='{}'::jsonb OR jsonb_typeof(p_guards) IS DISTINCT FROM 'object'
 OR EXISTS(SELECT 1 FROM jsonb_object_keys(p_patch) k WHERE k NOT IN ('type','name','event_date','event_time','notes','people_count','table_number','table_group_id','reminder_minutes','reminder_recipient','reminder_device_id','completed','deleted_at','service_status'))
 OR EXISTS(SELECT 1 FROM jsonb_object_keys(p_guards) k WHERE k NOT IN ('completed','deleted_at','service_status','updated_at','table_group_id','table_number')) THEN RAISE EXCEPTION 'QP_PERF_BAD_PATCH' USING ERRCODE='22023'; END IF;
 IF p_id IS NULL THEN
  IF p_guards<>'{}'::jsonb OR p_patch ?| ARRAY['completed','deleted_at','service_status'] THEN RAISE EXCEPTION 'QP_PERF_BAD_CREATE' USING ERRCODE='22023'; END IF;
  v:=jsonb_populate_record(NULL::public.events,p_patch);
  INSERT INTO public.events(user_id,type,name,event_date,event_time,notes,people_count,table_number,table_group_id,reminder_minutes,reminder_recipient,reminder_device_id,created_by,updated_by,updated_by_profile,profile_action_id)
  VALUES(u,v.type,v.name,v.event_date,v.event_time,COALESCE(v.notes,''),v.people_count,v.table_number,v.table_group_id,v.reminder_minutes,v.reminder_recipient,v.reminder_device_id,p_device,p_device,p_profile,gen_random_uuid()) RETURNING * INTO e;
 ELSE
  -- Lock owner before row to preserve existing table-management lock order; fail fast, not deadlock.
  IF NOT pg_try_advisory_xact_lock(hashtextextended('qp_tables_b5:'||u::text,0)) THEN RAISE EXCEPTION 'QP_LAYOUT_CONFLICT' USING ERRCODE='40001'; END IF;
  SELECT * INTO e FROM public.events WHERE id=p_id AND user_id=u FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'QP_PERF_EVENT_CONFLICT' USING ERRCODE='40001'; END IF;
  -- Compare typed values, including explicit NULL and equivalent timestamp representations.
  g:=jsonb_populate_record(NULL::public.events,p_guards);
  IF (p_guards ? 'completed' AND e.completed IS DISTINCT FROM g.completed)
   OR (p_guards ? 'deleted_at' AND e.deleted_at IS DISTINCT FROM g.deleted_at)
   OR (p_guards ? 'service_status' AND e.service_status IS DISTINCT FROM g.service_status)
   OR (p_guards ? 'updated_at' AND e.updated_at IS DISTINCT FROM g.updated_at)
   OR (p_guards ? 'table_group_id' AND e.table_group_id IS DISTINCT FROM g.table_group_id)
   OR (p_guards ? 'table_number' AND e.table_number IS DISTINCT FROM g.table_number) THEN
    RAISE EXCEPTION 'QP_PERF_EVENT_CONFLICT' USING ERRCODE='40001';
  END IF;
  v:=jsonb_populate_record(e,p_patch);
  UPDATE public.events SET type=v.type,name=v.name,event_date=v.event_date,event_time=v.event_time,notes=v.notes,
  people_count=v.people_count,table_number=v.table_number,table_group_id=v.table_group_id,reminder_minutes=v.reminder_minutes,
  reminder_recipient=v.reminder_recipient,reminder_device_id=v.reminder_device_id,completed=v.completed,deleted_at=v.deleted_at,
  service_status=v.service_status,updated_by=p_device,updated_by_profile=p_profile,profile_action_id=gen_random_uuid()
  WHERE id=p_id AND user_id=u RETURNING * INTO e;
  IF NOT FOUND THEN RAISE EXCEPTION 'QP_PERF_EVENT_CONFLICT' USING ERRCODE='40001'; END IF;
 END IF;
 RETURN e;
END $fn$;
REVOKE ALL ON FUNCTION public.qp_perf_event(uuid,text,uuid,jsonb,jsonb) FROM PUBLIC,anon,authenticated,service_role;
GRANT EXECUTE ON FUNCTION public.qp_perf_event(uuid,text,uuid,jsonb,jsonb) TO authenticated;

CREATE FUNCTION public.qp_perf_note(p_device uuid,p_profile text,p_id uuid,p_patch jsonb,p_expected_updated_at timestamptz DEFAULT NULL)
RETURNS public.internal_notes LANGUAGE plpgsql SECURITY INVOKER SET search_path TO '' AS $fn$
DECLARE u uuid:=public.qp_perf_require_actor(p_device,p_profile); n public.internal_notes%ROWTYPE; v public.internal_notes%ROWTYPE;
BEGIN
 IF jsonb_typeof(p_patch) IS DISTINCT FROM 'object' OR p_patch='{}'::jsonb OR EXISTS(SELECT 1 FROM jsonb_object_keys(p_patch) k WHERE k NOT IN ('kind','title','content','important','pinned','assigned_device_id','due_at','completed','deleted_at','reminder_minutes','reminder_recipient','reminder_device_id')) THEN RAISE EXCEPTION 'QP_PERF_BAD_PATCH' USING ERRCODE='22023'; END IF;
 IF p_id IS NULL THEN
  IF p_expected_updated_at IS NOT NULL OR p_patch ?| ARRAY['completed','deleted_at'] THEN RAISE EXCEPTION 'QP_PERF_BAD_CREATE' USING ERRCODE='22023'; END IF;
  v:=jsonb_populate_record(NULL::public.internal_notes,p_patch);
  INSERT INTO public.internal_notes(user_id,kind,title,content,important,pinned,assigned_device_id,due_at,reminder_minutes,reminder_recipient,reminder_device_id,created_by,updated_by,updated_by_profile,profile_action_id)
  VALUES(u,v.kind,v.title,COALESCE(v.content,''),COALESCE(v.important,false),COALESCE(v.pinned,false),v.assigned_device_id,v.due_at,v.reminder_minutes,v.reminder_recipient,v.reminder_device_id,p_device,p_device,p_profile,gen_random_uuid()) RETURNING * INTO n;
 ELSE
  SELECT * INTO n FROM public.internal_notes WHERE id=p_id AND user_id=u AND updated_at=p_expected_updated_at FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'QP_PERF_NOTE_CONFLICT' USING ERRCODE='40001'; END IF;
  v:=jsonb_populate_record(n,p_patch);
  UPDATE public.internal_notes SET kind=v.kind,title=v.title,content=v.content,important=v.important,pinned=v.pinned,assigned_device_id=v.assigned_device_id,due_at=v.due_at,completed=v.completed,deleted_at=v.deleted_at,reminder_minutes=v.reminder_minutes,reminder_recipient=v.reminder_recipient,reminder_device_id=v.reminder_device_id,updated_by=p_device,updated_by_profile=p_profile,profile_action_id=gen_random_uuid() WHERE id=p_id AND user_id=u RETURNING * INTO n;
  IF NOT FOUND THEN RAISE EXCEPTION 'QP_PERF_NOTE_CONFLICT' USING ERRCODE='40001'; END IF;
 END IF;
 RETURN n;
END $fn$;
REVOKE ALL ON FUNCTION public.qp_perf_note(uuid,text,uuid,jsonb,timestamptz) FROM PUBLIC,anon,authenticated,service_role;
GRANT EXECUTE ON FUNCTION public.qp_perf_note(uuid,text,uuid,jsonb,timestamptz) TO authenticated;

CREATE FUNCTION public.qp_perf_comment(p_device uuid,p_profile text,p_note uuid,p_content text)
RETURNS public.internal_note_comments LANGUAGE plpgsql SECURITY INVOKER SET search_path TO '' AS $fn$
DECLARE u uuid:=public.qp_perf_require_actor(p_device,p_profile); c public.internal_note_comments%ROWTYPE;
BEGIN
 INSERT INTO public.internal_note_comments(user_id,note_id,device_id,content,author_profile)
 VALUES(u,p_note,p_device,p_content,p_profile) RETURNING * INTO c;
 RETURN c;
END $fn$;
REVOKE ALL ON FUNCTION public.qp_perf_comment(uuid,text,uuid,text) FROM PUBLIC,anon,authenticated,service_role;
GRANT EXECUTE ON FUNCTION public.qp_perf_comment(uuid,text,uuid,text) TO authenticated;
-- End candidate. NO COMMIT. Trial must ROLLBACK in the outer transaction.

-- END byte-identical candidate
CREATE TEMP TABLE qp_1933_rows_after ON COMMIT DROP AS SELECT 'public.devices' AS rel, count(*) AS n, md5(COALESCE(jsonb_agg(j ORDER BY j::text)::text,'[]')) AS digest FROM (SELECT to_jsonb(t) AS j FROM public.devices t) q
UNION ALL
SELECT 'public.event_history' AS rel, count(*) AS n, md5(COALESCE(jsonb_agg(j ORDER BY j::text)::text,'[]')) AS digest FROM (SELECT to_jsonb(t) AS j FROM public.event_history t) q
UNION ALL
SELECT 'public.events' AS rel, count(*) AS n, md5(COALESCE(jsonb_agg(j ORDER BY j::text)::text,'[]')) AS digest FROM (SELECT to_jsonb(t)-ARRAY['created_by_profile','updated_by_profile','profile_action_id'] AS j FROM public.events t) q
UNION ALL
SELECT 'public.internal_note_comments' AS rel, count(*) AS n, md5(COALESCE(jsonb_agg(j ORDER BY j::text)::text,'[]')) AS digest FROM (SELECT to_jsonb(t)-'author_profile' AS j FROM public.internal_note_comments t) q
UNION ALL
SELECT 'public.internal_note_history' AS rel, count(*) AS n, md5(COALESCE(jsonb_agg(j ORDER BY j::text)::text,'[]')) AS digest FROM (SELECT to_jsonb(t) AS j FROM public.internal_note_history t) q
UNION ALL
SELECT 'public.internal_note_notification_jobs' AS rel, count(*) AS n, md5(COALESCE(jsonb_agg(j ORDER BY j::text)::text,'[]')) AS digest FROM (SELECT to_jsonb(t) AS j FROM public.internal_note_notification_jobs t) q
UNION ALL
SELECT 'public.internal_note_reads' AS rel, count(*) AS n, md5(COALESCE(jsonb_agg(j ORDER BY j::text)::text,'[]')) AS digest FROM (SELECT to_jsonb(t) AS j FROM public.internal_note_reads t) q
UNION ALL
SELECT 'public.internal_notes' AS rel, count(*) AS n, md5(COALESCE(jsonb_agg(j ORDER BY j::text)::text,'[]')) AS digest FROM (SELECT to_jsonb(t)-ARRAY['created_by_profile','updated_by_profile','profile_action_id'] AS j FROM public.internal_notes t) q
UNION ALL
SELECT 'public.notification_deliveries' AS rel, count(*) AS n, md5(COALESCE(jsonb_agg(j ORDER BY j::text)::text,'[]')) AS digest FROM (SELECT to_jsonb(t) AS j FROM public.notification_deliveries t) q
UNION ALL
SELECT 'public.notification_preferences' AS rel, count(*) AS n, md5(COALESCE(jsonb_agg(j ORDER BY j::text)::text,'[]')) AS digest FROM (SELECT to_jsonb(t) AS j FROM public.notification_preferences t) q
UNION ALL
SELECT 'public.notification_queue' AS rel, count(*) AS n, md5(COALESCE(jsonb_agg(j ORDER BY j::text)::text,'[]')) AS digest FROM (SELECT to_jsonb(t) AS j FROM public.notification_queue t) q
UNION ALL
SELECT 'public.notifications' AS rel, count(*) AS n, md5(COALESCE(jsonb_agg(j ORDER BY j::text)::text,'[]')) AS digest FROM (SELECT to_jsonb(t) AS j FROM public.notifications t) q
UNION ALL
SELECT 'public.table_group_members' AS rel, count(*) AS n, md5(COALESCE(jsonb_agg(j ORDER BY j::text)::text,'[]')) AS digest FROM (SELECT to_jsonb(t) AS j FROM public.table_group_members t) q
UNION ALL
SELECT 'public.table_groups' AS rel, count(*) AS n, md5(COALESCE(jsonb_agg(j ORDER BY j::text)::text,'[]')) AS digest FROM (SELECT to_jsonb(t) AS j FROM public.table_groups t) q
UNION ALL
SELECT 'public.table_history' AS rel, count(*) AS n, md5(COALESCE(jsonb_agg(j ORDER BY j::text)::text,'[]')) AS digest FROM (SELECT to_jsonb(t) AS j FROM public.table_history t) q
UNION ALL
SELECT 'public.table_layouts' AS rel, count(*) AS n, md5(COALESCE(jsonb_agg(j ORDER BY j::text)::text,'[]')) AS digest FROM (SELECT to_jsonb(t) AS j FROM public.table_layouts t) q
UNION ALL
SELECT 'public.table_occupancy' AS rel, count(*) AS n, md5(COALESCE(jsonb_agg(j ORDER BY j::text)::text,'[]')) AS digest FROM (SELECT to_jsonb(t) AS j FROM public.table_occupancy t) q
UNION ALL
SELECT 'public.table_units' AS rel, count(*) AS n, md5(COALESCE(jsonb_agg(j ORDER BY j::text)::text,'[]')) AS digest FROM (SELECT to_jsonb(t) AS j FROM public.table_units t) q
UNION ALL
SELECT 'qp_tables_b5_private.original_functions' AS rel, count(*) AS n, md5(COALESCE(jsonb_agg(j ORDER BY j::text)::text,'[]')) AS digest FROM (SELECT to_jsonb(t) AS j FROM qp_tables_b5_private.original_functions t) q
UNION ALL
SELECT 'qp_tables_b5_private.b61_original_functions' AS rel, count(*) AS n, md5(COALESCE(jsonb_agg(j ORDER BY j::text)::text,'[]')) AS digest FROM (SELECT to_jsonb(t) AS j FROM qp_tables_b5_private.b61_original_functions t) q;
DO $post1933$
BEGIN
 IF EXISTS(SELECT * FROM qp_1933_rows EXCEPT SELECT * FROM qp_1933_rows_after) OR EXISTS(SELECT * FROM qp_1933_rows_after EXCEPT SELECT * FROM qp_1933_rows) THEN RAISE EXCEPTION 'QP_1933_EXISTING_DATA_CHANGED'; END IF;
 IF EXISTS(SELECT * FROM qp_1933_ledger EXCEPT SELECT version,md5(to_jsonb(m)::text) FROM supabase_migrations.schema_migrations m) OR (SELECT count(*) FROM supabase_migrations.schema_migrations)<>7 THEN RAISE EXCEPTION 'QP_1933_LEDGER_CHANGED'; END IF;
 IF EXISTS(SELECT * FROM qp_1933_policies EXCEPT SELECT schemaname,tablename,policyname,to_jsonb(p) FROM pg_policies p WHERE schemaname IN ('public','qp_tables_b5_private')) OR (SELECT count(*) FROM pg_policies WHERE schemaname IN ('public','qp_tables_b5_private'))<>(SELECT count(*) FROM qp_1933_policies) THEN RAISE EXCEPTION 'QP_1933_POLICIES_CHANGED'; END IF;
 IF EXISTS(SELECT 1 FROM qp_1933_relacl b LEFT JOIN pg_class c ON c.oid=b.oid WHERE c.oid IS NULL OR (c.relrowsecurity,c.relforcerowsecurity,c.relacl::text) IS DISTINCT FROM (b.relrowsecurity,b.relforcerowsecurity,b.acl)) THEN RAISE EXCEPTION 'QP_1933_RELACL_CHANGED'; END IF;
 IF EXISTS(SELECT 1 FROM qp_1933_functions b LEFT JOIN pg_proc p ON p.oid=b.oid WHERE p.oid IS NULL OR (p.proacl::text,p.prosecdef,p.proowner) IS DISTINCT FROM (b.acl,b.prosecdef,b.proowner) OR (b.oid NOT IN ('public.log_event_changes()'::regprocedure,'public.generate_event_notifications()'::regprocedure,'public.qp_enrich_notice()'::regprocedure,'public.generate_internal_note_notifications()'::regprocedure) AND md5(pg_get_functiondef(p.oid)) IS DISTINCT FROM b.digest)) THEN RAISE EXCEPTION 'QP_1933_LEGACY_FUNCTION_CHANGED'; END IF;
 IF EXISTS(SELECT 1 FROM qp_1933_triggers b LEFT JOIN pg_trigger t ON t.oid=b.oid WHERE t.oid IS NULL OR (md5(pg_get_triggerdef(t.oid)),t.tgenabled) IS DISTINCT FROM (b.digest,b.tgenabled)) THEN RAISE EXCEPTION 'QP_1933_LEGACY_TRIGGER_CHANGED'; END IF;
 IF EXISTS(SELECT 1 FROM qp_1933_constraints b LEFT JOIN pg_constraint k ON k.oid=b.oid WHERE k.oid IS NULL OR (md5(pg_get_constraintdef(k.oid)),k.convalidated) IS DISTINCT FROM (b.digest,b.convalidated)) THEN RAISE EXCEPTION 'QP_1933_LEGACY_CONSTRAINT_CHANGED'; END IF;
 IF (SELECT count(*) FROM information_schema.columns WHERE table_schema='public' AND ((table_name IN ('events','internal_notes') AND column_name IN ('created_by_profile','updated_by_profile','profile_action_id')) OR (table_name='internal_note_comments' AND column_name='author_profile')) AND is_nullable='YES')<>7 THEN RAISE EXCEPTION 'QP_1933_COLUMNS_MISSING'; END IF;
 IF (SELECT count(*) FROM pg_trigger WHERE NOT tgisinternal AND tgenabled='O' AND ((tgname='zzz_qp_perf_actor' AND tgrelid IN ('public.events'::regclass,'public.internal_notes'::regclass)) OR (tgname='qp_00_perf_comment' AND tgrelid='public.internal_note_comments'::regclass)))<>3 THEN RAISE EXCEPTION 'QP_1933_NEW_TRIGGER_MISSING'; END IF;
 IF (SELECT count(*) FROM pg_proc WHERE pronamespace='public'::regnamespace AND proname IN ('qp_perf_name','qp_perf_normalize_actor','qp_perf_comment_actor','qp_perf_require_actor','qp_perf_event','qp_perf_note','qp_perf_comment') AND NOT prosecdef AND NOT has_function_privilege('anon',oid,'EXECUTE'))<>7 THEN RAISE EXCEPTION 'QP_1933_NEW_FUNCTION_INVALID'; END IF;
 IF EXISTS(SELECT 1 FROM (VALUES ('public.qp_perf_event(uuid,text,uuid,jsonb,jsonb)'),('public.qp_perf_note(uuid,text,uuid,jsonb,timestamptz)'),('public.qp_perf_comment(uuid,text,uuid,text)'),('public.qp_perf_require_actor(uuid,text)')) f(sig) WHERE NOT has_function_privilege('authenticated',to_regprocedure(sig),'EXECUTE') OR has_function_privilege('service_role',to_regprocedure(sig),'EXECUTE')) THEN RAISE EXCEPTION 'QP_1933_RPC_ACL'; END IF;
 IF (SELECT count(*) FROM qp_tables_b5_private.perf_rc4_original_functions WHERE definition_md5=md5(definition) AND installed_md5=md5(pg_get_functiondef(to_regprocedure(signature))) AND installed_md5<>definition_md5)<>4 THEN RAISE EXCEPTION 'QP_1933_SNAPSHOT_INVALID'; END IF;
 IF NOT (SELECT relrowsecurity FROM pg_class WHERE oid='qp_tables_b5_private.perf_rc4_original_functions'::regclass) OR has_table_privilege('anon','qp_tables_b5_private.perf_rc4_original_functions','SELECT') OR has_table_privilege('authenticated','qp_tables_b5_private.perf_rc4_original_functions','SELECT') OR has_table_privilege('service_role','qp_tables_b5_private.perf_rc4_original_functions','SELECT') THEN RAISE EXCEPTION 'QP_1933_SNAPSHOT_ACL'; END IF;
 IF ARRAY[public.qp_perf_name('pc'),public.qp_perf_name('joao'),public.qp_perf_name('miguel'),public.qp_perf_name('dores'),public.qp_perf_name('carlos')] IS DISTINCT FROM ARRAY['PC','JOÃO','MIGUEL','DORES','CARLOS'] OR public.qp_perf_name('unknown') IS NOT NULL THEN RAISE EXCEPTION 'QP_1933_PROFILE_CATALOG'; END IF;
END $post1933$;
-- The migration executor commits atomically only if all assertions above succeed.
