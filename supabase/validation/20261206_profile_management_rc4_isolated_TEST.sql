-- ARC-PERF-01 | RC.4 Build 959 | candidate rev.2 | NOT EXECUTED
-- Execute ONLY in a verified network-isolated disposable clone of TEST #10, never directly on an operational Supabase project.
-- Requires same transaction as install.sql; use synthetic users only. No operational data may be touched.
-- Operator: BEGIN; SET LOCAL qp.perf_execution='TEST_RC4_959_APPROVED';
-- SELECT set_config('qp.perf_txid',pg_current_xact_id()::text,true);
-- SET LOCAL qp.perf_validation='ISOLATED_TEST_RC4_959_TRIAL'; then run install and this file.
-- The markers are interlocks, not proof of network isolation. Runner must verify isolation independently.
-- psql ON_ERROR_STOP=1 recommended; if any assertion fails, ROLLBACK / close connection.
-- WARNING: do not run installation separately in autocommit. This file ends with ROLLBACK.
DO $guard$
BEGIN
 IF current_setting('qp.perf_execution',true) IS DISTINCT FROM 'TEST_RC4_959_APPROVED'
 OR current_setting('qp.perf_validation',true) IS DISTINCT FROM 'ISOLATED_TEST_RC4_959_TRIAL'
 OR current_setting('qp.perf_txid',true) IS DISTINCT FROM pg_current_xact_id()::text
 OR to_regclass('qp_tables_b5_private.perf_rc4_original_functions') IS NULL THEN
  RAISE EXCEPTION 'QP_PERF_VALIDATION_NOT_AUTHORIZED_OR_NOT_INSTALLED';
 END IF;
 IF auth.uid() IS NOT NULL THEN RAISE EXCEPTION 'QP_PERF_OWNER_SESSION_REQUIRED'; END IF;
 -- Do not invoke unknown Auth side effects through synthetic fixture creation.
 IF EXISTS(SELECT 1 FROM pg_trigger WHERE tgrelid='auth.users'::regclass AND NOT tgisinternal AND tgenabled<>'D') THEN
  RAISE EXCEPTION 'QP_PERF_AUTH_TRIGGERS_PRESENT: use isolated clone or review separately';
 END IF;
END $guard$;
SET LOCAL lock_timeout='3s'; SET LOCAL statement_timeout='60s';
-- The global notification generators may process ANY pending item. Fail closed if there
-- is other work, and lock their queues to prevent concurrent enqueues during the trial.
LOCK TABLE public.notification_queue, public.internal_note_notification_jobs IN SHARE ROW EXCLUSIVE MODE;
DO $pending$
BEGIN
 IF EXISTS(SELECT 1 FROM public.notification_queue WHERE status='pending')
 OR EXISTS(SELECT 1 FROM public.internal_note_notification_jobs WHERE processed_at IS NULL) THEN
  RAISE EXCEPTION 'QP_PERF_PENDING_REAL_WORK: use isolated clone or another approved test window';
 END IF;
END $pending$;
-- Prevent worker wake-ups even for synthetic queue insertions. Restored by outer rollback.
-- No modification of cron jobs, worker code or secrets. External environment isolation required.
ALTER TABLE public.notification_queue DISABLE TRIGGER qp_wake_notification_worker;
ALTER TABLE public.internal_note_notification_jobs DISABLE TRIGGER qp_wake_note_worker;

CREATE TEMP TABLE perf_results(id text PRIMARY KEY, detail text NOT NULL) ON COMMIT DROP;
CREATE TEMP TABLE perf_fixture(k text PRIMARY KEY,v text NOT NULL) ON COMMIT DROP;
CREATE TEMP TABLE perf_baseline(k text PRIMARY KEY,v text NOT NULL) ON COMMIT DROP;
GRANT SELECT,INSERT,UPDATE ON perf_results,perf_fixture TO authenticated;
-- Generate new IDs, never select existing people's IDs. Auth rows are synthetic and rolled back.
INSERT INTO perf_fixture VALUES ('u',gen_random_uuid()::text),('other',gen_random_uuid()::text),
 ('d1',gen_random_uuid()::text),('d2',gen_random_uuid()::text),('ds',gen_random_uuid()::text),('foreign_device',gen_random_uuid()::text);
INSERT INTO perf_baseline
 SELECT 'events',md5(coalesce(jsonb_agg(to_jsonb(e)-ARRAY['created_by_profile','updated_by_profile','profile_action_id'] ORDER BY id)::text,'[]')) FROM public.events e
 UNION ALL SELECT 'notes',md5(coalesce(jsonb_agg(to_jsonb(n)-ARRAY['created_by_profile','updated_by_profile','profile_action_id'] ORDER BY id)::text,'[]')) FROM public.internal_notes n
 UNION ALL SELECT 'comments',md5(coalesce(jsonb_agg(to_jsonb(c)-'author_profile' ORDER BY id)::text,'[]')) FROM public.internal_note_comments c
 UNION ALL SELECT 'event_history',md5(coalesce(jsonb_agg(to_jsonb(h) ORDER BY id)::text,'[]')) FROM public.event_history h
 UNION ALL SELECT 'note_history',md5(coalesce(jsonb_agg(to_jsonb(h) ORDER BY id)::text,'[]')) FROM public.internal_note_history h
 UNION ALL SELECT 'devices',md5(coalesce(jsonb_agg(to_jsonb(d) ORDER BY id)::text,'[]')) FROM public.devices d;
DO $migration_baseline$
BEGIN
 IF to_regclass('supabase_migrations.schema_migrations') IS NULL THEN
   INSERT INTO perf_baseline VALUES ('migrations','NOT_PRESENT_IN_CLONE');
 ELSE
   INSERT INTO perf_baseline SELECT 'migrations',md5(coalesce(jsonb_agg(to_jsonb(m) ORDER BY version)::text,'[]')) FROM supabase_migrations.schema_migrations m;
 END IF;
END $migration_baseline$;
INSERT INTO auth.users(id) SELECT v::uuid FROM perf_fixture WHERE k IN ('u','other');
INSERT INTO public.devices(id,user_id,name,platform,notifications_enabled)
 SELECT d.v::uuid,u.v::uuid,CASE d.k WHEN 'd1' THEN 'PERF-LEGACY-A' WHEN 'd2' THEN 'PERF-LEGACY-B' ELSE 'PERF-SYSTEM' END,
 CASE d.k WHEN 'ds' THEN 'system' ELSE 'web' END,d.k<>'ds'
 FROM perf_fixture d CROSS JOIN perf_fixture u WHERE u.k='u' AND d.k IN ('d1','d2','ds');
INSERT INTO public.devices(id,user_id,name,platform,notifications_enabled)
 SELECT d.v::uuid,u.v::uuid,'PERF-FOREIGN','web',false FROM perf_fixture d CROSS JOIN perf_fixture u WHERE d.k='foreign_device' AND u.k='other';
INSERT INTO public.notification_preferences(device_id,notes_notifications_enabled,notify_notes,notify_note_updates,notify_task_completed,notify_task_reopened,notify_completed,notify_reopened)
 SELECT v::uuid,true,true,true,true,true,true,true FROM perf_fixture WHERE k IN ('d1','d2')
 ON CONFLICT(device_id) DO UPDATE SET notes_notifications_enabled=true,notify_notes=true,notify_note_updates=true,notify_task_completed=true,notify_task_reopened=true,notify_completed=true,notify_reopened=true;

-- SQL-PERF-01,02,03: fixed catalogue and authorization, actually invoking RPC under authenticated role.
SELECT set_config('request.jwt.claim.sub',(SELECT v FROM perf_fixture WHERE k='u'),true);
SELECT set_config('request.jwt.claims',jsonb_build_object('sub',(SELECT v FROM perf_fixture WHERE k='u'),'role','authenticated')::text,true);
SET LOCAL ROLE authenticated;
DO $t$
DECLARE d uuid:=(SELECT v::uuid FROM perf_fixture WHERE k='d1'); bad uuid:=(SELECT v::uuid FROM perf_fixture WHERE k='foreign_device'); p text; names text[]:=ARRAY[]::text[];
BEGIN
 FOREACH p IN ARRAY ARRAY['pc','joao','miguel','dores','carlos'] LOOP
  IF public.qp_perf_require_actor(d,p) IS DISTINCT FROM auth.uid() THEN RAISE EXCEPTION 'SQL-PERF-01 FAIL'; END IF;
  names:=array_append(names,public.qp_perf_name(p));
 END LOOP;
 IF names<>ARRAY['PC','JOÃO','MIGUEL','DORES','CARLOS'] THEN RAISE EXCEPTION 'SQL-PERF-01 FAIL'; END IF;
 INSERT INTO perf_results VALUES('SQL-PERF-01','five profiles accepted and canonical names correct');
 FOREACH p IN ARRAY ARRAY['unknown','JOÃO','',NULL]::text[] LOOP
  BEGIN PERFORM public.qp_perf_require_actor(d,p); RAISE EXCEPTION 'SQL-PERF-02 FAIL: accepted invalid profile';
  EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 END LOOP;
 INSERT INTO perf_results VALUES('SQL-PERF-02','invalid and NULL profiles rejected');
 BEGIN PERFORM public.qp_perf_require_actor(bad,'joao'); RAISE EXCEPTION 'SQL-PERF-03 FAIL: foreign device accepted';
 EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 BEGIN PERFORM public.qp_perf_require_actor((SELECT v::uuid FROM perf_fixture WHERE k='ds'),'joao'); RAISE EXCEPTION 'SQL-PERF-03 FAIL: system device accepted';
 EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 INSERT INTO perf_results VALUES('SQL-PERF-03','foreign and system device rejected');
END $t$;
-- SQL-PERF-04 to 09: create, edits, same profile, switching, legacy and independent devices.
DO $t$
DECLARE d1 uuid:=(SELECT v::uuid FROM perf_fixture WHERE k='d1'); d2 uuid:=(SELECT v::uuid FROM perf_fixture WHERE k='d2'); e public.events%ROWTYPE; nonce uuid; eid uuid;
BEGIN
 e:=public.qp_perf_event(d1,'joao',NULL,jsonb_build_object('type','reserva','name','PERF-SYNTHETIC','event_date',current_date+7,'event_time','12:00','people_count',2)); eid:=e.id;
 IF e.created_by_profile IS DISTINCT FROM 'joao' OR e.updated_by_profile IS DISTINCT FROM 'joao' OR e.created_by<>d1 OR e.updated_by<>d1 THEN RAISE EXCEPTION 'SQL-PERF-04 FAIL'; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.event_history WHERE event_id=eid AND action='created' AND device_id=d1 AND new_data->>'created_by_profile'='joao' AND new_data->>'updated_by_profile'='joao') THEN RAISE EXCEPTION 'SQL-PERF-04 FAIL: history'; END IF;
 INSERT INTO perf_fixture VALUES('event',eid::text); INSERT INTO perf_results VALUES('SQL-PERF-04','creation snapshot, UUID and actual history');
 e:=public.qp_perf_event(d1,'miguel',eid,'{"notes":"PERF edit 1"}', '{"completed":false,"deleted_at":null}');
 IF e.created_by_profile IS DISTINCT FROM 'joao' OR e.updated_by_profile IS DISTINCT FROM 'miguel' THEN RAISE EXCEPTION 'SQL-PERF-05 FAIL'; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.event_history WHERE event_id=eid AND action='updated' AND device_id=d1 AND new_data->>'updated_by_profile'='miguel') THEN RAISE EXCEPTION 'SQL-PERF-05 FAIL: history'; END IF;
 BEGIN PERFORM public.qp_perf_event(d1,'miguel',eid,'{"notes":"PERF stale guard"}','{"completed":true}');
  RAISE EXCEPTION 'SQL-PERF-05 FAIL: stale guard accepted'; EXCEPTION WHEN serialization_failure THEN NULL; END;
 INSERT INTO perf_results VALUES('SQL-PERF-05','editor distinct from creator and stale guard rejected');
 nonce:=e.profile_action_id; e:=public.qp_perf_event(d1,'miguel',eid,'{"notes":"PERF edit 2"}');
 IF e.profile_action_id IS NOT DISTINCT FROM nonce OR e.updated_by_profile IS DISTINCT FROM 'miguel' THEN RAISE EXCEPTION 'SQL-PERF-06 FAIL'; END IF;
 INSERT INTO perf_results VALUES('SQL-PERF-06','successive same-profile operations get distinct nonce');
 e:=public.qp_perf_event(d1,'dores',eid,'{"notes":"PERF edit 3"}');
 IF e.updated_by_profile IS DISTINCT FROM 'dores' OR e.created_by_profile IS DISTINCT FROM 'joao' THEN RAISE EXCEPTION 'SQL-PERF-07 FAIL'; END IF;
 INSERT INTO perf_results VALUES('SQL-PERF-07','switch on same device does not change original actor');
 UPDATE public.events SET notes='PERF legacy',updated_by=d1 WHERE id=eid RETURNING * INTO e;
 IF e.updated_by_profile IS NOT NULL OR e.created_by_profile IS DISTINCT FROM 'joao' THEN RAISE EXCEPTION 'SQL-PERF-08 FAIL'; END IF;
 INSERT INTO public.events(user_id,type,name,event_date,event_time,created_by,updated_by) VALUES(auth.uid(),'takeaway','PERF-LEGACY-INSERT',current_date+7,'12:00',d1,d1) RETURNING * INTO e;
 IF e.created_by_profile IS NOT NULL OR e.updated_by_profile IS NOT NULL OR e.profile_action_id IS NOT NULL THEN RAISE EXCEPTION 'SQL-PERF-08 FAIL: legacy insert'; END IF;
 INSERT INTO perf_results VALUES('SQL-PERF-08','legacy direct INSERT and UPDATE do not inherit authorship');
 e:=public.qp_perf_event(d2,'dores',eid,'{"notes":"PERF device B"}');
 IF e.updated_by<>d2 OR e.updated_by_profile IS DISTINCT FROM 'dores' THEN RAISE EXCEPTION 'SQL-PERF-09 FAIL'; END IF;
 e:=public.qp_perf_event(d1,'pc',eid,'{"notes":"PERF device A"}');
 IF e.updated_by<>d1 OR e.updated_by_profile IS DISTINCT FROM 'pc' THEN RAISE EXCEPTION 'SQL-PERF-09 FAIL'; END IF;
 INSERT INTO perf_results VALUES('SQL-PERF-09','same profile across devices and independent request actors; local persistence needs client QA');
 -- Separate past synthetic takeaway, eligible for the real auto-completion predicate.
 e:=public.qp_perf_event(d1,'carlos',NULL,jsonb_build_object('type','takeaway','name','PERF-AUTO','event_date',(now() AT TIME ZONE 'Europe/Lisbon')::date-1,'event_time','12:00'));
 INSERT INTO perf_fixture VALUES('auto_event',e.id::text);
END $t$;
-- SQL-PERF-13/14: notes, task edits, comments, recipient UUID, legacy read semantics.
DO $t$
DECLARE d1 uuid:=(SELECT v::uuid FROM perf_fixture WHERE k='d1'); d2 uuid:=(SELECT v::uuid FROM perf_fixture WHERE k='d2'); n public.internal_notes%ROWTYPE; c public.internal_note_comments%ROWTYPE;
BEGIN
 n:=public.qp_perf_note(d1,'pc',NULL,jsonb_build_object('kind','task','title','PERF-SYNTHETIC-TASK','content','PERF content','assigned_device_id',d2,'due_at',now()+interval '10 minutes','important',true,'reminder_minutes',15,'reminder_recipient','me','reminder_device_id',d1));
 INSERT INTO perf_fixture VALUES('note',n.id::text);
 IF n.created_by_profile IS DISTINCT FROM 'pc' OR n.reminder_device_id IS DISTINCT FROM d1 OR n.assigned_device_id IS DISTINCT FROM d2 THEN RAISE EXCEPTION 'SQL-PERF-13/14 FAIL'; END IF;
 BEGIN PERFORM public.qp_perf_note(d2,'carlos',n.id,'{"content":"PERF stale"}',n.updated_at-interval '1 second');
  RAISE EXCEPTION 'SQL-PERF-13 FAIL: stale note accepted'; EXCEPTION WHEN serialization_failure THEN NULL; END;
 n:=public.qp_perf_note(d2,'carlos',n.id,'{"content":"PERF update"}',n.updated_at);
 IF n.updated_by_profile IS DISTINCT FROM 'carlos' OR n.created_by_profile IS DISTINCT FROM 'pc' OR n.reminder_device_id IS DISTINCT FROM d1 THEN RAISE EXCEPTION 'SQL-PERF-13/14 FAIL'; END IF;
 c:=public.qp_perf_comment(d1,'dores',n.id,'PERF comment');
 IF c.author_profile IS DISTINCT FROM 'dores' OR c.device_id<>d1 THEN RAISE EXCEPTION 'SQL-PERF-13 FAIL'; END IF;
 INSERT INTO public.internal_note_reads(user_id,note_id,device_id,note_revision) VALUES(auth.uid(),n.id,d2,n.updated_at);
 n:=public.qp_perf_note(d2,'miguel',n.id,'{"completed":true}',n.updated_at);
 IF n.updated_by_profile IS DISTINCT FROM 'miguel' THEN RAISE EXCEPTION 'SQL-PERF-13 FAIL'; END IF;
 n:=public.qp_perf_note(d2,'carlos',n.id,'{"completed":false}',n.updated_at);
 IF n.updated_by_profile IS DISTINCT FROM 'carlos' OR n.reminder_device_id IS DISTINCT FROM d1 THEN RAISE EXCEPTION 'SQL-PERF-13/14 FAIL'; END IF;
 UPDATE public.internal_notes SET content='PERF legacy note edit',updated_by=d1 WHERE id=n.id RETURNING * INTO n;
 IF n.updated_by_profile IS NOT NULL OR n.created_by_profile IS DISTINCT FROM 'pc' THEN RAISE EXCEPTION 'SQL-PERF-13 FAIL: legacy note actor'; END IF;
 INSERT INTO public.internal_note_comments(user_id,note_id,device_id,content) VALUES(auth.uid(),n.id,d2,'PERF legacy comment') RETURNING * INTO c;
 IF c.author_profile IS NOT NULL THEN RAISE EXCEPTION 'SQL-PERF-13 FAIL: legacy comment actor'; END IF;
 INSERT INTO perf_results VALUES('SQL-PERF-13','task creation, edit, comment, read, complete, reopen and legacy writes');
END $t$;
RESET ROLE;
-- SQL-PERF-14: actual task-reminder eligibility on only the fixture. No global worker invocation.
DO $t$
DECLARE nid uuid:=(SELECT v::uuid FROM perf_fixture WHERE k='note'); d1 uuid:=(SELECT v::uuid FROM perf_fixture WHERE k='d1'); d2 uuid:=(SELECT v::uuid FROM perf_fixture WHERE k='d2');
BEGIN
 IF NOT EXISTS(SELECT 1 FROM public.internal_notes WHERE id=nid AND assigned_device_id=d2 AND reminder_device_id=d1 AND reminder_recipient='me')
 OR public.qp_task_reminder_eligible(nid,d1) IS DISTINCT FROM true
 OR public.qp_task_reminder_eligible(nid,d2) IS DISTINCT FROM false THEN RAISE EXCEPTION 'SQL-PERF-14 FAIL'; END IF;
 INSERT INTO perf_results VALUES('SQL-PERF-14','task reminder recipient UUID and actual scoped eligibility; FCM delivery not tested');
END $t$;
-- SQL-PERF-10: process synthetic pending queues only, with wake triggers disabled and locks held.
DO $t$
DECLARE eid uuid:=(SELECT v::uuid FROM perf_fixture WHERE k='event'); nid uuid:=(SELECT v::uuid FROM perf_fixture WHERE k='note'); d1 uuid:=(SELECT v::uuid FROM perf_fixture WHERE k='d1'); d2 uuid:=(SELECT v::uuid FROM perf_fixture WHERE k='d2');
BEGIN
 PERFORM public.generate_event_notifications(); PERFORM public.generate_internal_note_notifications();
 IF NOT EXISTS(SELECT 1 FROM public.notifications WHERE event_id=eid AND device_id=d2 AND type='created' AND details->>'source'='JOÃO' AND body LIKE '%Por: JOÃO%')
 OR NOT EXISTS(SELECT 1 FROM public.notifications WHERE event_id=eid AND device_id=d2 AND type='updated' AND details->>'source'='MIGUEL')
 OR NOT EXISTS(SELECT 1 FROM public.notifications WHERE event_id=eid AND device_id=d2 AND details->>'source'='PERF-LEGACY-A')
 OR NOT EXISTS(SELECT 1 FROM public.notifications WHERE event_id=eid AND device_id=d1 AND details->>'source'='DORES')
 OR NOT EXISTS(SELECT 1 FROM public.notifications WHERE details->>'note_id'=nid::text AND device_id=d2 AND type='note_comment' AND details->>'source'='DORES')
 OR EXISTS(SELECT 1 FROM public.notifications n JOIN public.notification_queue q ON n.deduplication_key='event:'||q.id::text WHERE q.event_id=eid AND n.device_id=q.source_device_id)
 OR EXISTS(SELECT 1 FROM public.notification_queue q JOIN public.devices s ON s.id=q.source_device_id
   LEFT JOIN public.notifications n ON n.deduplication_key='event:'||q.id::text AND n.device_id=CASE WHEN q.source_device_id=d1 THEN d2 ELSE d1 END
   WHERE q.event_id=eid AND (q.status IS DISTINCT FROM 'sent' OR n.id IS NULL
   OR n.details->>'source' IS DISTINCT FROM COALESCE(public.qp_perf_name(q.payload->>'source_profile'),s.name))) THEN RAISE EXCEPTION 'SQL-PERF-10 FAIL'; END IF;
 IF EXISTS(SELECT 1 FROM public.internal_note_notification_jobs j JOIN public.internal_note_history h ON h.id=j.history_id
  JOIN public.devices s ON s.id=h.device_id LEFT JOIN public.notifications n ON n.deduplication_key='internal-note:'||h.id::text AND n.device_id=CASE WHEN h.device_id=d1 THEN d2 ELSE d1 END
  WHERE h.note_id=nid AND (j.processed_at IS NULL OR n.id IS NULL OR n.details->>'source' IS DISTINCT FROM COALESCE(public.qp_perf_name(CASE WHEN h.action='commented' THEN h.new_data->>'author_profile' ELSE h.new_data->>'updated_by_profile' END),s.name))) THEN RAISE EXCEPTION 'SQL-PERF-10 FAIL: note snapshot'; END IF;
 INSERT INTO perf_results VALUES('SQL-PERF-10','actual delayed generator output, per-job source snapshot, fallback, comments and sender exclusion');
END $t$;
-- SQL-PERF-11: scoped equivalent of midnight UPDATE, NOT calling the global auto-completion routine.
SELECT set_config('request.jwt.claim.sub','',true); SELECT set_config('request.jwt.claims','{}',true);
DO $t$
DECLARE eid uuid:=(SELECT v::uuid FROM perf_fixture WHERE k='auto_event'); ds uuid:=(SELECT v::uuid FROM perf_fixture WHERE k='ds'); before_n bigint; changed integer;
BEGIN
 IF md5(pg_get_functiondef('public.qp_auto_complete_events()'::regprocedure))<>'1435a2c6b4e0eef19ca5bfb00b207e8a' THEN RAISE EXCEPTION 'SQL-PERF-11 FAIL: routine changed'; END IF;
 SELECT count(*) INTO before_n FROM public.notification_queue WHERE event_id=eid;
 UPDATE public.events e SET completed=true,auto_completed=true,updated_by=d.id
 FROM public.devices d WHERE e.id=eid AND d.id=ds AND d.user_id=e.user_id AND d.platform='system'
 AND NOT e.completed AND e.deleted_at IS NULL AND NOT e.auto_completion_exempt
 AND e.event_date<(now() AT TIME ZONE 'Europe/Lisbon')::date;
 GET DIAGNOSTICS changed=ROW_COUNT;
 IF changed<>1 THEN RAISE EXCEPTION 'SQL-PERF-11 FAIL: synthetic eligibility'; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.event_history WHERE event_id=eid AND action='auto_completed' AND device_id=ds AND new_data->>'updated_by_profile' IS NULL)
 OR (SELECT count(*) FROM public.notification_queue WHERE event_id=eid)<>before_n THEN RAISE EXCEPTION 'SQL-PERF-11 FAIL'; END IF;
 INSERT INTO perf_results VALUES('SQL-PERF-11','unchanged global routine; equivalent scoped system UPDATE, no human actor or notice');
END $t$;
-- SQL-PERF-12/16: exercise RC.3 on synthetic account and current service only.
SELECT set_config('request.jwt.claim.sub',(SELECT v FROM perf_fixture WHERE k='u'),true);
SELECT set_config('request.jwt.claims',jsonb_build_object('sub',(SELECT v FROM perf_fixture WHERE k='u'),'role','authenticated')::text,true);
SET LOCAL ROLE authenticated;
DO $t$
DECLARE u uuid:=auth.uid(); d uuid:=(SELECT v::uuid FROM perf_fixture WHERE k='d1'); dt date:=(clock_timestamp() AT TIME ZONE 'Europe/Lisbon')::date; svc text; g uuid; rev bigint; occ uuid; eid uuid; e public.events%ROWTYPE; n bigint;
BEGIN
 svc:=CASE WHEN (clock_timestamp() AT TIME ZONE 'Europe/Lisbon')::time<TIME '15:00' THEN 'lunch' ELSE 'dinner' END;
 -- RC.3 requires an open service. After 22:00 the trial must be rescheduled or use a controlled isolated clock.
 IF (clock_timestamp() AT TIME ZONE 'Europe/Lisbon')::time>=TIME '22:00' THEN RAISE EXCEPTION 'SQL-PERF-16 BLOCKED: service closed'; END IF;
 SELECT count(*) INTO n FROM public.events WHERE user_id=u;
 PERFORM public.qp_b63_occupy(dt,svc,NULL,1,NULL,d);
 SELECT l.revision,g0.id,o.id INTO STRICT rev,g,occ FROM public.table_layouts l JOIN public.table_groups g0 ON g0.layout_id=l.id JOIN public.table_occupancy o ON o.group_id=g0.id WHERE l.user_id=u AND l.service_date=dt AND l.service=svc AND g0.table_number=1 AND o.event_id IS NULL AND o.released_at IS NULL AND o.event_snapshot->>'source'='walk_in';
 PERFORM public.qp_b6_release(dt,svc,g,rev,occ,d);
 IF (SELECT count(*) FROM public.events WHERE user_id=u)<>n OR NOT EXISTS(SELECT 1 FROM public.table_occupancy WHERE id=occ AND event_id IS NULL AND released_at IS NOT NULL) THEN RAISE EXCEPTION 'SQL-PERF-16 FAIL'; END IF;
 INSERT INTO perf_results VALUES('SQL-PERF-16','actual legacy walk-in and release, no fabricated event');
 -- Create a profiled synthetic reservation assigned to the current managed layout.
 -- Its displayed number will be changed by the existing layout RPC in SQL-PERF-12.
 SELECT id INTO STRICT g FROM public.table_groups WHERE user_id=u AND layout_id=(SELECT id FROM public.table_layouts WHERE user_id=u AND service_date=dt AND service=svc) AND table_number=2;
 e:=public.qp_perf_event(d,'joao',NULL,jsonb_build_object('type','reserva','name','PERF-TECH','event_date',dt,'event_time',CASE svc WHEN 'lunch' THEN '12:00' ELSE '19:00' END,'people_count',2,'table_number',2,'table_group_id',g));
 INSERT INTO perf_fixture VALUES('technical_event',e.id::text);
END $t$;
RESET ROLE;
-- Actual layout renumber via existing qp_b5_save: swap displayed numbers 2 and 3, preserving geometry.
SELECT set_config('request.jwt.claim.sub',(SELECT v FROM perf_fixture WHERE k='u'),true);
SELECT set_config('request.jwt.claims',jsonb_build_object('sub',(SELECT v FROM perf_fixture WHERE k='u'),'role','authenticated')::text,true);
INSERT INTO perf_fixture SELECT 'technical_queue_before',count(*)::text FROM public.notification_queue WHERE event_id=(SELECT v::uuid FROM perf_fixture WHERE k='technical_event');
SET LOCAL ROLE authenticated;
DO $t$
DECLARE u uuid:=auth.uid(); d uuid:=(SELECT v::uuid FROM perf_fixture WHERE k='d1'); eid uuid:=(SELECT v::uuid FROM perf_fixture WHERE k='technical_event'); l public.table_layouts%ROWTYPE; members jsonb;
BEGIN
 SELECT lay.* INTO STRICT l FROM public.events e JOIN public.table_groups g ON g.id=e.table_group_id JOIN public.table_layouts lay ON lay.id=g.layout_id WHERE e.id=eid;
 SELECT jsonb_agg(jsonb_build_object('group_id',g.id,'number',CASE g.table_number WHEN 2 THEN 3 WHEN 3 THEN 2 ELSE g.table_number END,'unit_id',m.unit_id,'x',m.x,'y',m.y,'rotation',m.rotation)) INTO members
 FROM public.table_group_members m JOIN public.table_groups g ON g.id=m.group_id AND g.user_id=m.user_id WHERE m.layout_id=l.id AND g.retired_at IS NULL;
 PERFORM public.qp_b5_save(l.service_date,l.service,d,l.revision,members,'move');
 IF NOT EXISTS(SELECT 1 FROM public.events WHERE id=eid AND table_number=3 AND created_by_profile='joao' AND updated_by_profile IS NULL) THEN RAISE EXCEPTION 'SQL-PERF-12 FAIL'; END IF;
END $t$;
RESET ROLE;
DO $t$
BEGIN
 IF (SELECT count(*) FROM public.notification_queue WHERE event_id=(SELECT v::uuid FROM perf_fixture WHERE k='technical_event')) IS DISTINCT FROM (SELECT v::bigint FROM perf_fixture WHERE k='technical_queue_before') THEN RAISE EXCEPTION 'SQL-PERF-12 FAIL: spurious action notice'; END IF;
 INSERT INTO perf_results VALUES('SQL-PERF-12','actual layout renumber under authenticated, no false action notification or human author');
END $t$;
-- SQL-PERF-15: hashes of original rows, excluding additive columns, excluding only synthetic owner(s).
DO $t$
DECLARE u uuid:=(SELECT v::uuid FROM perf_fixture WHERE k='u'); other uuid:=(SELECT v::uuid FROM perf_fixture WHERE k='other'); r record;
BEGIN
 FOR r IN SELECT * FROM (
 SELECT 'events' k,md5(coalesce(jsonb_agg(to_jsonb(e)-ARRAY['created_by_profile','updated_by_profile','profile_action_id'] ORDER BY id)::text,'[]')) v FROM public.events e WHERE user_id NOT IN (u,other)
 UNION ALL SELECT 'notes',md5(coalesce(jsonb_agg(to_jsonb(n)-ARRAY['created_by_profile','updated_by_profile','profile_action_id'] ORDER BY id)::text,'[]')) FROM public.internal_notes n WHERE user_id NOT IN (u,other)
 UNION ALL SELECT 'comments',md5(coalesce(jsonb_agg(to_jsonb(c)-'author_profile' ORDER BY id)::text,'[]')) FROM public.internal_note_comments c WHERE user_id NOT IN (u,other)
 UNION ALL SELECT 'event_history',md5(coalesce(jsonb_agg(to_jsonb(h) ORDER BY id)::text,'[]')) FROM public.event_history h WHERE user_id NOT IN (u,other)
 UNION ALL SELECT 'note_history',md5(coalesce(jsonb_agg(to_jsonb(h) ORDER BY id)::text,'[]')) FROM public.internal_note_history h WHERE user_id NOT IN (u,other)
 UNION ALL SELECT 'devices',md5(coalesce(jsonb_agg(to_jsonb(d) ORDER BY id)::text,'[]')) FROM public.devices d WHERE user_id NOT IN (u,other)
 ) x LOOP IF r.v IS DISTINCT FROM (SELECT v FROM perf_baseline WHERE k=r.k) THEN RAISE EXCEPTION 'SQL-PERF-15 FAIL: %',r.k; END IF; END LOOP;
 INSERT INTO perf_results VALUES('SQL-PERF-15','original row hashes unchanged in six scoped tables');
END $t$;
-- SQL-PERF-17: actual role grants and isolation under authenticated foreign account.
SELECT set_config('request.jwt.claim.sub',(SELECT v FROM perf_fixture WHERE k='other'),true);
SELECT set_config('request.jwt.claims',jsonb_build_object('sub',(SELECT v FROM perf_fixture WHERE k='other'),'role','authenticated')::text,true);
SET LOCAL ROLE authenticated;
DO $t$
DECLARE d uuid:=(SELECT v::uuid FROM perf_fixture WHERE k='foreign_device'); eid uuid:=(SELECT v::uuid FROM perf_fixture WHERE k='event'); nid uuid:=(SELECT v::uuid FROM perf_fixture WHERE k='note');
BEGIN
 IF EXISTS(SELECT 1 FROM public.events WHERE id=eid) OR EXISTS(SELECT 1 FROM public.internal_notes WHERE id=nid) THEN RAISE EXCEPTION 'SQL-PERF-17 FAIL: cross-account read'; END IF;
 BEGIN PERFORM public.qp_perf_event(d,'pc',eid,'{"notes":"invalid cross-account"}'); RAISE EXCEPTION 'SQL-PERF-17 FAIL: cross-account write'; EXCEPTION WHEN serialization_failure THEN NULL; END;
 BEGIN PERFORM public.qp_perf_note(d,'pc',nid,'{"content":"invalid cross-account"}',now()); RAISE EXCEPTION 'SQL-PERF-17 FAIL: cross-account note write'; EXCEPTION WHEN serialization_failure THEN NULL; END;
 BEGIN
  PERFORM public.qp_perf_comment(d,'pc',nid,'PERF foreign comment');
  RAISE EXCEPTION 'SQL-PERF-17 FAIL: cross-account comment' USING ERRCODE='QP017';
 EXCEPTION WHEN insufficient_privilege THEN NULL;
 WHEN raise_exception THEN
  IF SQLERRM IS DISTINCT FROM 'Nota ou dispositivo inválido' THEN RAISE; END IF;
 END;
 IF has_function_privilege('anon','public.qp_perf_event(uuid,text,uuid,jsonb,jsonb)','EXECUTE') OR has_function_privilege('anon','public.qp_perf_note(uuid,text,uuid,jsonb,timestamptz)','EXECUTE') OR has_function_privilege('anon','public.qp_perf_comment(uuid,text,uuid,text)','EXECUTE') THEN RAISE EXCEPTION 'SQL-PERF-17 FAIL: anon grant'; END IF;
END $t$;
RESET ROLE;
SELECT set_config('request.jwt.claim.sub','',true); SELECT set_config('request.jwt.claims','{}',true);
SET LOCAL ROLE anon;
DO $t$
BEGIN
 BEGIN
  PERFORM public.qp_perf_event('00000000-0000-0000-0000-000000000001'::uuid,'pc',NULL,'{"name":"PERF denied"}');
  RAISE EXCEPTION 'SQL-PERF-17 FAIL: anonymous call accepted';
 EXCEPTION WHEN insufficient_privilege THEN NULL; END;
END $t$;
RESET ROLE;
DO $t$
BEGIN
 IF EXISTS(SELECT 1 FROM (VALUES ('public.qp_perf_event(uuid,text,uuid,jsonb,jsonb)'),('public.qp_perf_note(uuid,text,uuid,jsonb,timestamptz)'),('public.qp_perf_comment(uuid,text,uuid,text)')) f(sig)
 WHERE NOT has_function_privilege('authenticated',to_regprocedure(sig),'EXECUTE') OR has_function_privilege('anon',to_regprocedure(sig),'EXECUTE') OR has_function_privilege('service_role',to_regprocedure(sig),'EXECUTE'))
 OR has_table_privilege('authenticated','qp_tables_b5_private.perf_rc4_original_functions','SELECT') OR has_table_privilege('anon','qp_tables_b5_private.perf_rc4_original_functions','SELECT') OR has_table_privilege('service_role','qp_tables_b5_private.perf_rc4_original_functions','SELECT') THEN RAISE EXCEPTION 'SQL-PERF-17 FAIL: new ACL'; END IF;
 INSERT INTO perf_results VALUES('SQL-PERF-17','RLS cross-account read/write/comment denial, actual anonymous RPC denial and new ACL');
END $t$;
SELECT set_config('request.jwt.claim.sub',(SELECT v FROM perf_fixture WHERE k='u'),true);
SELECT set_config('request.jwt.claims',jsonb_build_object('sub',(SELECT v FROM perf_fixture WHERE k='u'),'role','authenticated')::text,true);
SET LOCAL ROLE authenticated;
DO $t$
DECLARE eid uuid:=(SELECT v::uuid FROM perf_fixture WHERE k='technical_event'); d uuid:=(SELECT v::uuid FROM perf_fixture WHERE k='d1'); e public.events%ROWTYPE; before_row jsonb;
BEGIN
 e:=public.qp_perf_event(d,'carlos',eid,'{"notes":"PERF scope"}');
 UPDATE public.events SET notes='PERF direct after RPC',updated_by=d WHERE id=eid RETURNING * INTO e;
 IF e.updated_by_profile IS NOT NULL THEN RAISE EXCEPTION 'SQL-PERF-18 FAIL'; END IF;
 UPDATE public.events SET updated_by_profile='miguel',notes='PERF nonce not changed',updated_by=d WHERE id=eid RETURNING * INTO e;
 IF e.updated_by_profile IS NOT NULL THEN RAISE EXCEPTION 'SQL-PERF-18 FAIL: unchanged nonce accepted'; END IF;
 INSERT INTO perf_results VALUES('SQL-PERF-18','no actor leaks into later direct operation in same transaction');
 SELECT to_jsonb(x) INTO before_row FROM public.events x WHERE id=eid;
 BEGIN
  e:=public.qp_perf_event(d,'joao',eid,'{"notes":"PERF rollback sentinel"}');
  IF e.updated_by_profile IS DISTINCT FROM 'joao' OR e.notes IS DISTINCT FROM 'PERF rollback sentinel' THEN RAISE EXCEPTION 'SQL-PERF-19 FAIL: mutation not observed'; END IF;
  RAISE EXCEPTION 'PERF_ROLLBACK_SENTINEL' USING ERRCODE='QP019';
 EXCEPTION WHEN SQLSTATE 'QP019' THEN NULL; END;
 IF (SELECT to_jsonb(x) FROM public.events x WHERE id=eid) IS DISTINCT FROM before_row THEN RAISE EXCEPTION 'SQL-PERF-19 FAIL'; END IF;
 INSERT INTO perf_results VALUES('SQL-PERF-19','PENDING_POST_ROLLBACK: nested rollback verified; complete only after comparing pre/post data and structures');
END $t$;
RESET ROLE;
DO $t$
DECLARE h text; result_detail text;
BEGIN
 IF to_regclass('supabase_migrations.schema_migrations') IS NULL THEN
  IF (SELECT v FROM perf_baseline WHERE k='migrations')<>'NOT_PRESENT_IN_CLONE' THEN RAISE EXCEPTION 'SQL-PERF-20 FAIL'; END IF;
  result_detail:='NOT_PRESENT_IN_CLONE: must separately verify on operational TEST read-only';
 ELSE
  SELECT md5(coalesce(jsonb_agg(to_jsonb(m) ORDER BY version)::text,'[]')) INTO h FROM supabase_migrations.schema_migrations m;
  IF h IS DISTINCT FROM (SELECT v FROM perf_baseline WHERE k='migrations') THEN RAISE EXCEPTION 'SQL-PERF-20 FAIL'; END IF;
  result_detail:='migration registry unchanged within trial';
 END IF;
 INSERT INTO perf_results VALUES('SQL-PERF-20',result_detail);
 IF (SELECT count(*) FROM perf_results)<>20 THEN RAISE EXCEPTION 'QP_PERF_INCOMPLETE_TEST_MATRIX'; END IF;
END $t$;
SELECT id,CASE WHEN detail LIKE 'NOT_PRESENT_IN_CLONE:%' THEN 'BLOCKED' WHEN detail LIKE 'PENDING_POST_ROLLBACK:%' THEN 'PARTIAL' ELSE 'PASS' END AS status,detail FROM perf_results ORDER BY id;
-- REQUIRED: revert entire installation, fixture rows, auth claims, queues and trigger toggles.
ROLLBACK;
-- Read-only post-rollback structural checks. Any error is NO-GO; do not rerun blindly.
DO $post$
BEGIN
 IF to_regclass('qp_tables_b5_private.perf_rc4_original_functions') IS NOT NULL
 OR EXISTS(SELECT 1 FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace WHERE n.nspname='public' AND p.proname IN ('qp_perf_name','qp_perf_normalize_actor','qp_perf_comment_actor','qp_perf_require_actor','qp_perf_event','qp_perf_note','qp_perf_comment'))
 OR EXISTS(SELECT 1 FROM information_schema.columns WHERE table_schema='public' AND ((table_name IN ('events','internal_notes') AND column_name IN ('created_by_profile','updated_by_profile','profile_action_id')) OR (table_name='internal_note_comments' AND column_name='author_profile')))
 OR EXISTS(SELECT 1 FROM pg_trigger WHERE NOT tgisinternal AND tgname IN ('zzz_qp_perf_actor','qp_00_perf_comment'))
 OR md5(pg_get_functiondef('public.log_event_changes()'::regprocedure))<>'866fd227743187bd964fd4bac17cad7a'
 OR md5(pg_get_functiondef('public.generate_event_notifications()'::regprocedure))<>'6082a53f94ab25741d9ced93b517e782'
 OR md5(pg_get_functiondef('public.qp_enrich_notice()'::regprocedure))<>'00da6fdad6c9e7a2b9144c8586356d47'
 OR md5(pg_get_functiondef('public.generate_internal_note_notifications()'::regprocedure))<>'3b95c85f43b1d682cf092c6c4bb21cbe'
 OR (SELECT count(*) FROM pg_trigger WHERE NOT tgisinternal AND tgenabled='O' AND ((tgrelid='public.notification_queue'::regclass AND tgname='qp_wake_notification_worker') OR (tgrelid='public.internal_note_notification_jobs'::regclass AND tgname='qp_wake_note_worker')))<>2 THEN
  RAISE EXCEPTION 'QP_PERF_OUTER_ROLLBACK_FAIL'; END IF;
END $post$;
SELECT 'OUTER_ROLLBACK_STRUCTURE' AS id,'PASS' AS status;
-- SQL-PERF-19 remains PARTIAL until external comparison of baseline snapshots completes.
-- Execute RC4_PERF_baseline_readonly.sql again in the same isolated clone and compare results.
