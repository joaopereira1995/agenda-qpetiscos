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
