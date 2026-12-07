-- CANDIDATO, NÃO EXECUTADO. Aplicar apenas após backup, revisão e autorização TEST.
-- O histórico de migrations será reconciliado após validação; não executar db push.
BEGIN;
SET LOCAL lock_timeout='5s';
SET LOCAL statement_timeout='60s';
DO $$ BEGIN
 IF current_user <> 'postgres' THEN RAISE EXCEPTION 'Review owner before migration'; END IF;
 IF EXISTS(SELECT 1 FROM public.table_layouts UNION ALL SELECT 1 FROM public.table_units UNION ALL SELECT 1 FROM public.table_groups UNION ALL SELECT 1 FROM public.table_group_members UNION ALL SELECT 1 FROM public.table_history UNION ALL SELECT 1 FROM public.table_occupancy UNION ALL SELECT 1 FROM public.events WHERE table_group_id IS NOT NULL) THEN RAISE EXCEPTION 'Non-empty foundation'; END IF;
END $$;
CREATE SCHEMA qp_tables_b5_private;
REVOKE ALL ON SCHEMA qp_tables_b5_private FROM PUBLIC, anon, authenticated;
CREATE TABLE qp_tables_b5_private.original_functions(name text PRIMARY KEY, definition text NOT NULL);
REVOKE ALL ON TABLE qp_tables_b5_private.original_functions FROM PUBLIC, anon, authenticated;
INSERT INTO qp_tables_b5_private.original_functions VALUES
 ('guard',pg_get_functiondef('public.qp_guard_event_table_group()'::regprocedure)),
 ('history',pg_get_functiondef('public.log_event_changes()'::regprocedure));
CREATE FUNCTION qp_tables_b5_private.original_units()
RETURNS TABLE(unit_id text,x integer,y integer,w integer,h integer,n integer)
LANGUAGE sql IMMUTABLE SET search_path='' AS $$ VALUES
 ('a',156,40,46,46,1),('b',156,86,46,46,1),('2',10,58,92,46,2),('3',10,145,92,46,3),
 ('4',44,210,46,108,4),('5',10,334,92,46,5),('6',30,402,46,46,6),('7',145,378,46,92,7),('8',194,207,46,46,8) $$;
CREATE FUNCTION qp_tables_b5_private.service_for(t time) RETURNS text LANGUAGE sql IMMUTABLE STRICT SET search_path='' AS $$ SELECT CASE WHEN t<TIME '15:00' THEN 'lunch' ELSE 'dinner' END $$;
-- One lock per account, shared by layout operations and event writes; fail fast, not deadlock/wait.
CREATE FUNCTION qp_tables_b5_private.lock_owner(u uuid) RETURNS void LANGUAGE plpgsql SET search_path='' AS $$ BEGIN
 IF u IS NULL OR NOT pg_try_advisory_xact_lock(hashtextextended('qp_tables_b5:'||u::text,0)) THEN RAISE EXCEPTION 'QP_LAYOUT_CONFLICT' USING ERRCODE='40001'; END IF;
END $$;
CREATE FUNCTION qp_tables_b5_private.actor(p_device uuid) RETURNS uuid LANGUAGE plpgsql SET search_path='' AS $$ DECLARE u uuid:=auth.uid(); BEGIN
 IF u IS NULL OR NOT EXISTS(SELECT 1 FROM public.devices d WHERE d.id=p_device AND d.user_id=u) THEN RAISE EXCEPTION 'QP_DEVICE_NOT_AUTHORIZED' USING ERRCODE='42501'; END IF;
 RETURN u;
END $$;
-- Consistent read snapshot; NULL = unmaterialized original, not an empty/failed load.
CREATE FUNCTION public.qp_b5_read(p_date date,p_service text) RETURNS jsonb LANGUAGE sql STABLE SECURITY INVOKER SET search_path='' AS $$
 SELECT jsonb_build_object('id',l.id,'revision',l.revision,'date',l.service_date,'service',l.service,'closed_at',l.closed_at,'groups',coalesce((SELECT jsonb_agg(jsonb_build_object('id',g.id,'number',g.table_number,'members',coalesce((SELECT jsonb_agg(jsonb_build_object('unit_id',m.unit_id,'x',m.x,'y',m.y,'rotation',m.rotation,'w',CASE WHEN m.rotation IN (90,270) THEN u.h ELSE u.w END,'h',CASE WHEN m.rotation IN (90,270) THEN u.w ELSE u.h END) ORDER BY m.unit_id) FROM public.table_group_members m JOIN public.table_units u USING(user_id,unit_id) WHERE m.group_id=g.id AND m.layout_id=l.id AND m.user_id=l.user_id),'[]'::jsonb)) ORDER BY g.table_number) FROM public.table_groups g WHERE g.layout_id=l.id AND g.user_id=l.user_id),'[]'::jsonb))
 FROM public.table_layouts l WHERE l.user_id=auth.uid() AND l.service_date=p_date AND l.service=p_service
$$;
-- Preserve legacy clients on unmaterialized services; once managed, require explicit UUID+number.
-- An old client may still change unrelated fields or complete an event with matching current assignment.
CREATE OR REPLACE FUNCTION public.qp_guard_event_table_group() RETURNS trigger LANGUAGE plpgsql SECURITY INVOKER SET search_path='' AS $$
DECLARE g record; managed boolean;
BEGIN
 IF TG_OP='UPDATE' AND NEW.user_id IS DISTINCT FROM OLD.user_id THEN RAISE EXCEPTION 'QP_OWNER_IMMUTABLE' USING ERRCODE='42501'; END IF;
 -- The trigger runs as the calling role. In-line lock avoids granting private helper to clients.
 IF NOT pg_try_advisory_xact_lock(hashtextextended('qp_tables_b5:'||NEW.user_id::text,0)) THEN RAISE EXCEPTION 'QP_LAYOUT_CONFLICT' USING ERRCODE='40001'; END IF;
 IF NEW.type<>'reserva' THEN
   IF NEW.table_group_id IS NOT NULL OR NEW.table_number IS NOT NULL THEN RAISE EXCEPTION 'QP_TAKEAWAY_NO_TABLE' USING ERRCODE='23514'; END IF;
   RETURN NEW;
 END IF;
 IF NEW.table_group_id IS NULL THEN
  IF NEW.table_number IS NULL THEN RETURN NEW; END IF;
  SELECT EXISTS(SELECT 1 FROM public.table_layouts l WHERE l.user_id=NEW.user_id AND l.service_date=NEW.event_date AND l.service=CASE WHEN NEW.event_time<TIME '15:00' THEN 'lunch' ELSE 'dinner' END) INTO managed;
  IF managed THEN RAISE EXCEPTION 'QP_REFRESH_TABLE_ASSIGNMENT' USING ERRCODE='23514'; END IF;
  RETURN NEW;
 END IF;
 SELECT l.service_date,l.service,l.closed_at,g0.table_number INTO g FROM public.table_groups g0 JOIN public.table_layouts l ON l.id=g0.layout_id AND l.user_id=g0.user_id WHERE g0.id=NEW.table_group_id AND g0.user_id=NEW.user_id;
 IF NOT FOUND OR g.service_date IS DISTINCT FROM NEW.event_date OR g.service IS DISTINCT FROM (CASE WHEN NEW.event_time<TIME '15:00' THEN 'lunch' ELSE 'dinner' END) OR g.table_number IS DISTINCT FROM NEW.table_number THEN RAISE EXCEPTION 'QP_REFRESH_TABLE_ASSIGNMENT' USING ERRCODE='23514'; END IF;
 IF TG_OP='INSERT' THEN
  IF g.closed_at IS NOT NULL THEN RAISE EXCEPTION 'QP_SERVICE_CLOSED' USING ERRCODE='23514'; END IF;
 ELSE
  IF g.closed_at IS NOT NULL AND NEW.table_group_id IS DISTINCT FROM OLD.table_group_id THEN RAISE EXCEPTION 'QP_SERVICE_CLOSED' USING ERRCODE='23514'; END IF;
 END IF;
 RETURN NEW;
END $$;
REVOKE ALL ON FUNCTION public.qp_guard_event_table_group() FROM PUBLIC,anon,authenticated;
-- Maintain existing event_history entries. Suppress only technical renumber/link metadata notifications.
DO $$ DECLARE src text; anchor text:='IF action_name <> ''auto_completed'''; BEGIN
 SELECT definition INTO src FROM qp_tables_b5_private.original_functions WHERE name='history';
 IF (length(src)-length(replace(src,anchor,'')))/length(anchor)<>1 THEN RAISE EXCEPTION 'Unexpected event history implementation'; END IF;
 src:=replace(src,anchor,anchor||$patch$
 AND NOT (TG_OP='UPDATE' AND NEW.type='reserva' AND NEW.table_group_id IS NOT NULL
   AND ((NEW.table_group_id IS NOT DISTINCT FROM OLD.table_group_id AND NEW.table_number IS DISTINCT FROM OLD.table_number)
     OR (OLD.table_group_id IS NULL AND NEW.table_number=OLD.table_number))
   AND (to_jsonb(NEW)-ARRAY['table_group_id','table_number','updated_by','updated_at'])=(to_jsonb(OLD)-ARRAY['table_group_id','table_number','updated_by','updated_at']))$patch$);
 EXECUTE src;
END $$;
CREATE FUNCTION qp_tables_b5_private.init_layout(p_date date,p_service text,p_device uuid) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE u uuid:=qp_tables_b5_private.actor(p_device); lid uuid; g record; gid uuid;
BEGIN
 IF p_date IS NULL OR p_service IS NULL OR p_service NOT IN ('lunch','dinner') THEN RAISE EXCEPTION 'QP_INVALID_SERVICE' USING ERRCODE='22023'; END IF;
 PERFORM qp_tables_b5_private.lock_owner(u);
 SELECT id INTO lid FROM public.table_layouts WHERE user_id=u AND service_date=p_date AND service=p_service;
 IF FOUND THEN RETURN public.qp_b5_read(p_date,p_service); END IF;
 IF EXISTS(SELECT 1 FROM public.events e WHERE e.user_id=u AND e.type='reserva' AND e.event_date=p_date AND qp_tables_b5_private.service_for(e.event_time)=p_service AND e.table_number NOT BETWEEN 1 AND 8) THEN RAISE EXCEPTION 'QP_LEGACY_TABLE_REQUIRES_REVIEW' USING ERRCODE='23514'; END IF;
 INSERT INTO public.table_units(user_id,unit_id,x,y,w,h) SELECT u,o.unit_id,o.x,o.y,o.w,o.h FROM qp_tables_b5_private.original_units() o ON CONFLICT(user_id,unit_id) DO NOTHING;
 INSERT INTO public.table_layouts(user_id,service_date,service) VALUES(u,p_date,p_service) RETURNING id INTO lid;
 FOR g IN SELECT DISTINCT n FROM qp_tables_b5_private.original_units() ORDER BY n LOOP
  INSERT INTO public.table_groups(user_id,layout_id,table_number) VALUES(u,lid,g.n) RETURNING id INTO gid;
  INSERT INTO public.table_group_members(user_id,layout_id,group_id,unit_id,x,y,rotation) SELECT u,lid,gid,o.unit_id,o.x,o.y,0 FROM qp_tables_b5_private.original_units() o WHERE o.n=g.n;
  UPDATE public.events e SET table_group_id=gid,updated_by=p_device WHERE e.user_id=u AND e.type='reserva' AND e.event_date=p_date AND qp_tables_b5_private.service_for(e.event_time)=p_service AND e.table_number=g.n AND e.table_group_id IS NULL;
 END LOOP;
 INSERT INTO public.table_history(user_id,layout_id,device_id,action,new_data) VALUES(u,lid,p_device,'initialize',public.qp_b5_read(p_date,p_service));
 RETURN public.qp_b5_read(p_date,p_service);
END $$;
-- Flat payload: [{group_id:UUID,number:int,unit_id:text,x:int,y:int,rotation:int}, ...] nine rows.
-- Client UUIDs for new groups, original UUIDs for retained groups. All dimensions derived on server.
CREATE FUNCTION qp_tables_b5_private.save_layout(p_date date,p_service text,p_device uuid,p_expected_revision bigint,p_members jsonb,p_action text) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE u uuid:=qp_tables_b5_private.actor(p_device); l public.table_layouts%ROWTYPE; old_data jsonb; new_data jsonb; bad boolean; n integer; ng integer;
BEGIN
 IF p_date IS NULL OR p_service IS NULL OR p_service NOT IN ('lunch','dinner') OR p_action IS NULL OR p_action NOT IN ('move','rotate','join','split','reset') OR p_expected_revision IS NULL OR p_expected_revision<0 OR jsonb_typeof(p_members) IS DISTINCT FROM 'array' OR octet_length(p_members::text)>16384 THEN RAISE EXCEPTION 'QP_INVALID_LAYOUT' USING ERRCODE='22023'; END IF;
 PERFORM qp_tables_b5_private.lock_owner(u);
 SELECT * INTO l FROM public.table_layouts WHERE user_id=u AND service_date=p_date AND service=p_service FOR UPDATE;
 IF NOT FOUND OR l.closed_at IS NOT NULL OR l.revision<>p_expected_revision THEN RAISE EXCEPTION 'QP_LAYOUT_CONFLICT' USING ERRCODE='40001'; END IF;
 IF EXISTS(SELECT 1 FROM public.table_occupancy o JOIN public.table_groups g ON g.id=o.group_id AND g.user_id=o.user_id WHERE g.layout_id=l.id) THEN RAISE EXCEPTION 'QP_OCCUPANCY_REQUIRES_BETA6' USING ERRCODE='23514'; END IF;
 IF jsonb_array_length(p_members)<>9 THEN RAISE EXCEPTION 'QP_INVALID_COMPONENT_COUNT' USING ERRCODE='23514'; END IF;
 -- Read only typed records, rejecting unknown/missing components, UUID reuse, gaps and invalid dimensions.
 WITH m AS (SELECT * FROM jsonb_to_recordset(p_members) AS z(group_id uuid,number integer,unit_id text,x integer,y integer,rotation integer)),
 p AS (SELECT m.*,CASE WHEN rotation IN (90,270) THEN o.h ELSE o.w END AS w,CASE WHEN rotation IN (90,270) THEN o.w ELSE o.h END AS h FROM m LEFT JOIN qp_tables_b5_private.original_units() o USING(unit_id)),
 gr AS (SELECT group_id,min(number) lo,max(number) hi,count(*) cnt,min(x) x0,max(x+w) x1,min(y) y0,max(y+h) y1,sum(w*h) area,count(DISTINCT (y,h)) horizontal_rows,count(DISTINCT (x,w)) vertical_columns FROM p GROUP BY group_id)
 SELECT (SELECT count(DISTINCT unit_id) FROM p), (SELECT count(*) FROM gr),
 EXISTS(SELECT 1 FROM p WHERE group_id IS NULL OR number IS NULL OR number NOT BETWEEN 1 AND 9 OR unit_id IS NULL OR x IS NULL OR y IS NULL OR rotation IS NULL OR rotation NOT IN (0,90,180,270) OR w IS NULL OR h IS NULL OR x NOT BETWEEN 10 AND 330 OR y NOT BETWEEN 40 AND 480)
 OR EXISTS(SELECT 1 FROM p WHERE x+w>330 OR y+h>480 OR (x+w>240 AND y+h>94))
 OR EXISTS(SELECT 1 FROM p a JOIN p b ON a.unit_id<b.unit_id WHERE a.x<b.x+b.w AND a.x+a.w>b.x AND a.y<b.y+b.h AND a.y+a.h>b.y)
 OR EXISTS(SELECT 1 FROM gr WHERE lo<>hi OR area<>(x1-x0)*(y1-y0) OR (horizontal_rows<>1 AND vertical_columns<>1))
 OR EXISTS(SELECT 1 FROM gr GROUP BY lo HAVING count(*)<>1)
 OR (SELECT max(hi) FROM gr)<>(SELECT count(*) FROM gr)
 OR (SELECT count(*) FROM gr WHERE cnt=1 AND group_id IN (SELECT group_id FROM p WHERE unit_id IN ('a','b')))>1
 OR EXISTS(SELECT 1 FROM p JOIN public.table_groups g ON g.id=p.group_id WHERE g.user_id<>u OR g.layout_id<>l.id)
 INTO n,ng,bad;
 IF n<>9 OR ng<1 OR bad IS DISTINCT FROM false THEN RAISE EXCEPTION 'QP_INVALID_GEOMETRY' USING ERRCODE='23514'; END IF;
 -- Stronger than UI: a transferred square cannot become a new independent group unless it is the remainder of original Mesa 1.
 IF EXISTS(WITH m AS (SELECT * FROM jsonb_to_recordset(p_members) AS z(group_id uuid,number int,unit_id text,x int,y int,rotation int))
 SELECT 1 FROM m p WHERE p.unit_id IN ('a','b') AND (SELECT count(*) FROM m WHERE group_id=p.group_id)=1
 AND NOT EXISTS(SELECT 1 FROM public.table_group_members a WHERE a.layout_id=l.id AND a.unit_id=p.unit_id AND ((SELECT count(*) FROM public.table_group_members b WHERE b.group_id=a.group_id)=1 OR EXISTS(SELECT 1 FROM public.table_group_members b WHERE b.group_id=a.group_id AND b.unit_id IN ('a','b') AND b.unit_id<>a.unit_id)))) THEN RAISE EXCEPTION 'QP_COMPONENT_MUST_JOIN' USING ERRCODE='23514'; END IF;
 -- Protect referenced groups (including soft-deleted events, so undo cannot restore to the wrong table).
 -- UUID, composition, coordinates and rotation remain unchanged; displayed number may change.
 IF EXISTS(SELECT 1 FROM public.events e JOIN public.table_groups g ON g.id=e.table_group_id AND g.user_id=e.user_id WHERE g.layout_id=l.id AND (
 EXISTS(SELECT m.unit_id,m.x,m.y,m.rotation FROM public.table_group_members m WHERE m.group_id=g.id EXCEPT SELECT z.unit_id,z.x,z.y,z.rotation FROM jsonb_to_recordset(p_members) AS z(group_id uuid,number int,unit_id text,x int,y int,rotation int) WHERE z.group_id=g.id)
 OR EXISTS(SELECT z.unit_id,z.x,z.y,z.rotation FROM jsonb_to_recordset(p_members) AS z(group_id uuid,number int,unit_id text,x int,y int,rotation int) WHERE z.group_id=g.id EXCEPT SELECT m.unit_id,m.x,m.y,m.rotation FROM public.table_group_members m WHERE m.group_id=g.id))) THEN RAISE EXCEPTION 'QP_RESERVED_GROUP_PROTECTED' USING ERRCODE='23514'; END IF;
 IF p_action='reset' AND EXISTS(SELECT 1 FROM jsonb_to_recordset(p_members) AS z(group_id uuid,number int,unit_id text,x int,y int,rotation int) JOIN qp_tables_b5_private.original_units() o USING(unit_id) WHERE z.number<>o.n OR z.x<>o.x OR z.y<>o.y OR z.rotation<>0) THEN RAISE EXCEPTION 'QP_INVALID_RESET' USING ERRCODE='23514'; END IF;
 old_data:=public.qp_b5_read(p_date,p_service);
 SET CONSTRAINTS public.table_groups_layout_id_table_number_key DEFERRED;
 INSERT INTO public.table_groups(id,user_id,layout_id,table_number) SELECT DISTINCT z.group_id,u,l.id,z.number FROM jsonb_to_recordset(p_members) AS z(group_id uuid,number int,unit_id text,x int,y int,rotation int) ON CONFLICT(id) DO UPDATE SET table_number=EXCLUDED.table_number WHERE public.table_groups.user_id=u AND public.table_groups.layout_id=l.id;
 UPDATE public.table_group_members m SET group_id=z.group_id,x=z.x,y=z.y,rotation=z.rotation FROM jsonb_to_recordset(p_members) AS z(group_id uuid,number int,unit_id text,x int,y int,rotation int) WHERE m.layout_id=l.id AND m.user_id=u AND m.unit_id=z.unit_id;
 DELETE FROM public.table_groups g WHERE g.layout_id=l.id AND g.user_id=u AND NOT EXISTS(SELECT 1 FROM jsonb_to_recordset(p_members) AS z(group_id uuid) WHERE z.group_id=g.id);
 UPDATE public.events e SET table_number=g.table_number,updated_by=p_device FROM public.table_groups g WHERE e.table_group_id=g.id AND e.user_id=u AND g.user_id=u AND g.layout_id=l.id AND e.table_number IS DISTINCT FROM g.table_number;
 SET CONSTRAINTS public.table_groups_layout_id_table_number_key IMMEDIATE;
 UPDATE public.table_layouts SET revision=revision+1 WHERE id=l.id AND user_id=u;
 new_data:=public.qp_b5_read(p_date,p_service);
 INSERT INTO public.table_history(user_id,layout_id,device_id,action,old_data,new_data) VALUES(u,l.id,p_device,p_action,old_data,new_data);
 RETURN new_data;
END $$;
-- Explicit authenticated wrappers, private privileged bodies, no direct DML grants.
CREATE FUNCTION public.qp_b5_init(p_date date,p_service text,p_device uuid) RETURNS jsonb LANGUAGE sql SECURITY INVOKER SET search_path='' AS $$ SELECT qp_tables_b5_private.init_layout(p_date,p_service,p_device) $$;
CREATE FUNCTION public.qp_b5_save(p_date date,p_service text,p_device uuid,p_expected_revision bigint,p_members jsonb,p_action text) RETURNS jsonb LANGUAGE sql SECURITY INVOKER SET search_path='' AS $$ SELECT qp_tables_b5_private.save_layout(p_date,p_service,p_device,p_expected_revision,p_members,p_action) $$;
REVOKE ALL ON ALL FUNCTIONS IN SCHEMA qp_tables_b5_private FROM PUBLIC,anon,authenticated;
GRANT USAGE ON SCHEMA qp_tables_b5_private TO authenticated;
GRANT EXECUTE ON FUNCTION qp_tables_b5_private.init_layout(date,text,uuid),qp_tables_b5_private.save_layout(date,text,uuid,bigint,jsonb,text) TO authenticated;
REVOKE ALL ON FUNCTION public.qp_b5_read(date,text),public.qp_b5_init(date,text,uuid),public.qp_b5_save(date,text,uuid,bigint,jsonb,text) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.qp_b5_read(date,text),public.qp_b5_init(date,text,uuid),public.qp_b5_save(date,text,uuid,bigint,jsonb,text) TO authenticated;
ALTER PUBLICATION supabase_realtime ADD TABLE public.table_layouts;
COMMIT;
