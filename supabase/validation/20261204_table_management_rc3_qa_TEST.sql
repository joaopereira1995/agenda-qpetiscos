-- TEST ONLY. Run against installed RC.3, during current service; always roll back.
BEGIN; SET LOCAL statement_timeout='45s'; SET LOCAL lock_timeout='3s'; SELECT set_config('qp.worker_woken','yes',true);
DO $guard$ BEGIN IF NOT EXISTS(SELECT 1 FROM cron.job WHERE jobname='qpetiscos-test-close-table-services-b6' AND active) OR EXISTS(SELECT 1 FROM cron.job WHERE jobname LIKE 'qpetiscos-prod-%') OR to_regprocedure('public.qp_b63_occupy(date,text,uuid,integer,bigint,uuid)') IS NULL THEN RAISE EXCEPTION 'QP_TEST_ONLY_OR_NOT_INSTALLED'; END IF; END $guard$;
DO $qa$
DECLARE u uuid:='18900000-0000-4000-8000-000000000001'; dev uuid:='18900000-0000-4000-8000-000000000002'; ev uuid:='18900000-0000-4000-8000-000000000003'; d date:=(clock_timestamp() AT TIME ZONE 'Europe/Lisbon')::date; srv text:=CASE WHEN (clock_timestamp() AT TIME ZONE 'Europe/Lisbon')::time<TIME '15:00' THEN 'lunch' ELSE 'dinner' END; g uuid; g2 uuid; l uuid; rev bigint; oid uuid; r jsonb; checks text[]:=ARRAY[]::text[]; failure text; n int; cutoff timestamptz;
BEGIN
 IF NOT qp_tables_b5_private.b6_eligible(d,srv,clock_timestamp()) THEN RAISE EXCEPTION 'QA_REQUIRES_OPEN_SERVICE'; END IF;
 BEGIN
 INSERT INTO auth.users(id,aud,role,created_at,updated_at) VALUES(u,'authenticated','authenticated',now(),now());
 INSERT INTO public.devices(id,user_id,name,platform,notifications_enabled) VALUES(dev,u,'QA-RC3','web',false);
 PERFORM set_config('request.jwt.claim.sub',u::text,true);
 PERFORM set_config('request.jwt.claims',jsonb_build_object('sub',u,'role','authenticated')::text,true);
 IF NOT has_function_privilege('authenticated','public.qp_b63_occupy(date,text,uuid,integer,bigint,uuid)','EXECUTE') OR has_function_privilege('anon','public.qp_b63_occupy(date,text,uuid,integer,bigint,uuid)','EXECUTE') THEN RAISE EXCEPTION 'QA_ACL'; END IF; checks:=array_append(checks,'01_rpc_acl');
 r:=public.qp_b63_occupy(d,srv,NULL,2,NULL,dev);
 SELECT id,revision INTO l,rev FROM public.table_layouts WHERE user_id=u AND service_date=d AND service=srv;
 SELECT id INTO g FROM public.table_groups WHERE layout_id=l AND table_number=2;
 SELECT id INTO g2 FROM public.table_groups WHERE layout_id=l AND table_number=3;
 SELECT id INTO oid FROM public.table_occupancy WHERE user_id=u AND group_id=g AND released_at IS NULL AND event_id IS NULL;
 IF l IS NULL OR g IS NULL OR oid IS NULL OR rev<>1 OR (SELECT count(*) FROM public.table_groups WHERE layout_id=l)<>8 THEN RAISE EXCEPTION 'QA_INIT_OCCUPY'; END IF; checks:=array_append(checks,'02_atomic_init_and_occupy');
 IF EXISTS(SELECT 1 FROM public.events WHERE user_id=u) THEN RAISE EXCEPTION 'QA_FAKE_EVENT'; END IF; checks:=array_append(checks,'03_no_event_created');
 IF NOT EXISTS(SELECT 1 FROM jsonb_array_elements(r->'occupancies') x WHERE x->>'id'=oid::text AND x->>'name'='Sem reserva' AND (x->>'walk_in')::boolean AND x->'event_id'='null'::jsonb) THEN RAISE EXCEPTION 'QA_RPC_RESPONSE %',r->'occupancies'; END IF; checks:=array_append(checks,'04_read_contract');
 IF NOT EXISTS(SELECT 1 FROM public.table_history WHERE layout_id=l AND action='occupy_walk_in' AND new_data->>'occupancy_id'=oid::text) THEN RAISE EXCEPTION 'QA_HISTORY'; END IF; checks:=array_append(checks,'05_history');
 BEGIN PERFORM public.qp_b63_occupy(d,srv,g,2,rev,dev); RAISE EXCEPTION 'QA_EXPECT_OCCUPIED'; EXCEPTION WHEN check_violation THEN IF SQLERRM<>'QP_RESERVED_GROUP_PROTECTED' THEN RAISE; END IF; END; checks:=array_append(checks,'06_duplicate_rejected');
 BEGIN PERFORM public.qp_b63_occupy(d,srv,g2,3,rev-1,dev); RAISE EXCEPTION 'QA_EXPECT_STALE'; EXCEPTION WHEN serialization_failure THEN IF SQLERRM<>'QP_LAYOUT_CONFLICT' THEN RAISE; END IF; END; checks:=array_append(checks,'07_stale_revision_rejected');
 BEGIN PERFORM public.qp_b63_occupy(d,srv,g2,3,rev,'18900000-0000-4000-8000-000000000099'); RAISE EXCEPTION 'QA_EXPECT_UNAUTHORIZED'; EXCEPTION WHEN insufficient_privilege THEN IF SQLERRM<>'QP_DEVICE_NOT_AUTHORIZED' THEN RAISE; END IF; END; checks:=array_append(checks,'08_foreign_device_rejected');
 BEGIN PERFORM public.qp_b63_occupy(d-1,srv,NULL,2,NULL,dev); RAISE EXCEPTION 'QA_EXPECT_CLOSED'; EXCEPTION WHEN check_violation THEN IF SQLERRM<>'QP_SERVICE_CLOSED' THEN RAISE; END IF; END; checks:=array_append(checks,'09_closed_service_rejected');
 r:=public.qp_b6_release(d,srv,g,rev,oid,dev);
 IF NOT EXISTS(SELECT 1 FROM public.table_occupancy WHERE id=oid AND released_at IS NOT NULL AND release_reason='manual') OR jsonb_array_length(r->'occupancies')<>0 THEN RAISE EXCEPTION 'QA_RELEASE'; END IF; checks:=array_append(checks,'10_manual_release');
 SELECT revision INTO rev FROM public.table_layouts WHERE id=l;
 INSERT INTO public.events(id,user_id,type,name,event_date,event_time,created_by,updated_by,table_number,table_group_id,completed) VALUES(ev,u,'reserva','QA-RC3-reservation',d,CASE WHEN srv='lunch' THEN TIME '12:00' ELSE TIME '19:00' END,dev,dev,3,g2,false);
 SELECT revision INTO rev FROM public.table_layouts WHERE id=l;
 BEGIN PERFORM public.qp_b63_occupy(d,srv,g2,3,rev,dev); RAISE EXCEPTION 'QA_EXPECT_RESERVED'; EXCEPTION WHEN check_violation THEN IF SQLERRM<>'QP_RESERVED_GROUP_PROTECTED' THEN RAISE; END IF; END; checks:=array_append(checks,'11_pending_reservation_protected');
 r:=public.qp_b63_occupy(d,srv,g,2,rev,dev);
 SELECT revision INTO rev FROM public.table_layouts WHERE id=l;
 SELECT id INTO oid FROM public.table_occupancy WHERE group_id=g AND released_at IS NULL;
 UPDATE public.events SET table_number=2,table_group_id=g,updated_by=dev WHERE id=ev;
 IF NOT EXISTS(SELECT 1 FROM jsonb_array_elements(public.qp_b6_read(d,srv)->'pending') x WHERE x->>'id'=ev::text AND x->>'group_id'=g::text) THEN RAISE EXCEPTION 'QA_STANDBY'; END IF; checks:=array_append(checks,'12_standby_preserved');
 BEGIN UPDATE public.events SET completed=true,updated_by=dev WHERE id=ev; RAISE EXCEPTION 'QA_EXPECT_WALKIN_RELEASE'; EXCEPTION WHEN check_violation THEN IF SQLERRM<>'QP_RELEASE_WALKIN_FIRST' THEN RAISE; END IF; END; checks:=array_append(checks,'13_no_silent_replacement');
 SELECT revision INTO rev FROM public.table_layouts WHERE id=l;
 PERFORM public.qp_b6_release(d,srv,g,rev,oid,dev);
 UPDATE public.events SET completed=true,updated_by=dev WHERE id=ev;
 IF NOT EXISTS(SELECT 1 FROM public.table_occupancy WHERE event_id=ev AND released_at IS NULL) THEN RAISE EXCEPTION 'QA_RESERVATION_COMPLETE'; END IF; checks:=array_append(checks,'14_reservation_completion_regression');
 IF (SELECT count(*) FROM public.events WHERE user_id=u)<>1 THEN RAISE EXCEPTION 'QA_EVENT_COUNT'; END IF; checks:=array_append(checks,'15_event_count');
 -- Historical synthetic walk-in fixture for the existing closure function. No real clock mutation.
 INSERT INTO public.table_layouts(user_id,service_date,service) VALUES(u,d-1,'dinner') RETURNING id INTO l;
 INSERT INTO public.table_groups(user_id,layout_id,table_number) VALUES(u,l,1) RETURNING id INTO g;
 cutoff:=qp_tables_b5_private.b6_cutoff(d-1,'dinner');
 INSERT INTO public.table_occupancy(user_id,group_id,event_id,occupied_at,event_snapshot,group_snapshot,occupied_by) VALUES(u,g,NULL,cutoff-interval '1 hour','{"source":"walk_in"}'::jsonb,'{}'::jsonb,dev) RETURNING id INTO oid;
 PERFORM set_config('request.jwt.claim.sub','',true); PERFORM set_config('request.jwt.claims','{}',true);
 n:=qp_tables_b5_private.b6_close_due(u);
 IF n<>1 OR NOT EXISTS(SELECT 1 FROM public.table_occupancy WHERE id=oid AND released_at=cutoff AND release_reason='closed') THEN RAISE EXCEPTION 'QA_AUTO_CLOSE'; END IF; checks:=array_append(checks,'16_automatic_closure');
 IF qp_tables_b5_private.b6_close_due(u)<>0 THEN RAISE EXCEPTION 'QA_IDEMPOTENCE'; END IF; checks:=array_append(checks,'17_close_idempotence');
 RAISE EXCEPTION USING ERRCODE='P0002',MESSAGE='QA_RC3_ROLLBACK';
 EXCEPTION WHEN OTHERS THEN IF SQLSTATE<>'P0002' OR SQLERRM<>'QA_RC3_ROLLBACK' THEN failure:=SQLSTATE||':'||SQLERRM; END IF;
 END;
 PERFORM set_config('qp.rc3_result',jsonb_build_object('passed',cardinality(checks),'checks',checks,'failure',failure,'residual_users',(SELECT count(*) FROM auth.users WHERE id=u),'residual_events',(SELECT count(*) FROM public.events WHERE user_id=u),'residual_occupancy',(SELECT count(*) FROM public.table_occupancy WHERE user_id=u),'residual_layouts',(SELECT count(*) FROM public.table_layouts WHERE user_id=u),'residual_devices',(SELECT count(*) FROM public.devices WHERE user_id=u))::text,true);
END $qa$;
SELECT current_setting('qp.rc3_result')::jsonb AS qa;
ROLLBACK;