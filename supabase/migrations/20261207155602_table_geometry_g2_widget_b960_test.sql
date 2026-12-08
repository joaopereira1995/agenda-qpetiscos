-- v0.12.1 B960 Rev.2 TEST only; source blob b5807c692c436083f4c7e5d04a816bdc1f214529.
-- Installation envelope: transaction provided by migration executor; no independent COMMIT.

SET LOCAL lock_timeout='3s';
SET LOCAL statement_timeout='60s';
DO $test_gate$ BEGIN
 IF current_user<>'postgres' OR auth.uid() IS NOT NULL OR to_regclass('supabase_migrations.schema_migrations') IS NULL OR NOT EXISTS(SELECT 1 FROM supabase_migrations.schema_migrations WHERE version='20261206124633') OR to_regnamespace('qp_tables_b5_private') IS NULL OR to_regprocedure('public.qp_g2_init(date,text,uuid)') IS NOT NULL THEN RAISE EXCEPTION 'QP_B960_TEST_GATE'; END IF;
END $test_gate$;
LOCK TABLE public.devices,public.event_history,public.events,public.internal_note_comments,public.internal_note_history,public.internal_note_notification_jobs,public.internal_note_reads,public.internal_notes,public.notification_deliveries,public.notification_preferences,public.notification_queue,public.notifications,public.table_group_members,public.table_groups,public.table_history,public.table_layouts,public.table_occupancy,public.table_units,qp_tables_b5_private.b61_original_functions,qp_tables_b5_private.b6_original_functions,qp_tables_b5_private.original_functions,qp_tables_b5_private.perf_rc4_original_functions IN SHARE ROW EXCLUSIVE MODE;
CREATE TEMP TABLE qp_b960_preserve(schema_name text,table_name text,n bigint,h text,rls boolean,acl text,PRIMARY KEY(schema_name,table_name)) ON COMMIT DROP;
CREATE TEMP TABLE qp_b960_cron(h text) ON COMMIT DROP;
INSERT INTO pg_temp.qp_b960_cron SELECT md5(coalesce(string_agg(md5(to_jsonb(j)::text),',' ORDER BY jobid),'')) FROM cron.job j;
DO $inventory$
DECLARE r record; n bigint; h text;
BEGIN
 FOR r IN SELECT ns.nspname,c.relname,c.relrowsecurity,c.relacl::text acl FROM pg_class c JOIN pg_namespace ns ON ns.oid=c.relnamespace WHERE ns.nspname IN ('public','qp_tables_b5_private') AND c.relkind='r' ORDER BY 1,2 LOOP
  EXECUTE format('SELECT count(*),md5(coalesce(string_agg(md5((to_jsonb(t)-''geometry_version'')::text),'','' ORDER BY md5((to_jsonb(t)-''geometry_version'')::text)),'''')) FROM %I.%I t',r.nspname,r.relname) INTO n,h;
  INSERT INTO pg_temp.qp_b960_preserve VALUES(r.nspname,r.relname,n,h,r.relrowsecurity,r.acl);
 END LOOP;
 IF (SELECT count(*) FROM pg_temp.qp_b960_preserve)<>22 THEN RAISE EXCEPTION 'QP_B960_INVENTORY_DRIFT'; END IF;
END $inventory$;

CREATE TEMP TABLE g2_before AS SELECT 'layouts' k,count(*) n,md5(coalesce(string_agg(md5((to_jsonb(t)-'geometry_version')::text),',' ORDER BY id),'')) h FROM public.table_layouts t UNION ALL SELECT 'events',count(*),md5(coalesce(string_agg(md5(to_jsonb(t)::text),',' ORDER BY id),'')) FROM public.events t UNION ALL SELECT 'members',count(*),md5(coalesce(string_agg(md5(to_jsonb(t)::text),',' ORDER BY layout_id,unit_id),'')) FROM public.table_group_members t UNION ALL SELECT 'occupancy',count(*),md5(coalesce(string_agg(md5(to_jsonb(t)::text),',' ORDER BY id),'')) FROM public.table_occupancy t UNION ALL SELECT 'units',count(*),md5(coalesce(string_agg(md5(to_jsonb(t)::text),',' ORDER BY user_id,unit_id),'')) FROM public.table_units t;

SET LOCAL lock_timeout='3s';
SET LOCAL statement_timeout='60s';
DO $gate$ BEGIN
 IF current_user<>'postgres' OR auth.uid() IS NOT NULL OR to_regclass('supabase_migrations.schema_migrations') IS NULL OR NOT EXISTS(SELECT 1 FROM supabase_migrations.schema_migrations WHERE version='20261206124633') THEN RAISE EXCEPTION 'QP_G2_TEST_BASELINE'; END IF;
 IF EXISTS(SELECT 1 FROM information_schema.columns WHERE table_schema='public' AND table_name='table_layouts' AND column_name='geometry_version') THEN RAISE EXCEPTION 'QP_G2_ALREADY_PRESENT'; END IF;
 IF md5(pg_get_functiondef('public.qp_b5_read(date,text)'::regprocedure))<>'aad9a9fcabd09a8b0b12c2169833d668' OR md5(pg_get_functiondef('qp_tables_b5_private.save_layout(date,text,uuid,bigint,jsonb,text)'::regprocedure))<>'baac2e9d22b4d8174430995e4772fd55' OR md5(pg_get_functiondef('qp_tables_b5_private.init_layout(date,text,uuid)'::regprocedure))<>'6c2861c08cdd40f7553c1f341365c2d0' OR md5(pg_get_functiondef('qp_tables_b5_private.b63_occupy(date,text,uuid,integer,bigint,uuid)'::regprocedure))<>'109254f6074c89a0b2b8465e3b2782ef' OR md5(pg_get_functiondef('public.qp_b6_read(date,text)'::regprocedure))<>'00d45aaa18f27869f450d14e77e946ae' THEN RAISE EXCEPTION 'QP_G2_DEFINITION_DRIFT'; END IF;
END $gate$;
ALTER TABLE public.table_layouts ADD COLUMN geometry_version integer NOT NULL DEFAULT 1 CHECK(geometry_version IN (1,2));
-- Old clients retain G1 creation. New clients opt in to G2 through dedicated RPCs.
CREATE FUNCTION qp_tables_b5_private.geometry_units(v integer)
RETURNS TABLE(unit_id text,x integer,y integer,w integer,h integer,n integer)
LANGUAGE sql IMMUTABLE STRICT SET search_path='' AS $units$
 SELECT * FROM qp_tables_b5_private.original_units() WHERE v=1
 UNION ALL SELECT * FROM (VALUES
 ('a',156,40,46,46,1),('b',156,86,46,46,1),('2',10,58,92,46,2),('3',10,145,92,46,3),
 ('4',36,226,46,92,4),('5',10,358,92,46,5),('6',38,436,46,46,6),('7',145,423,46,92,7),('8',239,230,46,46,8)
 ) AS u(unit_id,x,y,w,h,n) WHERE v=2
$units$;
REVOKE ALL ON FUNCTION qp_tables_b5_private.geometry_units(integer) FROM PUBLIC,anon,authenticated;
DO $patch$
DECLARE s text;
BEGIN
 s:=pg_get_functiondef('public.qp_b5_read(date,text)'::regprocedure);
 s:=replace(s,'''closed_at'',l.closed_at,''groups''','''closed_at'',l.closed_at,''geometry_version'',l.geometry_version,''groups''');
 s:=replace(s,'THEN u.h ELSE u.w END','THEN (CASE WHEN l.geometry_version=2 AND u.unit_id=''4'' THEN 92 ELSE u.h END) ELSE u.w END');
 s:=replace(s,'THEN u.w ELSE u.h END','THEN u.w ELSE (CASE WHEN l.geometry_version=2 AND u.unit_id=''4'' THEN 92 ELSE u.h END) END');
 IF position('geometry_version' IN s)=0 OR (length(s)-length(replace(s,'l.geometry_version=2','')))/length('l.geometry_version=2')<>2 THEN RAISE EXCEPTION 'QP_G2_READ_PATCH'; END IF;
 EXECUTE s;
 s:=pg_get_functiondef('qp_tables_b5_private.save_layout(date,text,uuid,bigint,jsonb,text)'::regprocedure);
 IF (length(s)-length(replace(s,'qp_tables_b5_private.original_units()','')))/length('qp_tables_b5_private.original_units()')<>2 THEN RAISE EXCEPTION 'QP_G2_SAVE_PATCH'; END IF;
 s:=replace(s,'qp_tables_b5_private.original_units()','qp_tables_b5_private.geometry_units(l.geometry_version)');
 s:=replace(s,'y NOT BETWEEN 40 AND 480','y NOT BETWEEN 40 AND (CASE WHEN l.geometry_version=2 THEN 515 ELSE 480 END)');
 s:=replace(s,'y+h>480 OR (x+w>240 AND y+h>94)','y+h>(CASE WHEN l.geometry_version=2 THEN 515 ELSE 480 END) OR (x+w>(CASE WHEN l.geometry_version=2 THEN 285 ELSE 240 END) AND y+h>94)');
 EXECUTE s;
 s:=pg_get_functiondef('qp_tables_b5_private.init_layout(date,text,uuid)'::regprocedure);
 s:=replace(s,'FUNCTION qp_tables_b5_private.init_layout(','FUNCTION qp_tables_b5_private.init_layout_g2(');
 s:=replace(s,'INSERT INTO public.table_layouts(user_id,service_date,service) VALUES(u,p_date,p_service)','INSERT INTO public.table_layouts(user_id,service_date,service,geometry_version) VALUES(u,p_date,p_service,2)');
 s:=replace(s,'SELECT DISTINCT n FROM qp_tables_b5_private.original_units()','SELECT DISTINCT n FROM qp_tables_b5_private.geometry_units(2)');
 s:=replace(s,'FROM qp_tables_b5_private.original_units() o WHERE o.n=g.n','FROM qp_tables_b5_private.geometry_units(2) o WHERE o.n=g.n');
 IF position('init_layout_g2' IN s)=0 OR position('geometry_version' IN s)=0 OR (length(s)-length(replace(s,'geometry_units(2)','')))/length('geometry_units(2)')<>2 THEN RAISE EXCEPTION 'QP_G2_INIT_PATCH'; END IF;
 EXECUTE s;
 s:=pg_get_functiondef('qp_tables_b5_private.b63_occupy(date,text,uuid,integer,bigint,uuid)'::regprocedure);
 s:=replace(s,'FUNCTION qp_tables_b5_private.b63_occupy(','FUNCTION qp_tables_b5_private.b63_occupy_g2(');
 s:=replace(s,'qp_tables_b5_private.init_layout(p_date,p_service,p_device)','qp_tables_b5_private.init_layout_g2(p_date,p_service,p_device)');
 IF position('b63_occupy_g2' IN s)=0 OR position('init_layout_g2' IN s)=0 THEN RAISE EXCEPTION 'QP_G2_OCCUPY_PATCH'; END IF;
 EXECUTE s;
 -- Expose only the event revision required for guarded arrival.
 s:=pg_get_functiondef('public.qp_b6_read(date,text)'::regprocedure);
 s:=replace(s,'''people'',e.people_count','''people'',e.people_count,''updated_at'',e.updated_at,''service_status'',e.service_status');
 IF position('''updated_at'',e.updated_at' IN s)=0 THEN RAISE EXCEPTION 'QP_G2_PENDING_PATCH'; END IF;
 EXECUTE s;
END $patch$;
REVOKE ALL ON FUNCTION qp_tables_b5_private.init_layout_g2(date,text,uuid),qp_tables_b5_private.b63_occupy_g2(date,text,uuid,integer,bigint,uuid) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION qp_tables_b5_private.init_layout_g2(date,text,uuid),qp_tables_b5_private.b63_occupy_g2(date,text,uuid,integer,bigint,uuid) TO authenticated;
CREATE FUNCTION public.qp_g2_init(p_date date,p_service text,p_device uuid) RETURNS jsonb
LANGUAGE sql SECURITY INVOKER SET search_path='' AS $f$ SELECT qp_tables_b5_private.init_layout_g2(p_date,p_service,p_device) $f$;
CREATE FUNCTION public.qp_g2_occupy(p_date date,p_service text,p_group uuid,p_number integer,p_expected_revision bigint,p_device uuid) RETURNS jsonb
LANGUAGE sql SECURITY INVOKER SET search_path='' AS $f$ SELECT qp_tables_b5_private.b63_occupy_g2(p_date,p_service,p_group,p_number,p_expected_revision,p_device) $f$;
REVOKE ALL ON FUNCTION public.qp_g2_init(date,text,uuid),public.qp_g2_occupy(date,text,uuid,integer,bigint,uuid) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.qp_g2_init(date,text,uuid),public.qp_g2_occupy(date,text,uuid,integer,bigint,uuid) TO authenticated;

DO $verify$ DECLARE n int; BEGIN
 IF (SELECT count(*) FROM public.table_layouts WHERE geometry_version<>1)<>0 THEN RAISE EXCEPTION 'QP_EXISTING_GEOMETRY_CHANGED'; END IF;
 IF (SELECT count(*) FROM qp_tables_b5_private.geometry_units(2))<>9 OR (SELECT h FROM qp_tables_b5_private.geometry_units(2) WHERE unit_id='4')<>92 OR (SELECT h FROM qp_tables_b5_private.geometry_units(1) WHERE unit_id='4')<>108 OR (SELECT x FROM qp_tables_b5_private.geometry_units(2) WHERE unit_id='5')<>10 THEN RAISE EXCEPTION 'QP_G2_CATALOG'; END IF;
 IF has_function_privilege('anon','public.qp_g2_init(date,text,uuid)','EXECUTE') OR has_function_privilege('anon','public.qp_g2_occupy(date,text,uuid,integer,bigint,uuid)','EXECUTE') OR has_function_privilege('authenticated','qp_tables_b5_private.geometry_units(integer)','EXECUTE') THEN RAISE EXCEPTION 'QP_G2_ACL'; END IF;
 IF EXISTS(SELECT 1 FROM qp_tables_b5_private.geometry_units(2) a JOIN qp_tables_b5_private.geometry_units(2) b ON a.unit_id<b.unit_id AND a.x<b.x+b.w AND a.x+a.w>b.x AND a.y<b.y+b.h AND a.y+a.h>b.y) THEN RAISE EXCEPTION 'QP_G2_OVERLAP'; END IF;
 SELECT count(*) INTO n FROM (SELECT 'layouts' k,count(*) n,md5(coalesce(string_agg(md5((to_jsonb(t)-'geometry_version')::text),',' ORDER BY id),'')) h FROM public.table_layouts t UNION ALL SELECT 'events',count(*),md5(coalesce(string_agg(md5(to_jsonb(t)::text),',' ORDER BY id),'')) FROM public.events t UNION ALL SELECT 'members',count(*),md5(coalesce(string_agg(md5(to_jsonb(t)::text),',' ORDER BY layout_id,unit_id),'')) FROM public.table_group_members t UNION ALL SELECT 'occupancy',count(*),md5(coalesce(string_agg(md5(to_jsonb(t)::text),',' ORDER BY id),'')) FROM public.table_occupancy t UNION ALL SELECT 'units',count(*),md5(coalesce(string_agg(md5(to_jsonb(t)::text),',' ORDER BY user_id,unit_id),'')) FROM public.table_units t) q JOIN pg_temp.g2_before b USING(k,n,h);
 IF n<>5 THEN RAISE EXCEPTION 'QP_G2_PRESERVATION'; END IF;
END $verify$;
SELECT 'G2_SCHEMA_TRIAL_PASS' AS result,5 AS preserved_tables,9 AS components;

CREATE FUNCTION public.qp_g2_arrive(p_date date,p_service text,p_group uuid,p_number integer,p_expected_revision bigint,p_event uuid,p_event_updated_at timestamptz,p_device uuid,p_profile text)
RETURNS jsonb LANGUAGE plpgsql SECURITY INVOKER SET search_path='' AS $arrive$
DECLARE u uuid:=public.qp_perf_require_actor(p_device,p_profile); e public.events%ROWTYPE; lay public.table_layouts%ROWTYPE; gid uuid; outrow public.events%ROWTYPE; answer jsonb; t timestamptz:=clock_timestamp();
BEGIN
 IF p_date IS DISTINCT FROM (t AT TIME ZONE 'Europe/Lisbon')::date OR p_service IS DISTINCT FROM (CASE WHEN (t AT TIME ZONE 'Europe/Lisbon')::time<TIME '15:00' THEN 'lunch' ELSE 'dinner' END) OR (t AT TIME ZONE 'Europe/Lisbon')::time>=TIME '22:00' THEN RAISE EXCEPTION 'QP_SERVICE_CLOSED' USING ERRCODE='23514'; END IF;
 IF p_number IS NULL OR p_number<1 OR p_event IS NULL OR p_event_updated_at IS NULL OR ((p_group IS NULL) IS DISTINCT FROM (p_expected_revision IS NULL)) THEN RAISE EXCEPTION 'QP_INVALID_OCCUPATION' USING ERRCODE='22023'; END IF;
 IF NOT pg_try_advisory_xact_lock(hashtextextended('qp_tables_b5:'||u::text,0)) THEN RAISE EXCEPTION 'QP_LAYOUT_CONFLICT' USING ERRCODE='40001'; END IF;
 SELECT * INTO e FROM public.events WHERE user_id=u AND id=p_event;
 IF NOT FOUND OR e.type<>'reserva' OR e.completed OR e.deleted_at IS NOT NULL OR e.event_date<>p_date OR (CASE WHEN e.event_time<TIME '15:00' THEN 'lunch' ELSE 'dinner' END)<>p_service OR e.table_number IS DISTINCT FROM p_number OR e.table_group_id IS DISTINCT FROM p_group OR e.updated_at IS DISTINCT FROM p_event_updated_at THEN RAISE EXCEPTION 'QP_PERF_EVENT_CONFLICT' USING ERRCODE='40001'; END IF;
 SELECT * INTO lay FROM public.table_layouts WHERE user_id=u AND service_date=p_date AND service=p_service;
 IF NOT FOUND THEN
  IF p_group IS NOT NULL OR p_expected_revision IS NOT NULL THEN RAISE EXCEPTION 'QP_LAYOUT_CONFLICT' USING ERRCODE='40001'; END IF;
  PERFORM public.qp_g2_init(p_date,p_service,p_device);
  SELECT * INTO STRICT lay FROM public.table_layouts WHERE user_id=u AND service_date=p_date AND service=p_service;
  SELECT * INTO STRICT e FROM public.events WHERE user_id=u AND id=p_event;
 ELSE
  IF p_expected_revision IS DISTINCT FROM lay.revision OR p_group IS NULL THEN RAISE EXCEPTION 'QP_LAYOUT_CONFLICT' USING ERRCODE='40001'; END IF;
 END IF;
 SELECT id INTO gid FROM public.table_groups WHERE layout_id=lay.id AND user_id=u AND table_number=p_number AND retired_at IS NULL;
 IF lay.closed_at IS NOT NULL OR gid IS NULL OR e.table_group_id IS DISTINCT FROM gid OR EXISTS(SELECT 1 FROM public.table_occupancy WHERE user_id=u AND group_id=gid AND released_at IS NULL) THEN RAISE EXCEPTION 'QP_RESERVED_GROUP_PROTECTED' USING ERRCODE='23514'; END IF;
 IF e.id IS DISTINCT FROM (SELECT id FROM public.events WHERE user_id=u AND table_group_id=gid AND type='reserva' AND NOT completed AND deleted_at IS NULL ORDER BY event_time,id LIMIT 1) THEN RAISE EXCEPTION 'QP_PERF_EVENT_CONFLICT' USING ERRCODE='40001'; END IF;
 outrow:=public.qp_perf_event(p_device,p_profile,e.id,jsonb_build_object('completed',true,'service_status','completed'),jsonb_build_object('completed',false,'deleted_at',NULL,'table_group_id',gid,'table_number',p_number,'updated_at',e.updated_at));
 answer:=public.qp_b6_read(p_date,p_service);
 IF NOT outrow.completed OR NOT EXISTS(SELECT 1 FROM jsonb_array_elements(answer->'occupancies') o WHERE o->>'event_id'=e.id::text AND o->>'group_id'=gid::text) THEN RAISE EXCEPTION 'QP_B6_OCCUPANCY_INVALID' USING ERRCODE='23514'; END IF;
 RETURN answer;
END $arrive$;
REVOKE ALL ON FUNCTION public.qp_g2_arrive(date,text,uuid,integer,bigint,uuid,timestamptz,uuid,text) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.qp_g2_arrive(date,text,uuid,integer,bigint,uuid,timestamptz,uuid,text) TO authenticated;
SELECT 'G2_ARRIVE_INSTALL_TRIAL_PASS' AS result,NOT has_function_privilege('anon','public.qp_g2_arrive(date,text,uuid,integer,bigint,uuid,timestamptz,uuid,text)','EXECUTE') AS anon_denied; 
-- Native widget attribution: existing Web RPCs retain their original contract.
DO $widget_profile$
DECLARE s text;
BEGIN
 IF md5(pg_get_functiondef('qp_tables_b5_private.b6_release(date,text,uuid,bigint,uuid,uuid)'::regprocedure))<>'59c6bcbec513690287c0b55df013ca71' THEN RAISE EXCEPTION 'QP_WIDGET_RELEASE_DRIFT'; END IF;
 s:=pg_get_functiondef('qp_tables_b5_private.b63_occupy_g2(date,text,uuid,integer,bigint,uuid)'::regprocedure);
 s:=replace(s,'FUNCTION qp_tables_b5_private.b63_occupy_g2(','FUNCTION qp_tables_b5_private.widget_occupy_g2(');
 s:=replace(s,'p_device uuid)','p_device uuid, p_profile text)');
 s:=replace(s,'u uuid:=qp_tables_b5_private.actor(p_device)','u uuid:=public.qp_perf_require_actor(p_device,p_profile)');
 s:=replace(s,'''group_id'',g.id,''source'',''walk_in''','''group_id'',g.id,''source'',''walk_in'',''profile'',p_profile');
 IF position('widget_occupy_g2' IN s)=0 OR position('qp_perf_require_actor(p_device,p_profile)' IN s)=0 OR position('''profile'',p_profile' IN s)=0 THEN RAISE EXCEPTION 'QP_WIDGET_OCCUPY_PATCH'; END IF;
 EXECUTE s;
 s:=pg_get_functiondef('qp_tables_b5_private.b6_release(date,text,uuid,bigint,uuid,uuid)'::regprocedure);
 s:=replace(s,'FUNCTION qp_tables_b5_private.b6_release(','FUNCTION qp_tables_b5_private.widget_release_g2(');
 s:=replace(s,'p_device uuid)','p_device uuid, p_profile text)');
 s:=replace(s,'u uuid:=qp_tables_b5_private.actor(p_device)','u uuid:=public.qp_perf_require_actor(p_device,p_profile)');
 s:=replace(s,'jsonb_build_object(''group_id'',p_group)','jsonb_build_object(''group_id'',p_group,''profile'',p_profile)');
 IF position('widget_release_g2' IN s)=0 OR position('qp_perf_require_actor(p_device,p_profile)' IN s)=0 OR position('''profile'',p_profile' IN s)=0 THEN RAISE EXCEPTION 'QP_WIDGET_RELEASE_PATCH'; END IF;
 EXECUTE s;
END $widget_profile$;
REVOKE ALL ON FUNCTION qp_tables_b5_private.widget_occupy_g2(date,text,uuid,integer,bigint,uuid,text),qp_tables_b5_private.widget_release_g2(date,text,uuid,bigint,uuid,uuid,text) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION qp_tables_b5_private.widget_occupy_g2(date,text,uuid,integer,bigint,uuid,text),qp_tables_b5_private.widget_release_g2(date,text,uuid,bigint,uuid,uuid,text) TO authenticated;
CREATE FUNCTION public.qp_g2_widget_occupy(p_date date,p_service text,p_group uuid,p_number integer,p_expected_revision bigint,p_device uuid,p_profile text) RETURNS jsonb
LANGUAGE sql SECURITY INVOKER SET search_path='' AS $f$ SELECT qp_tables_b5_private.widget_occupy_g2(p_date,p_service,p_group,p_number,p_expected_revision,p_device,p_profile) $f$;
CREATE FUNCTION public.qp_g2_widget_release(p_date date,p_service text,p_group uuid,p_expected_revision bigint,p_expected_occupancy uuid,p_device uuid,p_profile text) RETURNS jsonb
LANGUAGE sql SECURITY INVOKER SET search_path='' AS $f$ SELECT qp_tables_b5_private.widget_release_g2(p_date,p_service,p_group,p_expected_revision,p_expected_occupancy,p_device,p_profile) $f$;
REVOKE ALL ON FUNCTION public.qp_g2_widget_occupy(date,text,uuid,integer,bigint,uuid,text),public.qp_g2_widget_release(date,text,uuid,bigint,uuid,uuid,text) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.qp_g2_widget_occupy(date,text,uuid,integer,bigint,uuid,text),public.qp_g2_widget_release(date,text,uuid,bigint,uuid,uuid,text) TO authenticated;
DO $acl$ BEGIN
 IF has_function_privilege('anon','public.qp_g2_widget_occupy(date,text,uuid,integer,bigint,uuid,text)','EXECUTE') OR has_function_privilege('anon','public.qp_g2_widget_release(date,text,uuid,bigint,uuid,uuid,text)','EXECUTE') OR has_function_privilege('anon','qp_tables_b5_private.widget_occupy_g2(date,text,uuid,integer,bigint,uuid,text)','EXECUTE') OR has_function_privilege('anon','qp_tables_b5_private.widget_release_g2(date,text,uuid,bigint,uuid,uuid,text)','EXECUTE') THEN RAISE EXCEPTION 'QP_WIDGET_ACL'; END IF;
END $acl$;
SELECT 'G2_WIDGET_PROFILE_INSTALL_TRIAL_PASS' AS result;

DO $preserve$
DECLARE r record; actual_n bigint; actual_h text; checked integer:=0;
BEGIN
 FOR r IN SELECT ns.nspname,c.relname,c.relrowsecurity,c.relacl::text acl FROM pg_class c JOIN pg_namespace ns ON ns.oid=c.relnamespace WHERE ns.nspname IN ('public','qp_tables_b5_private') AND c.relkind='r' ORDER BY 1,2 LOOP
  EXECUTE format('SELECT count(*),md5(coalesce(string_agg(md5((to_jsonb(t)-''geometry_version'')::text),'','' ORDER BY md5((to_jsonb(t)-''geometry_version'')::text)),'''')) FROM %I.%I t',r.nspname,r.relname) INTO actual_n,actual_h;
  IF NOT EXISTS(SELECT 1 FROM pg_temp.qp_b960_preserve p WHERE p.schema_name=r.nspname AND p.table_name=r.relname AND p.n=actual_n AND p.h=actual_h AND p.rls=r.relrowsecurity AND p.acl IS NOT DISTINCT FROM r.acl) THEN RAISE EXCEPTION 'QP_B960_DATA_OR_ACL_DRIFT %.%',r.nspname,r.relname; END IF;
  checked:=checked+1;
 END LOOP;
 IF checked<>22 OR (SELECT h FROM pg_temp.qp_b960_cron) IS DISTINCT FROM (SELECT md5(coalesce(string_agg(md5(to_jsonb(j)::text),',' ORDER BY jobid),'')) FROM cron.job j) THEN RAISE EXCEPTION 'QP_B960_FINAL_INVENTORY'; END IF;
 IF (SELECT count(*) FROM public.table_layouts WHERE geometry_version<>1)<>0 OR EXISTS(SELECT 1 FROM public.table_layouts WHERE geometry_version IS NULL) THEN RAISE EXCEPTION 'QP_B960_G1_PRESERVATION'; END IF;
END $preserve$;
-- Migration executor commits atomically only when all assertions pass.
