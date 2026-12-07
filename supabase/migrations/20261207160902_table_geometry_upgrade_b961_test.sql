-- B961 TEST-only geometry upgrade and explicit reset, atomic migration.

SET LOCAL lock_timeout='3s';
SET LOCAL statement_timeout='60s';
DO $gate$ BEGIN
 IF current_user<>'postgres' OR auth.uid() IS NOT NULL OR NOT EXISTS(SELECT 1 FROM supabase_migrations.schema_migrations WHERE version='20261207155602') OR to_regprocedure('qp_tables_b5_private.upgrade_geometry_g2(uuid)') IS NOT NULL THEN RAISE EXCEPTION 'QP_B961_TEST_GATE'; END IF;
END $gate$;
LOCK TABLE public.devices,public.events,public.table_layouts,public.table_group_members,public.table_groups,public.table_history,public.table_occupancy,public.table_units IN SHARE ROW EXCLUSIVE MODE;
ALTER TABLE public.table_history DROP CONSTRAINT qp_b6_history_actor_check;
ALTER TABLE public.table_history ADD CONSTRAINT qp_b6_history_actor_check CHECK (device_id IS NOT NULL OR action IN ('close_service','geometry_upgrade'));
CREATE FUNCTION qp_tables_b5_private.upgrade_geometry_g2(p_layout uuid) RETURNS text
LANGUAGE plpgsql SECURITY INVOKER SET search_path='' AS $upgrade$
DECLARE l public.table_layouts%ROWTYPE; old_data jsonb; new_data jsonb; prev_sub text; valid boolean;
BEGIN
 IF current_user<>'postgres' OR auth.uid() IS NOT NULL THEN RAISE EXCEPTION 'QP_GEOMETRY_UPGRADE_NOT_AUTHORIZED' USING ERRCODE='42501'; END IF;
 SELECT * INTO l FROM public.table_layouts WHERE id=p_layout;
 IF NOT FOUND THEN RETURN 'missing'; END IF;
 PERFORM qp_tables_b5_private.lock_owner(l.user_id);
 SELECT * INTO l FROM public.table_layouts WHERE id=p_layout FOR UPDATE;
 IF l.geometry_version=2 THEN RETURN 'already_g2'; END IF;
 IF l.closed_at IS NOT NULL OR clock_timestamp()>=qp_tables_b5_private.b6_cutoff(l.service_date,l.service) THEN RETURN 'closed'; END IF;
 WITH m AS (
  SELECT m.unit_id,m.group_id,g.table_number,m.x,m.y,m.rotation,
   CASE WHEN m.rotation IN (90,270) THEN o.h ELSE o.w END AS w,
   CASE WHEN m.rotation IN (90,270) THEN o.w ELSE o.h END AS h,
   u.w AS catalog_w,u.h AS catalog_h,o.w AS target_w,o.h AS target_h
  FROM public.table_group_members m JOIN public.table_groups g ON g.id=m.group_id AND g.layout_id=l.id AND g.user_id=l.user_id AND g.retired_at IS NULL
  JOIN public.table_units u ON u.user_id=m.user_id AND u.unit_id=m.unit_id
  LEFT JOIN qp_tables_b5_private.geometry_units(2) o ON o.unit_id=m.unit_id
  WHERE m.layout_id=l.id AND m.user_id=l.user_id
 ), gr AS (
 SELECT group_id,min(table_number) n,count(*) cnt,min(x) x0,max(x+w) x1,min(y) y0,max(y+h) y1,sum(w*h) area,count(DISTINCT (y,h)) hr,count(DISTINCT (x,w)) vc FROM m GROUP BY group_id
 )
 SELECT (SELECT count(*)=9 AND count(DISTINCT unit_id)=9 FROM m)
 AND (SELECT count(*) FROM gr)=(SELECT count(*) FROM public.table_groups WHERE layout_id=l.id AND user_id=l.user_id AND retired_at IS NULL)
 AND (SELECT count(*)=count(DISTINCT n) AND min(n)=1 AND max(n)=count(*) FROM gr)
 AND NOT EXISTS(SELECT 1 FROM m WHERE w IS NULL OR h IS NULL OR catalog_w IS DISTINCT FROM target_w OR (unit_id<>'4' AND catalog_h IS DISTINCT FROM target_h) OR (unit_id='4' AND catalog_h<>108) OR rotation NOT IN (0,90,180,270) OR x<10 OR y<40 OR x+w>330 OR y+h>515 OR (x+w>285 AND y+h>94))
 AND NOT EXISTS(SELECT 1 FROM m a JOIN m b ON a.unit_id<b.unit_id WHERE a.x<b.x+b.w AND a.x+a.w>b.x AND a.y<b.y+b.h AND a.y+a.h>b.y)
 AND NOT EXISTS(SELECT 1 FROM gr WHERE area<>(x1-x0)*(y1-y0) OR (hr<>1 AND vc<>1))
 INTO valid;
 IF valid IS DISTINCT FROM true THEN RETURN 'incompatible'; END IF;
 -- Explicit system attribution, never impersonate a device. Claim is scoped and restored.
 prev_sub:=current_setting('request.jwt.claim.sub',true);
 PERFORM set_config('request.jwt.claim.sub',l.user_id::text,true);
 old_data:=public.qp_b5_read(l.service_date,l.service);
 IF old_data IS NULL OR old_data->>'id'<>l.id::text THEN RAISE EXCEPTION 'QP_GEOMETRY_SNAPSHOT'; END IF;
 UPDATE public.table_layouts SET geometry_version=2,revision=revision+1 WHERE id=l.id AND user_id=l.user_id;
 new_data:=public.qp_b5_read(l.service_date,l.service);
 PERFORM set_config('request.jwt.claim.sub',coalesce(prev_sub,''),true);
 IF new_data IS NULL OR new_data->>'geometry_version'<>'2' THEN RAISE EXCEPTION 'QP_GEOMETRY_SNAPSHOT'; END IF;
 INSERT INTO public.table_history(user_id,layout_id,device_id,action,old_data,new_data) VALUES(l.user_id,l.id,NULL,'geometry_upgrade',old_data,new_data);
 RETURN 'upgraded';
END $upgrade$;
REVOKE ALL ON FUNCTION qp_tables_b5_private.upgrade_geometry_g2(uuid) FROM PUBLIC,anon,authenticated,service_role;
-- BUG-960-001 TEST candidate; transaction managed by caller.
DO $guard$ BEGIN IF md5(pg_get_functiondef('qp_tables_b5_private.save_layout(date,text,uuid,bigint,jsonb,text)'::regprocedure))<>'7a8ff81e674dd59ab17a263a14a2bbf5' OR NOT EXISTS(SELECT 1 FROM supabase_migrations.schema_migrations WHERE version='20261207155602') THEN RAISE EXCEPTION 'QP_RESET_BASELINE'; END IF; END $guard$;
CREATE OR REPLACE FUNCTION qp_tables_b5_private.save_layout(p_date date, p_service text, p_device uuid, p_expected_revision bigint, p_members jsonb, p_action text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE u uuid:=qp_tables_b5_private.actor(p_device); l public.table_layouts%ROWTYPE; old_data jsonb; new_data jsonb; bad boolean; n integer; ng integer; target_geometry integer;
BEGIN
 IF p_date IS NULL OR p_service IS NULL OR p_service NOT IN ('lunch','dinner') OR p_action IS NULL OR p_action NOT IN ('move','rotate','join','split','reset','reset_g2') OR p_expected_revision IS NULL OR p_expected_revision<0 OR jsonb_typeof(p_members) IS DISTINCT FROM 'array' OR octet_length(p_members::text)>16384 THEN RAISE EXCEPTION 'QP_INVALID_LAYOUT' USING ERRCODE='22023'; END IF;
 PERFORM qp_tables_b5_private.lock_owner(u);
 SELECT * INTO l FROM public.table_layouts WHERE user_id=u AND service_date=p_date AND service=p_service FOR UPDATE;
 IF NOT FOUND OR l.closed_at IS NOT NULL OR l.revision<>p_expected_revision THEN RAISE EXCEPTION 'QP_LAYOUT_CONFLICT' USING ERRCODE='40001'; END IF;
 IF qp_tables_b5_private.b6_now()>=qp_tables_b5_private.b6_cutoff(p_date,p_service) THEN RAISE EXCEPTION 'QP_SERVICE_CLOSED' USING ERRCODE='23514'; END IF;
 target_geometry:=CASE WHEN p_action='reset_g2' THEN 2 ELSE l.geometry_version END;
 IF p_action='reset_g2' AND l.geometry_version=1 AND (
 EXISTS(SELECT 1 FROM public.events e JOIN public.table_groups g ON g.id=e.table_group_id WHERE g.layout_id=l.id AND g.user_id=u AND e.user_id=u AND NOT e.completed AND e.deleted_at IS NULL)
 OR EXISTS(SELECT 1 FROM public.table_occupancy o JOIN public.table_groups g ON g.id=o.group_id WHERE g.layout_id=l.id AND g.user_id=u AND o.user_id=u AND o.released_at IS NULL)) THEN RAISE EXCEPTION 'QP_RESERVED_GROUP_PROTECTED' USING ERRCODE='23514'; END IF;
 IF jsonb_array_length(p_members)<>9 THEN RAISE EXCEPTION 'QP_INVALID_COMPONENT_COUNT' USING ERRCODE='23514'; END IF;
 -- Read only typed records, rejecting unknown/missing components, UUID reuse, gaps and invalid dimensions.
 WITH m AS (SELECT * FROM jsonb_to_recordset(p_members) AS z(group_id uuid,number integer,unit_id text,x integer,y integer,rotation integer)),
 p AS (SELECT m.*,CASE WHEN rotation IN (90,270) THEN o.h ELSE o.w END AS w,CASE WHEN rotation IN (90,270) THEN o.w ELSE o.h END AS h FROM m LEFT JOIN qp_tables_b5_private.geometry_units(target_geometry) o USING(unit_id)),
 gr AS (SELECT group_id,min(number) lo,max(number) hi,count(*) cnt,min(x) x0,max(x+w) x1,min(y) y0,max(y+h) y1,sum(w*h) area,count(DISTINCT (y,h)) horizontal_rows,count(DISTINCT (x,w)) vertical_columns FROM p GROUP BY group_id)
 SELECT (SELECT count(DISTINCT unit_id) FROM p), (SELECT count(*) FROM gr),
 EXISTS(SELECT 1 FROM p WHERE group_id IS NULL OR number IS NULL OR number NOT BETWEEN 1 AND 9 OR unit_id IS NULL OR x IS NULL OR y IS NULL OR rotation IS NULL OR rotation NOT IN (0,90,180,270) OR w IS NULL OR h IS NULL OR x NOT BETWEEN 10 AND 330 OR y NOT BETWEEN 40 AND (CASE WHEN target_geometry=2 THEN 515 ELSE 480 END))
 OR EXISTS(SELECT 1 FROM p WHERE x+w>330 OR y+h>(CASE WHEN target_geometry=2 THEN 515 ELSE 480 END) OR (x+w>(CASE WHEN target_geometry=2 THEN 285 ELSE 240 END) AND y+h>94))
 OR EXISTS(SELECT 1 FROM p a JOIN p b ON a.unit_id<b.unit_id WHERE a.x<b.x+b.w AND a.x+a.w>b.x AND a.y<b.y+b.h AND a.y+a.h>b.y)
 OR EXISTS(SELECT 1 FROM gr WHERE lo<>hi OR area<>(x1-x0)*(y1-y0) OR (horizontal_rows<>1 AND vertical_columns<>1))
 OR EXISTS(SELECT 1 FROM gr GROUP BY lo HAVING count(*)<>1)
 OR (SELECT max(hi) FROM gr)<>(SELECT count(*) FROM gr)
 OR (SELECT count(*) FROM gr WHERE cnt=1 AND group_id IN (SELECT group_id FROM p WHERE unit_id IN ('a','b')))>1
 OR EXISTS(SELECT 1 FROM p JOIN public.table_groups g ON g.id=p.group_id WHERE g.user_id<>u OR g.layout_id<>l.id OR g.retired_at IS NOT NULL)
 INTO n,ng,bad;
 IF n<>9 OR ng<1 OR bad IS DISTINCT FROM false THEN RAISE EXCEPTION 'QP_INVALID_GEOMETRY' USING ERRCODE='23514'; END IF;
 -- Stronger than UI: a transferred square cannot become a new independent group unless it is the remainder of original Mesa 1.
 IF EXISTS(WITH m AS (SELECT * FROM jsonb_to_recordset(p_members) AS z(group_id uuid,number int,unit_id text,x int,y int,rotation int))
 SELECT 1 FROM m p WHERE p.unit_id IN ('a','b') AND (SELECT count(*) FROM m WHERE group_id=p.group_id)=1
 AND NOT EXISTS(SELECT 1 FROM public.table_group_members a WHERE a.layout_id=l.id AND a.unit_id=p.unit_id AND ((SELECT count(*) FROM public.table_group_members b WHERE b.group_id=a.group_id)=1 OR EXISTS(SELECT 1 FROM public.table_group_members b WHERE b.group_id=a.group_id AND b.unit_id IN ('a','b') AND b.unit_id<>a.unit_id)))) THEN RAISE EXCEPTION 'QP_COMPONENT_MUST_JOIN' USING ERRCODE='23514'; END IF;
 -- Protect referenced groups (including soft-deleted events, so undo cannot restore to the wrong table).
 -- UUID, composition, coordinates and rotation remain unchanged; displayed number may change.
 IF EXISTS(SELECT 1 FROM public.table_groups g WHERE g.layout_id=l.id AND g.user_id=u AND g.retired_at IS NULL AND (EXISTS(SELECT 1 FROM public.events e WHERE e.table_group_id=g.id AND e.user_id=u AND NOT e.completed AND e.deleted_at IS NULL) OR EXISTS(SELECT 1 FROM public.table_occupancy o WHERE o.group_id=g.id AND o.user_id=u AND o.released_at IS NULL)) AND (
 EXISTS(SELECT m.unit_id,m.x,m.y,m.rotation FROM public.table_group_members m WHERE m.group_id=g.id EXCEPT SELECT z.unit_id,z.x,z.y,z.rotation FROM jsonb_to_recordset(p_members) AS z(group_id uuid,number int,unit_id text,x int,y int,rotation int) WHERE z.group_id=g.id)
 OR EXISTS(SELECT z.unit_id,z.x,z.y,z.rotation FROM jsonb_to_recordset(p_members) AS z(group_id uuid,number int,unit_id text,x int,y int,rotation int) WHERE z.group_id=g.id EXCEPT SELECT m.unit_id,m.x,m.y,m.rotation FROM public.table_group_members m WHERE m.group_id=g.id))) THEN RAISE EXCEPTION 'QP_RESERVED_GROUP_PROTECTED' USING ERRCODE='23514'; END IF;
 -- Retain historical FK group identity, but do not freeze other tables.
 -- Historical groups are retired instead of deleted.
 IF p_action IN ('reset','reset_g2') AND EXISTS(SELECT 1 FROM jsonb_to_recordset(p_members) AS z(group_id uuid,number int,unit_id text,x int,y int,rotation int) JOIN qp_tables_b5_private.geometry_units(target_geometry) o USING(unit_id) WHERE z.number<>o.n OR z.x<>o.x OR z.y<>o.y OR z.rotation<>0) THEN RAISE EXCEPTION 'QP_INVALID_RESET' USING ERRCODE='23514'; END IF;
 old_data:=public.qp_b5_read(p_date,p_service);
 SET CONSTRAINTS public.table_groups_layout_id_table_number_key DEFERRED;
 UPDATE public.table_groups g SET table_number=NULL,retired_at=clock_timestamp(),retired_snapshot=snap.value
 FROM jsonb_array_elements(old_data->'groups') snap(value)
 WHERE g.layout_id=l.id AND g.user_id=u AND g.retired_at IS NULL AND g.id=(snap.value->>'id')::uuid
 AND NOT EXISTS(SELECT 1 FROM jsonb_to_recordset(p_members) AS z(group_id uuid) WHERE z.group_id=g.id);
 INSERT INTO public.table_groups(id,user_id,layout_id,table_number) SELECT DISTINCT z.group_id,u,l.id,z.number FROM jsonb_to_recordset(p_members) AS z(group_id uuid,number int,unit_id text,x int,y int,rotation int) ON CONFLICT(id) DO UPDATE SET table_number=EXCLUDED.table_number WHERE public.table_groups.user_id=u AND public.table_groups.layout_id=l.id;
 UPDATE public.table_group_members m SET group_id=z.group_id,x=z.x,y=z.y,rotation=z.rotation FROM jsonb_to_recordset(p_members) AS z(group_id uuid,number int,unit_id text,x int,y int,rotation int) WHERE m.layout_id=l.id AND m.user_id=u AND m.unit_id=z.unit_id;
 -- No group UUID is deleted; prior snapshots and foreign keys survive.
 UPDATE public.events e SET table_number=g.table_number,updated_by=p_device FROM public.table_groups g WHERE e.table_group_id=g.id AND e.user_id=u AND g.user_id=u AND g.layout_id=l.id AND g.retired_at IS NULL AND e.table_number IS DISTINCT FROM g.table_number;
 SET CONSTRAINTS public.table_groups_layout_id_table_number_key IMMEDIATE;
 UPDATE public.table_layouts SET revision=revision+1,geometry_version=target_geometry WHERE id=l.id AND user_id=u;
 new_data:=public.qp_b5_read(p_date,p_service);
 INSERT INTO public.table_history(user_id,layout_id,device_id,action,old_data,new_data) VALUES(u,l.id,p_device,CASE WHEN p_action='reset_g2' THEN 'reset' ELSE p_action END,old_data,new_data);
 RETURN new_data;
END $function$
;


CREATE TEMP TABLE qp_b961_layout_before ON COMMIT DROP AS SELECT * FROM public.table_layouts;
CREATE TEMP TABLE qp_b961_history_before ON COMMIT DROP AS SELECT * FROM public.table_history;
CREATE TEMP TABLE qp_b961_preserve ON COMMIT DROP AS
 SELECT 'members' k,count(*) n,md5(coalesce(string_agg(md5(to_jsonb(t)::text),',' ORDER BY layout_id,unit_id),'')) h FROM public.table_group_members t
 UNION ALL SELECT 'groups',count(*),md5(coalesce(string_agg(md5(to_jsonb(t)::text),',' ORDER BY id),'')) FROM public.table_groups t
 UNION ALL SELECT 'events',count(*),md5(coalesce(string_agg(md5(to_jsonb(t)::text),',' ORDER BY id),'')) FROM public.events t
 UNION ALL SELECT 'occupancy',count(*),md5(coalesce(string_agg(md5(to_jsonb(t)::text),',' ORDER BY id),'')) FROM public.table_occupancy t
 UNION ALL SELECT 'units',count(*),md5(coalesce(string_agg(md5(to_jsonb(t)::text),',' ORDER BY user_id,unit_id),'')) FROM public.table_units t;
CREATE TEMP TABLE qp_b961_outcome(id uuid PRIMARY KEY,result text) ON COMMIT DROP;
DO $bulk$ DECLARE r record; result text; BEGIN
 FOR r IN SELECT id FROM public.table_layouts WHERE geometry_version=1 AND closed_at IS NULL AND clock_timestamp()<qp_tables_b5_private.b6_cutoff(service_date,service) ORDER BY user_id,id LOOP
  result:=qp_tables_b5_private.upgrade_geometry_g2(r.id);
  IF result NOT IN ('upgraded','incompatible','closed') THEN RAISE EXCEPTION 'QP_GEOMETRY_UNEXPECTED_RESULT'; END IF;
  INSERT INTO pg_temp.qp_b961_outcome VALUES(r.id,result);
 END LOOP;
END $bulk$;
DO $assert$ DECLARE matched integer; BEGIN
 SELECT count(*) INTO matched FROM (
 SELECT 'members' k,count(*) n,md5(coalesce(string_agg(md5(to_jsonb(t)::text),',' ORDER BY layout_id,unit_id),'')) h FROM public.table_group_members t
 UNION ALL SELECT 'groups',count(*),md5(coalesce(string_agg(md5(to_jsonb(t)::text),',' ORDER BY id),'')) FROM public.table_groups t
 UNION ALL SELECT 'events',count(*),md5(coalesce(string_agg(md5(to_jsonb(t)::text),',' ORDER BY id),'')) FROM public.events t
 UNION ALL SELECT 'occupancy',count(*),md5(coalesce(string_agg(md5(to_jsonb(t)::text),',' ORDER BY id),'')) FROM public.table_occupancy t
 UNION ALL SELECT 'units',count(*),md5(coalesce(string_agg(md5(to_jsonb(t)::text),',' ORDER BY user_id,unit_id),'')) FROM public.table_units t
 ) q JOIN pg_temp.qp_b961_preserve b USING(k,n,h);
 IF matched<>5 THEN RAISE EXCEPTION 'QP_B961_PRESERVATION'; END IF;
 IF EXISTS(SELECT 1 FROM pg_temp.qp_b961_layout_before b LEFT JOIN public.table_layouts l USING(id) LEFT JOIN pg_temp.qp_b961_outcome o USING(id)
 WHERE l.id IS NULL OR (CASE WHEN o.result='upgraded' THEN (to_jsonb(l)-'revision'-'geometry_version') IS DISTINCT FROM (to_jsonb(b)-'revision'-'geometry_version') OR l.revision<>b.revision+1 OR l.geometry_version<>2 ELSE to_jsonb(l) IS DISTINCT FROM to_jsonb(b) END))
 OR (SELECT count(*) FROM public.table_layouts)<>(SELECT count(*) FROM pg_temp.qp_b961_layout_before) THEN RAISE EXCEPTION 'QP_B961_LAYOUT_DRIFT'; END IF;
 IF EXISTS(SELECT * FROM pg_temp.qp_b961_history_before EXCEPT SELECT * FROM public.table_history) OR
 (SELECT count(*) FROM public.table_history)-(SELECT count(*) FROM pg_temp.qp_b961_history_before)<>(SELECT count(*) FROM pg_temp.qp_b961_outcome WHERE result='upgraded') OR
 EXISTS(SELECT 1 FROM pg_temp.qp_b961_outcome o WHERE o.result='upgraded' AND NOT EXISTS(SELECT 1 FROM public.table_history h WHERE h.layout_id=o.id AND h.action='geometry_upgrade' AND h.device_id IS NULL AND h.old_data->>'geometry_version'='1' AND h.new_data->>'geometry_version'='2' AND NOT EXISTS(SELECT 1 FROM pg_temp.qp_b961_history_before b WHERE b.id=h.id))) THEN RAISE EXCEPTION 'QP_B961_HISTORY_DRIFT'; END IF;
 IF has_function_privilege('authenticated','qp_tables_b5_private.upgrade_geometry_g2(uuid)','EXECUTE') OR has_function_privilege('anon','qp_tables_b5_private.upgrade_geometry_g2(uuid)','EXECUTE') OR has_function_privilege('service_role','qp_tables_b5_private.upgrade_geometry_g2(uuid)','EXECUTE') THEN RAISE EXCEPTION 'QP_B961_ACL'; END IF;
END $assert$;
