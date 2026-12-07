-- Only safe before any walk-in history exists. Otherwise use forward recovery.
DO $guard$ BEGIN IF EXISTS(SELECT 1 FROM public.table_occupancy WHERE event_id IS NULL) THEN RAISE EXCEPTION 'QP_WALKIN_HISTORY_EXISTS'; END IF; END $guard$;
DROP FUNCTION public.qp_b63_occupy(date,text,uuid,integer,bigint,uuid);
DROP FUNCTION qp_tables_b5_private.b63_occupy(date,text,uuid,integer,bigint,uuid);
CREATE OR REPLACE FUNCTION public.qp_b6_read(p_date date, p_service text)
 RETURNS jsonb
 LANGUAGE sql
 STABLE
 SET search_path TO ''
AS $function$
 WITH layout AS (SELECT * FROM public.table_layouts WHERE user_id=auth.uid() AND service_date=p_date AND service=p_service),
 cut AS (SELECT (p_date+CASE WHEN p_service='lunch' THEN TIME '15:00' WHEN p_service='dinner' THEN TIME '22:00' END) AT TIME ZONE 'Europe/Lisbon' AS cutoff),
 state AS (SELECT (SELECT closed_at IS NOT NULL FROM layout) IS TRUE OR statement_timestamp()>=(SELECT cutoff FROM cut) AS closed),
 base AS (SELECT public.qp_b5_read(p_date,p_service) AS snapshot)
 SELECT jsonb_build_object('layout',base.snapshot,'closed',state.closed,'cutoff_at',cut.cutoff,'server_time',statement_timestamp(),
 'occupancies',coalesce((SELECT jsonb_agg(jsonb_build_object('id',o.id,'group_id',o.group_id,'event_id',e.id,'name',e.name,'time',e.event_time,'occupied_at',o.occupied_at) ORDER BY o.group_id) FROM public.table_occupancy o JOIN public.table_groups g ON g.id=o.group_id AND g.user_id=o.user_id JOIN layout l ON l.id=g.layout_id AND l.user_id=g.user_id JOIN public.events e ON e.id=o.event_id AND e.user_id=o.user_id WHERE o.released_at IS NULL AND NOT state.closed),'[]'::jsonb),
 'pending',coalesce((SELECT jsonb_agg(jsonb_build_object('id',e.id,'group_id',e.table_group_id,'number',e.table_number,'name',e.name,'time',e.event_time,'people',e.people_count) ORDER BY e.event_time,e.id) FROM public.events e WHERE e.user_id=auth.uid() AND e.type='reserva' AND e.event_date=p_date AND (CASE WHEN e.event_time<TIME '15:00' THEN 'lunch' ELSE 'dinner' END)=p_service AND NOT e.completed AND e.deleted_at IS NULL),'[]'::jsonb))
 FROM base,cut,state WHERE auth.uid() IS NOT NULL AND p_date IS NOT NULL AND p_service IN ('lunch','dinner')
$function$;
CREATE OR REPLACE FUNCTION qp_tables_b5_private.b6_event_transition()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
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
END $function$;
ALTER TABLE public.table_occupancy DROP CONSTRAINT qp_b63_walkin_snapshot;
ALTER TABLE public.table_occupancy ALTER COLUMN event_id SET NOT NULL;
