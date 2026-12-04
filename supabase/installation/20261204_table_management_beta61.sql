-- CANDIDATO rev.1, NÃO EXECUTADO. BUG-B6-001. Apenas TEST após autorização e backup.
-- Não reinstala B6 nem agenda cron. UUIDs retirados permanecem como referências históricas.
BEGIN;
SET LOCAL lock_timeout='5s';
SET LOCAL statement_timeout='60s';
LOCK TABLE public.events,public.table_layouts,public.table_groups,public.table_group_members,public.table_occupancy,public.table_history IN ACCESS EXCLUSIVE MODE;
DO $pre$
DECLARE r record;
BEGIN
 IF current_user<>'postgres' OR to_regclass('qp_tables_b5_private.b61_original_functions') IS NOT NULL THEN RAISE EXCEPTION 'QP_B61_BASE_CHANGED'; END IF;
 IF EXISTS(SELECT 1 FROM cron.job WHERE jobname='qpetiscos-test-close-table-services-b6') THEN RAISE EXCEPTION 'QP_B61_CRON_MUST_BE_ABSENT'; END IF;
 FOR r IN SELECT * FROM (VALUES
 ('public.qp_b5_read(date,text)','9e7718159bcb4b1437a79c945b3a514d'),
 ('public.qp_guard_event_table_group()','8426efd3f0bd5370d2e1327ab71c8d01'),
 ('qp_tables_b5_private.save_layout(date,text,uuid,bigint,jsonb,text)','f43cca2da4f2a618e37f573968c17f55'),
 ('qp_tables_b5_private.b6_normalize_event()','18cbeb64ceaf77c448ee3497f91c8080'),
 ('qp_tables_b5_private.b6_occupy(uuid,uuid,uuid,uuid,uuid,timestamp with time zone)','24c1dfd45373f795f1944567efa78122')
 ) AS v(sig,hash) LOOP
 IF md5(pg_get_functiondef(to_regprocedure(r.sig))) IS DISTINCT FROM r.hash THEN RAISE EXCEPTION 'QP_B61_HASH %',r.sig; END IF;
 END LOOP;
 IF EXISTS(SELECT 1 FROM public.table_groups g WHERE g.table_number IS NULL OR NOT EXISTS(SELECT 1 FROM public.table_group_members m WHERE m.group_id=g.id AND m.user_id=g.user_id)) THEN RAISE EXCEPTION 'QP_B61_GROUP_INTEGRITY'; END IF;
 IF EXISTS(SELECT 1 FROM public.events e JOIN public.table_groups g ON g.id=e.table_group_id AND g.user_id=e.user_id WHERE e.table_number IS DISTINCT FROM g.table_number) THEN RAISE EXCEPTION 'QP_B61_ASSIGNMENT_INTEGRITY'; END IF;
END $pre$;
CREATE TABLE qp_tables_b5_private.b61_original_functions(sig text PRIMARY KEY,definition text NOT NULL);
ALTER TABLE qp_tables_b5_private.b61_original_functions ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON qp_tables_b5_private.b61_original_functions FROM PUBLIC,anon,authenticated;
INSERT INTO qp_tables_b5_private.b61_original_functions SELECT sig,pg_get_functiondef(to_regprocedure(sig)) FROM (VALUES
 ('public.qp_b5_read(date,text)'),('public.qp_guard_event_table_group()'),('qp_tables_b5_private.save_layout(date,text,uuid,bigint,jsonb,text)'),('qp_tables_b5_private.b6_normalize_event()'),('qp_tables_b5_private.b6_occupy(uuid,uuid,uuid,uuid,uuid,timestamp with time zone)')) v(sig);
-- NULL operational number frees the existing deferrable unique key. Historical number and geometry stay in snapshot.
ALTER TABLE public.table_groups ALTER COLUMN table_number DROP NOT NULL,
 ADD COLUMN retired_at timestamptz, ADD COLUMN retired_snapshot jsonb,
 ADD CONSTRAINT qp_b61_group_lifecycle CHECK((retired_at IS NULL AND table_number IS NOT NULL AND retired_snapshot IS NULL) OR (retired_at IS NOT NULL AND table_number IS NULL AND retired_snapshot IS NOT NULL AND jsonb_typeof(retired_snapshot)='object' AND retired_snapshot ? 'number' AND retired_snapshot ? 'members'));
-- Small deterministic patches on the exact archived, verified B6 functions. Fail closed if any anchor changes.
DO $patch$
DECLARE src text; a text; b text; item record;
BEGIN
 FOR item IN SELECT * FROM qp_tables_b5_private.b61_original_functions ORDER BY sig LOOP
  src:=item.definition;
  IF item.sig='public.qp_b5_read(date,text)' THEN
   a:='FROM public.table_groups g WHERE g.layout_id=l.id AND g.user_id=l.user_id'; b:=a||' AND g.retired_at IS NULL';
   IF (length(src)-length(replace(src,a,'')))/length(a)<>1 THEN RAISE EXCEPTION 'QP_B61_READ_ANCHOR'; END IF; src:=replace(src,a,b);
  ELSIF item.sig='qp_tables_b5_private.save_layout(date,text,uuid,bigint,jsonb,text)' THEN
   a:='g.user_id<>u OR g.layout_id<>l.id'; b:=a||' OR g.retired_at IS NOT NULL';
   IF (length(src)-length(replace(src,a,'')))/length(a)<>1 THEN RAISE EXCEPTION 'QP_B61_UUID_ANCHOR'; END IF; src:=replace(src,a,b);
   a:='FROM public.events e JOIN public.table_groups g ON g.id=e.table_group_id AND g.user_id=e.user_id WHERE g.layout_id=l.id AND (';
   b:=$a$FROM public.table_groups g WHERE g.layout_id=l.id AND g.user_id=u AND g.retired_at IS NULL AND (EXISTS(SELECT 1 FROM public.events e WHERE e.table_group_id=g.id AND e.user_id=u AND NOT e.completed AND e.deleted_at IS NULL) OR EXISTS(SELECT 1 FROM public.table_occupancy o WHERE o.group_id=g.id AND o.user_id=u AND o.released_at IS NULL)) AND ($a$;
   IF (length(src)-length(replace(src,a,'')))/length(a)<>1 THEN RAISE EXCEPTION 'QP_B61_PROTECT_ANCHOR'; END IF; src:=replace(src,a,b);
   a:=$a$IF EXISTS(SELECT 1 FROM public.table_occupancy o JOIN public.table_groups g ON g.id=o.group_id AND g.user_id=o.user_id WHERE g.layout_id=l.id AND NOT EXISTS(SELECT 1 FROM jsonb_to_recordset(p_members) AS z(group_id uuid) WHERE z.group_id=g.id)) THEN RAISE EXCEPTION 'QP_HISTORICAL_GROUP_PROTECTED' USING ERRCODE='23514'; END IF;$a$;
   IF (length(src)-length(replace(src,a,'')))/length(a)<>1 THEN RAISE EXCEPTION 'QP_B61_HISTORY_ANCHOR'; END IF; src:=replace(src,a,'-- Historical groups are retired instead of deleted.');
   a:='SET CONSTRAINTS public.table_groups_layout_id_table_number_key DEFERRED;';
   b:=a||$a$
 UPDATE public.table_groups g SET table_number=NULL,retired_at=clock_timestamp(),retired_snapshot=snap.value
 FROM jsonb_array_elements(old_data->'groups') snap(value)
 WHERE g.layout_id=l.id AND g.user_id=u AND g.retired_at IS NULL AND g.id=(snap.value->>'id')::uuid
 AND NOT EXISTS(SELECT 1 FROM jsonb_to_recordset(p_members) AS z(group_id uuid) WHERE z.group_id=g.id);$a$;
   IF (length(src)-length(replace(src,a,'')))/length(a)<>1 THEN RAISE EXCEPTION 'QP_B61_RETIRE_ANCHOR'; END IF; src:=replace(src,a,b);
   a:='DELETE FROM public.table_groups g WHERE g.layout_id=l.id AND g.user_id=u AND NOT EXISTS(SELECT 1 FROM jsonb_to_recordset(p_members) AS z(group_id uuid) WHERE z.group_id=g.id);';
   IF (length(src)-length(replace(src,a,'')))/length(a)<>1 THEN RAISE EXCEPTION 'QP_B61_DELETE_ANCHOR'; END IF; src:=replace(src,a,'-- No group UUID is deleted; prior snapshots and foreign keys survive.');
   a:='AND g.layout_id=l.id AND e.table_number IS DISTINCT FROM g.table_number;'; b:='AND g.layout_id=l.id AND g.retired_at IS NULL AND e.table_number IS DISTINCT FROM g.table_number;';
   IF (length(src)-length(replace(src,a,'')))/length(a)<>1 THEN RAISE EXCEPTION 'QP_B61_RENUMBER_ANCHOR'; END IF; src:=replace(src,a,b);
  ELSIF item.sig='public.qp_guard_event_table_group()' THEN
   a:='g0.table_number INTO g'; b:='g0.table_number,g0.retired_at,g0.retired_snapshot INTO g';
   IF (length(src)-length(replace(src,a,'')))/length(a)<>1 THEN RAISE EXCEPTION 'QP_B61_GUARD_SELECT'; END IF; src:=replace(src,a,b);
   a:='IF NOT FOUND OR g.service_date IS DISTINCT FROM NEW.event_date';
   b:=$a$IF FOUND AND g.retired_at IS NOT NULL THEN
  IF TG_OP='UPDATE' THEN
   IF (OLD.completed OR OLD.deleted_at IS NOT NULL) AND NEW.table_group_id IS NOT DISTINCT FROM OLD.table_group_id AND NEW.table_number IS NOT DISTINCT FROM OLD.table_number AND NEW.table_number=(g.retired_snapshot->>'number')::int AND NEW.event_date IS NOT DISTINCT FROM OLD.event_date AND g.service_date=NEW.event_date AND g.service=(CASE WHEN NEW.event_time<TIME '15:00' THEN 'lunch' ELSE 'dinner' END) THEN
    RETURN NEW; -- final status is checked after qp_sync_service_status by b6_normalize_event
   END IF;
  END IF;
  RAISE EXCEPTION 'QP_HISTORICAL_ASSIGNMENT' USING ERRCODE='23514';
 END IF;
 IF NOT FOUND OR g.service_date IS DISTINCT FROM NEW.event_date$a$;
   IF (length(src)-length(replace(src,a,'')))/length(a)<>1 THEN RAISE EXCEPTION 'QP_B61_GUARD_ANCHOR'; END IF; src:=replace(src,a,b);
  ELSIF item.sig='qp_tables_b5_private.b6_normalize_event()' THEN
   a:=E' RETURN NEW;\nEND';
   b:=$a$ -- A restored/reopened pending reservation must never point to a retired UUID.
 IF NEW.type='reserva' AND NEW.table_group_id IS NOT NULL AND NOT NEW.completed AND NEW.deleted_at IS NULL AND EXISTS(SELECT 1 FROM public.table_groups g WHERE g.id=NEW.table_group_id AND g.user_id=NEW.user_id AND g.retired_at IS NOT NULL) THEN
  RAISE EXCEPTION 'QP_HISTORICAL_ASSIGNMENT' USING ERRCODE='23514';
 END IF;
 RETURN NEW;
END$a$;
   IF (length(src)-length(replace(src,a,'')))/length(a)<>1 THEN RAISE EXCEPTION 'QP_B61_NORMALIZE_ANCHOR'; END IF; src:=replace(src,a,b);
  ELSIF item.sig='qp_tables_b5_private.b6_occupy(uuid,uuid,uuid,uuid,uuid,timestamp with time zone)' THEN
   a:='JOIN public.table_groups g ON g.id=gid AND g.user_id=u'; b:=a||' AND g.retired_at IS NULL';
   IF (length(src)-length(replace(src,a,'')))/length(a)<>1 THEN RAISE EXCEPTION 'QP_B61_OCCUPY_ANCHOR'; END IF; src:=replace(src,a,b);
  ELSE RAISE EXCEPTION 'QP_B61_UNKNOWN_FUNCTION'; END IF;
  EXECUTE src;
 END LOOP;
END $patch$;
-- The original authenticated wrappers, RLS, triggers and cron remain unchanged.
COMMIT;
