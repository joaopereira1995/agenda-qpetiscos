-- CANDIDATO B6 rev.0, NÃO EXECUTADO. Só TEST, depois de backup e autorização explícita.
-- Não usar db push. A identificação TEST é verificada no conector, não pelo SQL.
BEGIN;
SET LOCAL lock_timeout='5s';
SET LOCAL statement_timeout='60s';
DO $pre$
DECLARE r record; actual text;
BEGIN
 IF current_user<>'postgres' THEN RAISE EXCEPTION 'QP_B6_REVIEW_OWNER'; END IF;
 FOR r IN SELECT * FROM (VALUES
 ('public.qp_b5_read(date,text)','9e7718159bcb4b1437a79c945b3a514d'),
 ('public.qp_guard_event_table_group()','8426efd3f0bd5370d2e1327ab71c8d01'),
 ('public.qp_sync_service_status()','ae25fa9cfd7ec37bdd8c048da13bad86'),
 ('public.qp_auto_complete_events()','1435a2c6b4e0eef19ca5bfb00b207e8a'),
 ('public.log_event_changes()','866fd227743187bd964fd4bac17cad7a'),
 ('qp_tables_b5_private.lock_owner(uuid)','31b8e54492695ab7a8a5e6300437620f'),
 ('qp_tables_b5_private.actor(uuid)','66c2d68f1ea1b1550785b0e221a5483e'),
 ('qp_tables_b5_private.init_layout(date,text,uuid)','73da602abf175c83b3f7f2b43b7dc5ab'),
 ('qp_tables_b5_private.save_layout(date,text,uuid,bigint,jsonb,text)','f7e179f79c887823f8535e9a193fa765')
 ) AS v(sig,hash) LOOP
  SELECT md5(pg_get_functiondef(to_regprocedure(r.sig))) INTO actual;
  IF actual IS DISTINCT FROM r.hash THEN RAISE EXCEPTION 'QP_B6_BASE_HASH_MISMATCH %',r.sig; END IF;
 END LOOP;
 IF (SELECT count(*) FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace WHERE n.nspname='public' AND c.relname IN ('table_layouts','table_units','table_groups','table_group_members','table_occupancy','table_history') AND c.relrowsecurity AND has_table_privilege('authenticated',c.oid,'SELECT') AND NOT has_table_privilege('authenticated',c.oid,'INSERT') AND NOT has_table_privilege('authenticated',c.oid,'UPDATE') AND NOT has_table_privilege('authenticated',c.oid,'DELETE') AND NOT has_table_privilege('anon',c.oid,'SELECT'))<>6 THEN RAISE EXCEPTION 'QP_B6_RLS_OR_GRANTS_CHANGED'; END IF;
 IF (SELECT count(*) FROM pg_index i JOIN pg_class c ON c.oid=i.indexrelid WHERE i.indrelid='public.table_occupancy'::regclass AND c.relname IN ('table_occupancy_active_group','table_occupancy_active_event') AND i.indisunique AND i.indisvalid AND pg_get_expr(i.indpred,i.indrelid)='(released_at IS NULL)')<>2 THEN RAISE EXCEPTION 'QP_B6_ACTIVE_INDEX_CHANGED'; END IF;
 IF NOT EXISTS(SELECT 1 FROM pg_publication_tables WHERE pubname='supabase_realtime' AND schemaname='public' AND tablename='table_layouts') THEN RAISE EXCEPTION 'QP_B6_LAYOUT_PUBLICATION_MISSING'; END IF;
 IF NOT EXISTS(SELECT 1 FROM pg_trigger WHERE tgrelid='public.notification_queue'::regclass AND tgname='qp_wake_notification_worker' AND tgenabled='O') THEN RAISE EXCEPTION 'QP_B6_NOTIFICATION_GUARD_CHANGED'; END IF;
 IF to_regclass('qp_tables_b5_private.b6_original_functions') IS NOT NULL OR EXISTS(SELECT 1 FROM public.table_occupancy) THEN RAISE EXCEPTION 'QP_B6_ALREADY_USED_OR_INSTALLED'; END IF;
 IF EXISTS(SELECT 1 FROM cron.job WHERE jobname='qpetiscos-test-close-table-services-b6') THEN RAISE EXCEPTION 'QP_B6_CRON_EXISTS'; END IF;
 IF EXISTS(SELECT 1 FROM public.events WHERE type='reserva' AND table_number IS NOT NULL AND table_group_id IS NULL AND (event_date+CASE WHEN event_time<TIME '15:00' THEN TIME '15:00' ELSE TIME '22:00' END) AT TIME ZONE 'Europe/Lisbon'>clock_timestamp()) THEN RAISE EXCEPTION 'QP_B6_LEGACY_OPEN_REVIEW'; END IF;
 IF EXISTS(SELECT 1 FROM public.events e JOIN public.table_groups g ON g.id=e.table_group_id AND g.user_id=e.user_id JOIN public.table_layouts l ON l.id=g.layout_id AND l.user_id=g.user_id WHERE e.type<>'reserva' OR e.table_number IS DISTINCT FROM g.table_number OR e.event_date IS DISTINCT FROM l.service_date OR (CASE WHEN e.event_time<TIME '15:00' THEN 'lunch' ELSE 'dinner' END) IS DISTINCT FROM l.service) THEN RAISE EXCEPTION 'QP_B6_BAD_LINKS'; END IF;
END $pre$;
-- Exclusive short DDL gate; prevents event changes between precheck and trigger installation.
LOCK TABLE public.events,public.table_layouts,public.table_groups,public.table_occupancy,public.table_history IN ACCESS EXCLUSIVE MODE;
DO $again$ BEGIN
 IF EXISTS(SELECT 1 FROM public.table_occupancy) OR EXISTS(SELECT 1 FROM public.events WHERE type='reserva' AND table_number IS NOT NULL AND table_group_id IS NULL AND (event_date+CASE WHEN event_time<TIME '15:00' THEN TIME '15:00' ELSE TIME '22:00' END) AT TIME ZONE 'Europe/Lisbon'>clock_timestamp()) THEN RAISE EXCEPTION 'QP_B6_BASE_CHANGED'; END IF;
END $again$;
CREATE TABLE qp_tables_b5_private.b6_original_functions(name text PRIMARY KEY,definition text NOT NULL);
REVOKE ALL ON qp_tables_b5_private.b6_original_functions FROM PUBLIC,anon,authenticated;
INSERT INTO qp_tables_b5_private.b6_original_functions VALUES
 ('init',pg_get_functiondef('qp_tables_b5_private.init_layout(date,text,uuid)'::regprocedure)),
 ('save',pg_get_functiondef('qp_tables_b5_private.save_layout(date,text,uuid,bigint,jsonb,text)'::regprocedure));
-- Immutable historical identity with explicit release causes and restoration barriers.
ALTER TABLE public.table_occupancy ADD COLUMN release_reason text,
 ADD COLUMN predecessor_id uuid,
 ADD COLUMN invalidated_at timestamptz,
 ADD COLUMN event_snapshot jsonb,
 ADD COLUMN group_snapshot jsonb,
 ADD COLUMN occupied_by uuid,
 ADD COLUMN released_by uuid;
ALTER TABLE public.table_occupancy ADD CONSTRAINT qp_b6_occupancy_owner_key UNIQUE(id,user_id),
 ADD CONSTRAINT qp_b6_predecessor_fk FOREIGN KEY(predecessor_id,user_id) REFERENCES public.table_occupancy(id,user_id),
 ADD CONSTRAINT qp_b6_occupied_by_fk FOREIGN KEY(occupied_by,user_id) REFERENCES public.devices(id,user_id),
 ADD CONSTRAINT qp_b6_released_by_fk FOREIGN KEY(released_by,user_id) REFERENCES public.devices(id,user_id),
 ADD CONSTRAINT qp_b6_release_reason_check CHECK((released_at IS NULL AND release_reason IS NULL) OR (released_at IS NOT NULL AND release_reason IS NOT NULL AND release_reason IN ('superseded','manual','reopened','deleted','closed'))),
 ADD CONSTRAINT qp_b6_snapshot_check CHECK(event_snapshot IS NOT NULL AND group_snapshot IS NOT NULL AND occupied_by IS NOT NULL),
 ADD CONSTRAINT qp_b6_predecessor_check CHECK(predecessor_id IS DISTINCT FROM id);
CREATE INDEX qp_b6_predecessor_idx ON public.table_occupancy(predecessor_id,user_id);
CREATE INDEX qp_b6_open_layout_idx ON public.table_layouts(service_date,service,user_id) WHERE closed_at IS NULL;
-- If no system device exists for a new owner, only server close history can have null actor.
ALTER TABLE public.table_history ALTER COLUMN device_id DROP NOT NULL;
ALTER TABLE public.table_history ADD CONSTRAINT qp_b6_history_actor_check CHECK(device_id IS NOT NULL OR action='close_service');
CREATE FUNCTION qp_tables_b5_private.b6_now() RETURNS timestamptz LANGUAGE sql VOLATILE SET search_path='' AS $$ SELECT clock_timestamp() $$;
CREATE FUNCTION qp_tables_b5_private.b6_cutoff(d date,s text) RETURNS timestamptz LANGUAGE sql IMMUTABLE STRICT SET search_path='' AS $$ SELECT (d+CASE WHEN s='lunch' THEN TIME '15:00' WHEN s='dinner' THEN TIME '22:00' END) AT TIME ZONE 'Europe/Lisbon' $$;
CREATE FUNCTION qp_tables_b5_private.b6_eligible(d date,s text,t timestamptz) RETURNS boolean LANGUAGE sql STABLE STRICT SET search_path='' AS $$ SELECT d=(t AT TIME ZONE 'Europe/Lisbon')::date AND t<qp_tables_b5_private.b6_cutoff(d,s) AND (s='lunch' OR (s='dinner' AND (t AT TIME ZONE 'Europe/Lisbon')::time>=TIME '15:00')) $$;
-- Read-only public RPC. No writes or historical materialization. A missing layout is explicit.
-- The public invoker uses RLS, not a privileged helper, and has no access to the private clock.
CREATE FUNCTION public.qp_b6_read(p_date date,p_service text) RETURNS jsonb LANGUAGE sql STABLE SECURITY INVOKER SET search_path='' AS $$
 WITH layout AS (SELECT * FROM public.table_layouts WHERE user_id=auth.uid() AND service_date=p_date AND service=p_service),
 cut AS (SELECT (p_date+CASE WHEN p_service='lunch' THEN TIME '15:00' WHEN p_service='dinner' THEN TIME '22:00' END) AT TIME ZONE 'Europe/Lisbon' AS cutoff),
 state AS (SELECT (SELECT closed_at IS NOT NULL FROM layout) IS TRUE OR statement_timestamp()>=(SELECT cutoff FROM cut) AS closed),
 base AS (SELECT public.qp_b5_read(p_date,p_service) AS snapshot)
 SELECT jsonb_build_object('layout',base.snapshot,'closed',state.closed,'cutoff_at',cut.cutoff,'server_time',statement_timestamp(),
 'occupancies',coalesce((SELECT jsonb_agg(jsonb_build_object('id',o.id,'group_id',o.group_id,'event_id',e.id,'name',e.name,'time',e.event_time,'occupied_at',o.occupied_at) ORDER BY o.group_id) FROM public.table_occupancy o JOIN public.table_groups g ON g.id=o.group_id AND g.user_id=o.user_id JOIN layout l ON l.id=g.layout_id AND l.user_id=g.user_id JOIN public.events e ON e.id=o.event_id AND e.user_id=o.user_id WHERE o.released_at IS NULL AND NOT state.closed),'[]'::jsonb),
 'pending',coalesce((SELECT jsonb_agg(jsonb_build_object('id',e.id,'group_id',e.table_group_id,'number',e.table_number,'name',e.name,'time',e.event_time,'people',e.people_count) ORDER BY e.event_time,e.id) FROM public.events e WHERE e.user_id=auth.uid() AND e.type='reserva' AND e.event_date=p_date AND (CASE WHEN e.event_time<TIME '15:00' THEN 'lunch' ELSE 'dinner' END)=p_service AND NOT e.completed AND e.deleted_at IS NULL),'[]'::jsonb))
 FROM base,cut,state WHERE auth.uid() IS NOT NULL AND p_date IS NOT NULL AND p_service IN ('lunch','dinner')
$$;
-- Keep B5 RPC names and full geometry validation. Exact guarded patches on archived definitions.
DO $patch$
DECLARE src text; anchor text; replacement text;
BEGIN
 SELECT definition INTO src FROM qp_tables_b5_private.b6_original_functions WHERE name='init';
 anchor:='IF FOUND THEN RETURN public.qp_b5_read(p_date,p_service); END IF;';
 IF (length(src)-length(replace(src,anchor,'')))/length(anchor)<>1 THEN RAISE EXCEPTION 'QP_B6_INIT_ANCHOR'; END IF;
 src:=replace(src,anchor,anchor||$a$
 IF qp_tables_b5_private.b6_now()>=qp_tables_b5_private.b6_cutoff(p_date,p_service) THEN RAISE EXCEPTION 'QP_SERVICE_CLOSED' USING ERRCODE='23514'; END IF;$a$);
 EXECUTE src;
 SELECT definition INTO src FROM qp_tables_b5_private.b6_original_functions WHERE name='save';
 anchor:='IF EXISTS(SELECT 1 FROM public.table_occupancy o JOIN public.table_groups g ON g.id=o.group_id AND g.user_id=o.user_id WHERE g.layout_id=l.id) THEN RAISE EXCEPTION ''QP_OCCUPANCY_REQUIRES_BETA6'' USING ERRCODE=''23514''; END IF;';
 IF (length(src)-length(replace(src,anchor,'')))/length(anchor)<>1 THEN RAISE EXCEPTION 'QP_B6_SAVE_ANCHOR'; END IF;
 src:=replace(src,anchor,$a$IF qp_tables_b5_private.b6_now()>=qp_tables_b5_private.b6_cutoff(p_date,p_service) THEN RAISE EXCEPTION 'QP_SERVICE_CLOSED' USING ERRCODE='23514'; END IF;$a$);
 anchor:='IF p_action=''reset'' AND EXISTS';
 IF (length(src)-length(replace(src,anchor,'')))/length(anchor)<>1 THEN RAISE EXCEPTION 'QP_B6_RESET_ANCHOR'; END IF;
 replacement:=$a$-- Retain historical FK group identity, but do not freeze other tables.
 IF EXISTS(SELECT 1 FROM public.table_occupancy o JOIN public.table_groups g ON g.id=o.group_id AND g.user_id=o.user_id WHERE g.layout_id=l.id AND NOT EXISTS(SELECT 1 FROM jsonb_to_recordset(p_members) AS z(group_id uuid) WHERE z.group_id=g.id)) THEN RAISE EXCEPTION 'QP_HISTORICAL_GROUP_PROTECTED' USING ERRCODE='23514'; END IF;
 IF p_action='reset' AND EXISTS$a$;
 src:=replace(src,anchor,replacement);
 EXECUTE src;
END $patch$;
-- Bridge old number-only clients on a new, open/future original layout.
-- Never recursively update events from a row trigger. If any OTHER legacy row exists, fail closed for review.
-- Historical legacy rows remain unchanged. Managed-number-only edits are rejected by the existing B5 guard.
CREATE FUNCTION qp_tables_b5_private.b6_legacy_bridge() RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE s text; lid uuid; r record; gid uuid; selected_gid uuid; u uuid:=auth.uid();
BEGIN
 IF NEW.type<>'reserva' OR NEW.table_number IS NULL OR NEW.table_group_id IS NOT NULL THEN RETURN NEW; END IF;
 s:=qp_tables_b5_private.service_for(NEW.event_time);
 IF qp_tables_b5_private.b6_now()>=qp_tables_b5_private.b6_cutoff(NEW.event_date,s) THEN RETURN NEW; END IF;
 IF NEW.table_number NOT BETWEEN 1 AND 8 THEN RAISE EXCEPTION 'QP_LEGACY_TABLE_REQUIRES_REVIEW' USING ERRCODE='23514'; END IF;
 IF u IS NULL OR u IS DISTINCT FROM NEW.user_id OR NOT EXISTS(SELECT 1 FROM public.devices WHERE id=NEW.updated_by AND user_id=u AND platform<>'system') THEN RAISE EXCEPTION 'QP_DEVICE_NOT_AUTHORIZED' USING ERRCODE='42501'; END IF;
 PERFORM qp_tables_b5_private.lock_owner(u);
 IF EXISTS(SELECT 1 FROM public.table_layouts WHERE user_id=u AND service_date=NEW.event_date AND service=s) THEN RETURN NEW; END IF;
 IF EXISTS(SELECT 1 FROM public.events e WHERE e.user_id=u AND e.event_date=NEW.event_date AND e.type='reserva' AND qp_tables_b5_private.service_for(e.event_time)=s AND e.table_number IS NOT NULL AND e.table_group_id IS NULL AND e.id IS DISTINCT FROM NEW.id) THEN RAISE EXCEPTION 'QP_B6_LEGACY_OPEN_REVIEW' USING ERRCODE='23514'; END IF;
 INSERT INTO public.table_units(user_id,unit_id,x,y,w,h) SELECT u,o.unit_id,o.x,o.y,o.w,o.h FROM qp_tables_b5_private.original_units() o ON CONFLICT(user_id,unit_id) DO NOTHING;
 INSERT INTO public.table_layouts(user_id,service_date,service) VALUES(u,NEW.event_date,s) RETURNING id INTO lid;
 FOR r IN SELECT DISTINCT n FROM qp_tables_b5_private.original_units() ORDER BY n LOOP
  INSERT INTO public.table_groups(user_id,layout_id,table_number) VALUES(u,lid,r.n) RETURNING id INTO gid;
  INSERT INTO public.table_group_members(user_id,layout_id,group_id,unit_id,x,y,rotation) SELECT u,lid,gid,o.unit_id,o.x,o.y,0 FROM qp_tables_b5_private.original_units() o WHERE o.n=r.n;
  IF r.n=NEW.table_number THEN selected_gid:=gid; END IF;
 END LOOP;
 NEW.table_group_id:=selected_gid;
 INSERT INTO public.table_history(user_id,layout_id,device_id,action,new_data) VALUES(u,lid,NEW.updated_by,'initialize',public.qp_b5_read(NEW.event_date,s));
 RETURN NEW;
END $$;
CREATE TRIGGER qp_b6_legacy_bridge BEFORE INSERT OR UPDATE ON public.events FOR EACH ROW EXECUTE FUNCTION qp_tables_b5_private.b6_legacy_bridge();
-- Runs AFTER qp_sync_service_status (alphabetical order of same-kind triggers).
-- Preserve system auto-completion; prevent sticky auto_completed on human reopen/recomplete.
CREATE FUNCTION qp_tables_b5_private.b6_normalize_event() RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE u uuid:=auth.uid();
BEGIN
 IF TG_OP='INSERT' AND u IS NOT NULL THEN NEW.auto_completed:=false; END IF;
 IF TG_OP='UPDATE' THEN
  IF u IS NOT NULL AND NEW.completed IS NOT DISTINCT FROM OLD.completed AND NEW.auto_completed IS DISTINCT FROM OLD.auto_completed THEN RAISE EXCEPTION 'QP_AUTO_COMPLETION_SYSTEM_ONLY' USING ERRCODE='42501'; END IF;
  IF u IS NOT NULL AND NEW.completed IS DISTINCT FROM OLD.completed THEN
   IF u IS DISTINCT FROM NEW.user_id OR NOT EXISTS(SELECT 1 FROM public.devices WHERE id=NEW.updated_by AND user_id=u AND platform<>'system') THEN RAISE EXCEPTION 'QP_DEVICE_NOT_AUTHORIZED' USING ERRCODE='42501'; END IF;
   NEW.auto_completed:=false;
  END IF;
  IF EXISTS(SELECT 1 FROM public.table_occupancy WHERE user_id=OLD.user_id AND event_id=OLD.id AND released_at IS NULL) AND (NEW.table_group_id IS DISTINCT FROM OLD.table_group_id OR NEW.event_date IS DISTINCT FROM OLD.event_date OR qp_tables_b5_private.service_for(NEW.event_time) IS DISTINCT FROM qp_tables_b5_private.service_for(OLD.event_time) OR NEW.type IS DISTINCT FROM OLD.type) THEN RAISE EXCEPTION 'QP_RELEASE_BEFORE_REASSIGN' USING ERRCODE='23514'; END IF;
 END IF;
 -- Prevent adding new assignments to an expired service even if cron has not run. Existing same assignment remains editable.
 IF NEW.type='reserva' AND NEW.table_group_id IS NOT NULL AND qp_tables_b5_private.b6_now()>=qp_tables_b5_private.b6_cutoff(NEW.event_date,qp_tables_b5_private.service_for(NEW.event_time)) THEN
  IF TG_OP='INSERT' THEN RAISE EXCEPTION 'QP_SERVICE_CLOSED' USING ERRCODE='23514';
  ELSIF NEW.table_group_id IS DISTINCT FROM OLD.table_group_id THEN RAISE EXCEPTION 'QP_SERVICE_CLOSED' USING ERRCODE='23514'; END IF;
 END IF;
 RETURN NEW;
END $$;
CREATE TRIGGER qp_zz_b6_normalize BEFORE INSERT OR UPDATE ON public.events FOR EACH ROW EXECUTE FUNCTION qp_tables_b5_private.b6_normalize_event();
-- Private append helper: caller owns lock, validated actor/event/group. Snapshot original identity.
CREATE FUNCTION qp_tables_b5_private.b6_occupy(u uuid,gid uuid,eid uuid,dev uuid,prev uuid,t timestamptz) RETURNS uuid LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE oid uuid;
BEGIN
 INSERT INTO public.table_occupancy(user_id,group_id,event_id,occupied_at,predecessor_id,event_snapshot,group_snapshot,occupied_by)
 SELECT u,gid,eid,t,prev,jsonb_build_object('id',e.id,'name',e.name,'time',e.event_time,'date',e.event_date,'people',e.people_count),jsonb_build_object('id',g.id,'number',g.table_number,'layout_id',g.layout_id,'members',(SELECT jsonb_agg(jsonb_build_object('unit_id',m.unit_id,'x',m.x,'y',m.y,'rotation',m.rotation) ORDER BY m.unit_id) FROM public.table_group_members m WHERE m.group_id=g.id AND m.user_id=u)),dev
 FROM public.events e JOIN public.table_groups g ON g.id=gid AND g.user_id=u JOIN public.table_layouts l ON l.id=g.layout_id AND l.user_id=u
 WHERE e.id=eid AND e.user_id=u AND e.table_group_id=gid AND e.event_date=l.service_date AND qp_tables_b5_private.service_for(e.event_time)=l.service AND e.type='reserva' AND e.completed AND NOT e.auto_completed AND e.deleted_at IS NULL AND l.closed_at IS NULL AND qp_tables_b5_private.b6_eligible(l.service_date,l.service,t)
 RETURNING id INTO oid;
 IF oid IS NULL THEN RAISE EXCEPTION 'QP_B6_OCCUPANCY_INVALID' USING ERRCODE='23514'; END IF;
 RETURN oid;
END $$;
-- One authoritative transition for Agenda, Serviço and native widget PATCH.
CREATE FUNCTION qp_tables_b5_private.b6_event_transition() RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE u uuid:=NEW.user_id; a public.table_occupancy%ROWTYPE; p public.table_occupancy%ROWTYPE; l public.table_layouts%ROWTYPE; t timestamptz; dev uuid:=NEW.updated_by; new_oid uuid; reason text; old_oid uuid;
BEGIN
 -- Only updates. Do not infer occupancy from pre-B6 or inserted completed reservations.
 IF NEW.completed IS NOT DISTINCT FROM OLD.completed AND NEW.deleted_at IS NOT DISTINCT FROM OLD.deleted_at AND NEW.table_group_id IS NOT DISTINCT FROM OLD.table_group_id AND NEW.type IS NOT DISTINCT FROM OLD.type AND NEW.event_date IS NOT DISTINCT FROM OLD.event_date AND qp_tables_b5_private.service_for(NEW.event_time) IS NOT DISTINCT FROM qp_tables_b5_private.service_for(OLD.event_time) THEN RETURN NEW; END IF;
 PERFORM qp_tables_b5_private.lock_owner(u); t:=qp_tables_b5_private.b6_now();
 -- Invalidate superseded predecessors if their event is reopened, deleted or reassigned; never resurrect a prior completion.
 IF (OLD.completed AND NOT NEW.completed) OR (OLD.deleted_at IS NULL AND NEW.deleted_at IS NOT NULL) OR OLD.table_group_id IS DISTINCT FROM NEW.table_group_id OR OLD.type IS DISTINCT FROM NEW.type OR OLD.event_date IS DISTINCT FROM NEW.event_date OR qp_tables_b5_private.service_for(OLD.event_time) IS DISTINCT FROM qp_tables_b5_private.service_for(NEW.event_time) THEN
  UPDATE public.table_occupancy SET invalidated_at=t WHERE user_id=u AND event_id=NEW.id AND release_reason='superseded' AND invalidated_at IS NULL;
 END IF;
 SELECT * INTO a FROM public.table_occupancy WHERE user_id=u AND event_id=NEW.id AND released_at IS NULL;
 IF FOUND AND ((OLD.completed AND NOT NEW.completed) OR (OLD.deleted_at IS NULL AND NEW.deleted_at IS NOT NULL)) THEN
  reason:=CASE WHEN NEW.deleted_at IS NOT NULL THEN 'deleted' ELSE 'reopened' END;
  IF auth.uid() IS DISTINCT FROM u OR NOT EXISTS(SELECT 1 FROM public.devices WHERE id=dev AND user_id=u AND platform<>'system') THEN RAISE EXCEPTION 'QP_DEVICE_NOT_AUTHORIZED' USING ERRCODE='42501'; END IF;
  SELECT lay.* INTO STRICT l FROM public.table_layouts lay JOIN public.table_groups g ON g.layout_id=lay.id AND g.user_id=lay.user_id WHERE g.id=a.group_id AND g.user_id=u FOR UPDATE OF lay;
  UPDATE public.table_occupancy SET released_at=greatest(t,occupied_at),release_reason=reason,released_by=dev WHERE id=a.id AND user_id=u;
  IF reason='reopened' AND l.closed_at IS NULL AND qp_tables_b5_private.b6_eligible(l.service_date,l.service,t) AND a.predecessor_id IS NOT NULL THEN
   SELECT * INTO p FROM public.table_occupancy WHERE id=a.predecessor_id AND user_id=u AND group_id=a.group_id AND release_reason='superseded' AND invalidated_at IS NULL;
   IF FOUND AND EXISTS(SELECT 1 FROM public.events e WHERE e.id=p.event_id AND e.user_id=u AND e.table_group_id=a.group_id AND e.type='reserva' AND e.completed AND NOT e.auto_completed AND e.deleted_at IS NULL AND e.event_date=l.service_date AND qp_tables_b5_private.service_for(e.event_time)=l.service) THEN
    new_oid:=qp_tables_b5_private.b6_occupy(u,a.group_id,p.event_id,dev,p.predecessor_id,t);
   END IF;
  END IF;
  UPDATE public.table_layouts SET revision=revision+1 WHERE id=l.id AND user_id=u;
  INSERT INTO public.table_history(user_id,layout_id,device_id,action,old_data,new_data) VALUES(u,l.id,dev,reason,jsonb_build_object('occupancy_id',a.id),jsonb_build_object('occupancy_id',new_oid,'group_id',a.group_id,'event_id',NEW.id));
  RETURN NEW;
 END IF;
 -- Only explicit manual false -> true completion, never midnight auto-complete or restoration.
 IF OLD.completed OR NOT NEW.completed OR NEW.auto_completed OR NEW.type<>'reserva' OR NEW.deleted_at IS NOT NULL OR OLD.deleted_at IS NOT NULL OR NEW.table_group_id IS NULL OR auth.uid() IS NULL THEN RETURN NEW; END IF;
 IF auth.uid() IS DISTINCT FROM u OR NOT EXISTS(SELECT 1 FROM public.devices WHERE id=dev AND user_id=u AND platform<>'system') THEN RAISE EXCEPTION 'QP_DEVICE_NOT_AUTHORIZED' USING ERRCODE='42501'; END IF;
 SELECT lay.* INTO STRICT l FROM public.table_layouts lay JOIN public.table_groups g ON g.layout_id=lay.id AND g.user_id=lay.user_id WHERE g.id=NEW.table_group_id AND g.user_id=u FOR UPDATE OF lay;
 IF l.closed_at IS NOT NULL OR NOT qp_tables_b5_private.b6_eligible(l.service_date,l.service,t) THEN RETURN NEW; END IF;
 SELECT id INTO old_oid FROM public.table_occupancy WHERE user_id=u AND group_id=NEW.table_group_id AND released_at IS NULL;
 IF old_oid IS NOT NULL THEN UPDATE public.table_occupancy SET released_at=greatest(t,occupied_at),release_reason='superseded',released_by=dev WHERE id=old_oid AND user_id=u; END IF;
 new_oid:=qp_tables_b5_private.b6_occupy(u,NEW.table_group_id,NEW.id,dev,old_oid,t);
 UPDATE public.table_layouts SET revision=revision+1 WHERE id=l.id AND user_id=u;
 INSERT INTO public.table_history(user_id,layout_id,device_id,action,old_data,new_data) VALUES(u,l.id,dev,'occupy',jsonb_build_object('occupancy_id',old_oid),jsonb_build_object('occupancy_id',new_oid,'group_id',NEW.table_group_id,'event_id',NEW.id));
 RETURN NEW;
END $$;
CREATE TRIGGER qp_b6_event_transition AFTER UPDATE ON public.events FOR EACH ROW EXECUTE FUNCTION qp_tables_b5_private.b6_event_transition();
-- Manual release is revision + active occupancy compare-and-swap; independent from completion.
CREATE FUNCTION qp_tables_b5_private.b6_release(p_date date,p_service text,p_group uuid,p_expected_revision bigint,p_expected_occupancy uuid,p_device uuid) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE u uuid:=qp_tables_b5_private.actor(p_device); l public.table_layouts%ROWTYPE; a public.table_occupancy%ROWTYPE; t timestamptz;
BEGIN
 IF NOT EXISTS(SELECT 1 FROM public.devices WHERE id=p_device AND user_id=u AND platform<>'system') THEN RAISE EXCEPTION 'QP_DEVICE_NOT_AUTHORIZED' USING ERRCODE='42501'; END IF;
 IF p_date IS NULL OR p_service IS NULL OR p_service NOT IN ('lunch','dinner') OR p_group IS NULL OR p_expected_occupancy IS NULL OR p_expected_revision IS NULL THEN RAISE EXCEPTION 'QP_INVALID_RELEASE' USING ERRCODE='22023'; END IF;
 PERFORM qp_tables_b5_private.lock_owner(u); t:=qp_tables_b5_private.b6_now();
 SELECT * INTO l FROM public.table_layouts WHERE user_id=u AND service_date=p_date AND service=p_service FOR UPDATE;
 IF NOT FOUND OR l.closed_at IS NOT NULL OR l.revision<>p_expected_revision OR NOT qp_tables_b5_private.b6_eligible(p_date,p_service,t) THEN RAISE EXCEPTION 'QP_LAYOUT_CONFLICT' USING ERRCODE='40001'; END IF;
 SELECT o.* INTO a FROM public.table_occupancy o JOIN public.table_groups g ON g.id=o.group_id AND g.user_id=o.user_id WHERE o.user_id=u AND o.group_id=p_group AND g.layout_id=l.id AND o.id=p_expected_occupancy AND o.released_at IS NULL;
 IF NOT FOUND THEN RAISE EXCEPTION 'QP_LAYOUT_CONFLICT' USING ERRCODE='40001'; END IF;
 UPDATE public.table_occupancy SET released_at=greatest(t,occupied_at),release_reason='manual',released_by=p_device WHERE id=a.id AND user_id=u;
 UPDATE public.table_layouts SET revision=revision+1 WHERE id=l.id AND user_id=u;
 INSERT INTO public.table_history(user_id,layout_id,device_id,action,old_data,new_data) VALUES(u,l.id,p_device,'release',jsonb_build_object('occupancy_id',a.id,'event_id',a.event_id),jsonb_build_object('group_id',p_group));
 RETURN public.qp_b6_read(p_date,p_service);
END $$;
CREATE FUNCTION public.qp_b6_release(p_date date,p_service text,p_group uuid,p_expected_revision bigint,p_expected_occupancy uuid,p_device uuid) RETURNS jsonb LANGUAGE sql SECURITY INVOKER SET search_path='' AS $$ SELECT qp_tables_b5_private.b6_release(p_date,p_service,p_group,p_expected_revision,p_expected_occupancy,p_device) $$;
-- Independent minute worker, not enabled by this migration. Per-owner nonblocking lock.
CREATE FUNCTION qp_tables_b5_private.b6_close_due(p_owner uuid DEFAULT NULL) RETURNS integer LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE r record; l record; t timestamptz; dev uuid; n integer:=0; cutoff timestamptz; released integer;
BEGIN
 IF auth.uid() IS NOT NULL THEN RAISE EXCEPTION 'QP_SYSTEM_ONLY' USING ERRCODE='42501'; END IF;
 FOR r IN SELECT DISTINCT user_id FROM public.table_layouts WHERE closed_at IS NULL AND (p_owner IS NULL OR user_id=p_owner) AND qp_tables_b5_private.b6_cutoff(service_date,service)<=qp_tables_b5_private.b6_now() ORDER BY user_id LOOP
  BEGIN
   PERFORM qp_tables_b5_private.lock_owner(r.user_id); t:=qp_tables_b5_private.b6_now();
   SELECT id INTO dev FROM public.devices WHERE user_id=r.user_id AND platform='system' ORDER BY id LIMIT 1;
   FOR l IN SELECT * FROM public.table_layouts WHERE user_id=r.user_id AND closed_at IS NULL AND qp_tables_b5_private.b6_cutoff(service_date,service)<=t ORDER BY service_date,service FOR UPDATE LOOP
    cutoff:=qp_tables_b5_private.b6_cutoff(l.service_date,l.service);
    UPDATE public.table_occupancy o SET released_at=greatest(cutoff,o.occupied_at),release_reason='closed',released_by=dev FROM public.table_groups g WHERE g.id=o.group_id AND g.user_id=o.user_id AND g.layout_id=l.id AND o.user_id=r.user_id AND o.released_at IS NULL;
    GET DIAGNOSTICS released=ROW_COUNT;
    UPDATE public.table_layouts SET closed_at=cutoff,revision=revision+1 WHERE id=l.id AND user_id=r.user_id;
    INSERT INTO public.table_history(user_id,layout_id,device_id,action,new_data) VALUES(r.user_id,l.id,dev,'close_service',jsonb_build_object('closed_at',cutoff,'released',released,'source','system'));
    n:=n+1;
   END LOOP;
  EXCEPTION WHEN serialization_failure THEN NULL; -- retry naturally on next minute; no blind overwrite
  END;
 END LOOP;
 RETURN n;
END $$;
-- No additional exposed schema; only explicit authenticated public invoker wrappers.
DO $acl$ DECLARE r record; BEGIN
 FOR r IN SELECT p.oid::regprocedure AS sig FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace WHERE n.nspname='qp_tables_b5_private' AND p.proname LIKE 'b6_%' LOOP
  EXECUTE format('REVOKE ALL ON FUNCTION %s FROM PUBLIC,anon,authenticated',r.sig);
 END LOOP;
END $acl$;
GRANT EXECUTE ON FUNCTION qp_tables_b5_private.b6_release(date,text,uuid,bigint,uuid,uuid) TO authenticated;
REVOKE ALL ON FUNCTION public.qp_b6_read(date,text),public.qp_b6_release(date,text,uuid,bigint,uuid,uuid) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.qp_b6_read(date,text),public.qp_b6_release(date,text,uuid,bigint,uuid,uuid) TO authenticated;
-- B5 layout publication already present; operational mutations increment revision, no additional realtime publication.
COMMIT;
