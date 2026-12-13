-- PED-033 candidate: service closure freezes geometry, not an active order. TEST rollback only until release gate.
begin;
CREATE OR REPLACE FUNCTION qp_tables_b5_private.b6_close_due(p_owner uuid DEFAULT NULL::uuid)
 RETURNS integer
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE r record; l record; t timestamptz; dev uuid; n integer:=0; cutoff timestamptz; released integer;
BEGIN
 IF auth.uid() IS NOT NULL THEN RAISE EXCEPTION 'QP_SYSTEM_ONLY' USING ERRCODE='42501'; END IF;
 FOR r IN SELECT DISTINCT user_id FROM public.table_layouts WHERE closed_at IS NULL AND (p_owner IS NULL OR user_id=p_owner) AND qp_tables_b5_private.b6_cutoff(service_date,service)<=qp_tables_b5_private.b6_now() ORDER BY user_id LOOP
  BEGIN
   PERFORM qp_tables_b5_private.lock_owner(r.user_id); t:=qp_tables_b5_private.b6_now();
   SELECT id INTO dev FROM public.devices WHERE user_id=r.user_id AND platform='system' ORDER BY id LIMIT 1;
   FOR l IN SELECT * FROM public.table_layouts WHERE user_id=r.user_id AND closed_at IS NULL AND qp_tables_b5_private.b6_cutoff(service_date,service)<=t ORDER BY service_date,service FOR UPDATE LOOP
    cutoff:=qp_tables_b5_private.b6_cutoff(l.service_date,l.service);
    UPDATE public.table_occupancy o SET released_at=greatest(cutoff,o.occupied_at),release_reason='closed',released_by=dev FROM public.table_groups g WHERE g.id=o.group_id AND g.user_id=o.user_id AND g.layout_id=l.id AND o.user_id=r.user_id AND o.released_at IS NULL AND NOT EXISTS(SELECT 1 FROM public.qp_orders p WHERE p.user_id=o.user_id AND p.group_id=o.group_id AND p.state='active') AND NOT EXISTS(SELECT 1 FROM qp_orders_private.draft_claims dc WHERE dc.user_id=o.user_id AND dc.group_id=o.group_id);
    GET DIAGNOSTICS released=ROW_COUNT;
    UPDATE public.table_layouts SET closed_at=cutoff,revision=revision+1 WHERE id=l.id AND user_id=r.user_id;
    INSERT INTO public.table_history(user_id,layout_id,device_id,action,new_data) VALUES(r.user_id,l.id,dev,'close_service',jsonb_build_object('closed_at',cutoff,'released',released,'source','system'));
    n:=n+1;
   END LOOP;
  EXCEPTION WHEN serialization_failure THEN NULL; -- retry naturally on next minute; no blind overwrite
  END;
 END LOOP;
 RETURN n;
END $function$;

CREATE OR REPLACE FUNCTION qp_orders_private.edit_lock(p_group uuid, p_device uuid, p_token uuid, p_release boolean)
 RETURNS boolean
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare u uuid:=auth.uid();
begin
 if u is null or p_token is null or not exists(select 1 from public.devices where id=p_device and user_id=u and platform<>'system') then raise exception 'QP_DEVICE_NOT_AUTHORIZED' using errcode='42501'; end if;
 perform qp_tables_b5_private.lock_owner(u);
 if p_release then
  delete from qp_orders_private.edit_locks where user_id=u and group_id=p_group and device_id=p_device and token=p_token;
  return true;
 end if;
 if not exists(select 1 from public.table_groups g join public.table_layouts l on l.id=g.layout_id and l.user_id=g.user_id where g.id=p_group and g.user_id=u and g.retired_at is null and ((l.closed_at is null and qp_tables_b5_private.b6_now()<qp_tables_b5_private.b6_cutoff(l.service_date,l.service)) or exists(select 1 from public.qp_orders p where p.user_id=g.user_id and p.group_id=g.id and p.state='active') or exists(select 1 from qp_orders_private.draft_claims dc where dc.user_id=g.user_id and dc.group_id=g.id and dc.device_id=p_device))) then raise exception 'QP_LAYOUT_CONFLICT' using errcode='40001'; end if;
 insert into qp_orders_private.edit_locks(user_id,group_id,device_id,token,expires_at)
 values(u,p_group,p_device,p_token,clock_timestamp()+interval '2 minutes')
 on conflict(user_id,group_id) do update set device_id=excluded.device_id,token=excluded.token,expires_at=excluded.expires_at,profile=case when qp_orders_private.edit_locks.device_id=p_device and qp_orders_private.edit_locks.token=p_token then qp_orders_private.edit_locks.profile else null end
 where qp_orders_private.edit_locks.expires_at<=clock_timestamp() or (qp_orders_private.edit_locks.device_id=p_device and qp_orders_private.edit_locks.token=p_token);
 return found;
end $function$;

CREATE OR REPLACE FUNCTION qp_orders_private.submit_locked(p_group uuid, p_device uuid, p_expected bigint, p_request uuid, p_lines jsonb, p_notes text, p_token uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare u uuid:=auth.uid(); g public.table_groups%rowtype; l public.table_layouts%rowtype; o public.qp_orders%rowtype; prior public.qp_order_revisions%rowtype; item jsonb; c public.qp_order_catalog%rowtype; qty integer; result_lines jsonb:='[]'; total bigint:=0; note text; occ uuid;
begin
 if u is null or not exists(select 1 from public.devices where id=p_device and user_id=u and platform<>'system') then raise exception 'QP_DEVICE_NOT_AUTHORIZED' using errcode='42501'; end if;
 if p_group is null or p_request is null or p_expected is null or p_expected<0 or jsonb_typeof(p_lines) is distinct from 'array' or length(coalesce(p_notes,''))>2000 then raise exception 'QP_ORDER_INVALID' using errcode='22023'; end if;
 if jsonb_array_length(p_lines)>200 or jsonb_array_length(p_lines)=0 then raise exception 'QP_ORDER_INVALID' using errcode='22023'; end if;
 perform qp_tables_b5_private.lock_owner(u);
 if not exists(select 1 from qp_orders_private.edit_locks where user_id=u and group_id=p_group and device_id=p_device and token=p_token and expires_at>clock_timestamp()) then raise exception 'QP_ORDER_LOCKED' using errcode='55P03'; end if;
 select * into prior from public.qp_order_revisions where user_id=u and request_id=p_request;
 if found then
  if prior.operation<>'submit' or prior.device_id<>p_device or not exists(select 1 from public.qp_orders where id=prior.order_id and user_id=u and group_id=p_group) then raise exception 'QP_REQUEST_CONFLICT' using errcode='22023'; end if;
  return jsonb_build_object('id',prior.order_id,'revision',prior.revision,'lines',prior.lines,'total_cents',prior.total_cents,'notes',prior.notes);
 end if;
 select * into g from public.table_groups where id=p_group and user_id=u and retired_at is null;
 if not found then raise exception 'QP_LAYOUT_CONFLICT' using errcode='40001'; end if;
 select * into l from public.table_layouts where id=g.layout_id and user_id=u for update;
 if not found then raise exception 'QP_SERVICE_CLOSED' using errcode='23514'; end if;
 select * into o from public.qp_orders where user_id=u and group_id=g.id and state='active' for update;
 if (l.closed_at is not null or not qp_tables_b5_private.b6_eligible(l.service_date,l.service,qp_tables_b5_private.b6_now())) and o.id is null and not exists(select 1 from qp_orders_private.draft_claims dc where dc.user_id=u and dc.group_id=g.id and dc.device_id=p_device and dc.token=p_token) then raise exception 'QP_SERVICE_CLOSED' using errcode='23514';end if;
 if coalesce(o.revision,0)<>p_expected then raise exception 'QP_ORDER_CONFLICT' using errcode='40001'; end if;
 for item in select value from jsonb_array_elements(p_lines) loop
  if jsonb_typeof(item) is distinct from 'object' or jsonb_typeof(item->'quantity') is distinct from 'number' or (item->>'quantity') !~ '^[1-9][0-9]{0,2}$' then raise exception 'QP_ORDER_INVALID' using errcode='22023'; end if;
  qty:=(item->>'quantity')::integer; note:=coalesce(item->>'notes','');
  if length(note)>1000 then raise exception 'QP_ORDER_INVALID' using errcode='22023'; end if;
  select * into c from public.qp_order_catalog where id=item->>'id';
  if not found then raise exception 'QP_ARTICLE_INVALID' using errcode='22023'; end if;
  result_lines:=result_lines||jsonb_build_array(jsonb_build_object('id',c.id,'name',c.name,'category',c.category,'variant',c.variant,'cents',c.cents,'quantity',qty,'notes',note));
  total:=total+qty::bigint*c.cents;
 end loop;
 select id into occ from public.table_occupancy where user_id=u and group_id=g.id and released_at is null and invalidated_at is null;
 if occ is null then raise exception 'QP_ORDER_REQUIRES_OCCUPIED' using errcode='23514'; end if;
 if o.id is null then
  insert into public.qp_orders(user_id,group_id,revision,lines,total_cents,notes) values(u,g.id,1,result_lines,total,coalesce(p_notes,'')) returning * into o;
 else
  update public.qp_orders set revision=revision+1,lines=result_lines,total_cents=total,notes=coalesce(p_notes,''),updated_at=now() where id=o.id returning * into o;
 end if;
 insert into public.qp_order_revisions(user_id,order_id,revision,request_id,device_id,lines,total_cents,notes) values(u,o.id,o.revision,p_request,p_device,o.lines,o.total_cents,o.notes);
 return jsonb_build_object('id',o.id,'revision',o.revision,'lines',o.lines,'total_cents',o.total_cents,'notes',o.notes);
end $function$;

CREATE OR REPLACE FUNCTION qp_orders_private.close_order(p_date date, p_service text, p_group uuid, p_expected_layout bigint, p_occupancy uuid, p_device uuid, p_expected_order bigint, p_request uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare u uuid:=auth.uid(); o public.qp_orders%rowtype; prior public.qp_order_revisions%rowtype; response jsonb; l public.table_layouts%rowtype; a public.table_occupancy%rowtype; t timestamptz;
begin
 if u is null or p_request is null or not exists(select 1 from public.devices where id=p_device and user_id=u and platform<>'system') then raise exception 'QP_DEVICE_NOT_AUTHORIZED' using errcode='42501'; end if;
 perform qp_tables_b5_private.lock_owner(u);
 select * into prior from public.qp_order_revisions where user_id=u and request_id=p_request;
 if found then
  if prior.operation<>'close' or prior.device_id<>p_device or not exists(select 1 from public.qp_orders where id=prior.order_id and user_id=u and group_id=p_group) then raise exception 'QP_REQUEST_CONFLICT' using errcode='22023'; end if;
  return public.qp_b6_read(p_date,p_service);
 end if;
 if exists(select 1 from qp_orders_private.edit_locks where user_id=u and group_id=p_group and expires_at>clock_timestamp()) then raise exception 'QP_ORDER_LOCKED' using errcode='55P03'; end if;
 select * into o from public.qp_orders where user_id=u and group_id=p_group and state='active' for update;
 if not found or p_expected_order is null or o.revision<>p_expected_order then raise exception 'QP_ORDER_CONFLICT' using errcode='40001'; end if;
 if exists(select 1 from qp_orders_private.draft_claims where user_id=u and group_id=p_group) then raise exception 'QP_DRAFT_PROTECTED' using errcode='23514';end if;
 select lay.* into l from public.table_layouts lay join public.table_groups g on g.layout_id=lay.id and g.user_id=lay.user_id where lay.user_id=u and lay.service_date=p_date and lay.service=p_service and g.id=p_group and g.retired_at is null for update of lay;
 if not found or p_expected_layout is null or l.revision<>p_expected_layout then raise exception 'QP_LAYOUT_CONFLICT' using errcode='40001';end if;
 t:=qp_tables_b5_private.b6_now();
 if l.closed_at is not null or t>=qp_tables_b5_private.b6_cutoff(l.service_date,l.service) then
  select * into a from public.table_occupancy where id=p_occupancy and user_id=u and group_id=p_group and released_at is null and invalidated_at is null for update;
  if not found then raise exception 'QP_LAYOUT_CONFLICT' using errcode='40001';end if;
  update public.table_occupancy set released_at=greatest(t,occupied_at),release_reason='manual',released_by=p_device where id=a.id and user_id=u;
  update public.table_layouts set revision=revision+1 where id=l.id and user_id=u;
  insert into public.table_history(user_id,layout_id,device_id,action,old_data,new_data) values(u,l.id,p_device,'release',jsonb_build_object('occupancy_id',a.id,'event_id',a.event_id),jsonb_build_object('group_id',p_group,'after_cutoff',true));
  response:=public.qp_b6_read(p_date,p_service);
 else
  response:=qp_tables_b5_private.b6_release(p_date,p_service,p_group,p_expected_layout,p_occupancy,p_device);
 end if;
 update public.qp_orders set state='closed',revision=revision+1,updated_at=now() where id=o.id returning * into o;
 insert into public.qp_order_revisions(user_id,order_id,revision,request_id,device_id,lines,total_cents,notes,operation)
 values(u,o.id,o.revision,p_request,p_device,o.lines,o.total_cents,o.notes,'close');
 return response;
end $function$;

CREATE OR REPLACE FUNCTION qp_orders_private.edit_lock_v2(p_group uuid, p_device uuid, p_token uuid, p_profile text, p_release boolean)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare u uuid:=public.qp_perf_require_actor(p_device,p_profile); ok boolean; holder text;
begin
 perform qp_tables_b5_private.lock_owner(u);
 if not p_release and not exists(select 1 from public.table_groups g join public.table_layouts l on l.id=g.layout_id and l.user_id=g.user_id join public.table_occupancy t on t.group_id=g.id and t.user_id=g.user_id where g.user_id=u and g.id=p_group and g.retired_at is null and ((l.closed_at is null and qp_tables_b5_private.b6_now()<qp_tables_b5_private.b6_cutoff(l.service_date,l.service)) or exists(select 1 from public.qp_orders p where p.user_id=g.user_id and p.group_id=g.id and p.state='active') or exists(select 1 from qp_orders_private.draft_claims dc where dc.user_id=g.user_id and dc.group_id=g.id and dc.device_id=p_device)) and t.released_at is null and t.invalidated_at is null) then raise exception 'QP_ORDER_REQUIRES_OCCUPIED' using errcode='23514'; end if;
 ok:=qp_orders_private.edit_lock(p_group,p_device,p_token,p_release);
 if ok and not p_release then update qp_orders_private.edit_locks set profile=p_profile where user_id=u and group_id=p_group and device_id=p_device and token=p_token;
 elsif not ok then select profile into holder from qp_orders_private.edit_locks where user_id=u and group_id=p_group and expires_at>clock_timestamp(); end if;
 return jsonb_build_object('acquired',ok,'profile',holder);
end $function$;

CREATE OR REPLACE FUNCTION public.qp_order_directory(p_state text, p_date date, p_service text, p_query text, p_offset integer)
 RETURNS jsonb
 LANGUAGE sql
 STABLE
 SET search_path TO ''
AS $function$
 select coalesce(jsonb_agg(to_jsonb(x) order by x.updated_at desc,x.id),'[]'::jsonb) from (
 select o.id,o.group_id,o.state,o.lines,o.notes,o.total_cents,o.updated_at,(select r.author_profile from public.qp_order_revisions r where r.user_id=o.user_id and r.order_id=o.id and r.operation in ('submit','transfer','reopen','join','split','merged','renumber') order by r.revision desc limit 1) author_profile,coalesce(g.table_number,(g.retired_snapshot->>'number')::int) table_number,l.service_date,l.service,
 (select t.id from public.table_occupancy t where t.user_id=o.user_id and t.group_id=o.group_id and t.released_at is null and t.invalidated_at is null limit 1) occupancy_id,
 (select coalesce(jsonb_agg(jsonb_build_object('action',r.operation,'at',r.created_at,'profile',r.author_profile,'from',r.operation_data->'from','to',r.operation_data->'to','source_orders',r.operation_data->'source_orders','destination_order',r.operation_data->'destination_order') order by r.revision),'[]') from public.qp_order_revisions r where r.user_id=o.user_id and r.order_id=o.id and r.operation in ('transfer','reopen','join','split','merged','renumber','close')) operation_history,
 l.revision layout_revision,o.revision order_revision,(l.closed_at is not null or statement_timestamp()>=((l.service_date+case when l.service='lunch' then time '15:00' else time '22:00' end) at time zone 'Europe/Lisbon')) service_closed,
 (o.state='closed' and g.retired_at is null and l.closed_at is null and l.geometry_version=2 and l.service_date=(statement_timestamp() at time zone 'Europe/Lisbon')::date and (statement_timestamp() at time zone 'Europe/Lisbon')::time<case when l.service='lunch' then time '15:00' else time '22:00' end and (l.service='lunch' or (statement_timestamp() at time zone 'Europe/Lisbon')::time>=time '15:00') and not exists(select 1 from public.qp_orders a where a.user_id=o.user_id and a.group_id=o.group_id and a.state='active') and not exists(select 1 from public.table_occupancy t where t.user_id=o.user_id and t.group_id=o.group_id and t.released_at is null) and not exists(select 1 from public.events e where e.user_id=o.user_id and e.type='reserva' and e.event_date=l.service_date and (case when e.event_time<time '15:00' then 'lunch' else 'dinner' end)=l.service and not e.completed and e.deleted_at is null and (e.table_group_id=g.id or (e.table_group_id is null and e.table_number=g.table_number))) and exists(select 1 from public.qp_order_revisions r where r.user_id=o.user_id and r.order_id=o.id and r.revision=o.revision and r.operation='close')) can_reopen,
 (o.state='active' and exists(select 1 from public.table_occupancy t where t.user_id=o.user_id and t.group_id=o.group_id and t.released_at is null and t.invalidated_at is null)) can_edit
 from public.qp_orders o join public.table_groups g on g.id=o.group_id and g.user_id=o.user_id join public.table_layouts l on l.id=g.layout_id and l.user_id=o.user_id
 where o.user_id=auth.uid() and (o.state=p_state or (p_state='closed' and o.state='merged')) and (p_date is null or l.service_date=p_date) and (p_service is null or l.service=p_service)
 and (coalesce(trim(p_query),'')='' or position(lower(trim(p_query)) in lower('Mesa '||coalesce(g.table_number::text,g.retired_snapshot->>'number','')||' '||o.lines::text||' '||coalesce((select string_agg('Mesa '||coalesce(r.operation_data->'from'->>'number','')||' Mesa '||coalesce(r.operation_data->'to'->>'number',''),' ') from public.qp_order_revisions r where r.user_id=o.user_id and r.order_id=o.id),'')))>0)
 order by o.updated_at desc,o.id limit 50 offset greatest(coalesce(p_offset,0),0)
 ) x
$function$;
CREATE FUNCTION qp_orders_private.has_draft_claim(p_group uuid) RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path='' AS $draft$ SELECT exists(select 1 from qp_orders_private.draft_claims dc where dc.user_id=auth.uid() and dc.group_id=p_group) $draft$;
REVOKE ALL ON FUNCTION qp_orders_private.has_draft_claim(uuid) FROM public,anon,authenticated;
GRANT EXECUTE ON FUNCTION qp_orders_private.has_draft_claim(uuid) TO authenticated;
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
 'occupancies',coalesce((SELECT jsonb_agg(jsonb_build_object('id',o.id,'group_id',o.group_id,'event_id',o.event_id,'walk_in',o.event_id IS NULL,'name',CASE WHEN o.event_id IS NULL THEN 'Sem reserva' ELSE e.name END,'time',CASE WHEN o.event_id IS NULL THEN (o.occupied_at AT TIME ZONE 'Europe/Lisbon')::time ELSE e.event_time END,'occupied_at',o.occupied_at,'order_active',exists(select 1 from public.qp_orders po where po.user_id=o.user_id and po.group_id=o.group_id and po.state='active'),'draft_pending',qp_orders_private.has_draft_claim(o.group_id)) ORDER BY o.group_id) FROM public.table_occupancy o JOIN public.table_groups g ON g.id=o.group_id AND g.user_id=o.user_id JOIN layout l ON l.id=g.layout_id AND l.user_id=g.user_id LEFT JOIN public.events e ON e.id=o.event_id AND e.user_id=o.user_id WHERE o.released_at IS NULL AND o.invalidated_at IS NULL AND (NOT state.closed OR exists(select 1 from public.qp_orders po where po.user_id=o.user_id and po.group_id=o.group_id and po.state='active') OR qp_orders_private.has_draft_claim(o.group_id))),'[]'::jsonb),
 'pending',coalesce((SELECT jsonb_agg(jsonb_build_object('id',e.id,'group_id',e.table_group_id,'number',e.table_number,'name',e.name,'time',e.event_time,'people',e.people_count,'updated_at',e.updated_at,'service_status',e.service_status) ORDER BY e.event_time,e.id) FROM public.events e WHERE e.user_id=auth.uid() AND e.type='reserva' AND e.event_date=p_date AND (CASE WHEN e.event_time<TIME '15:00' THEN 'lunch' ELSE 'dinner' END)=p_service AND NOT e.completed AND e.deleted_at IS NULL),'[]'::jsonb))
 FROM base,cut,state WHERE auth.uid() IS NOT NULL AND p_date IS NOT NULL AND p_service IN ('lunch','dinner')
$function$;
-- Repair only uniquely attributable previous automatic releases. Preserve prior released row.
-- No data change for ambiguous records; they must remain visible for explicit reconciliation.
do $repair$
declare r record;
begin
 for r in select o.id order_id,o.user_id,o.group_id,o.revision,l.id layout_id,l.closed_at,t.id old_occupancy,t.event_id,t.occupied_at,t.event_snapshot,t.group_snapshot,t.occupied_by
 from public.qp_orders o join public.table_groups g on g.id=o.group_id and g.user_id=o.user_id and g.retired_at is null
 join public.table_layouts l on l.id=g.layout_id and l.user_id=g.user_id
 join public.table_occupancy t on t.user_id=o.user_id and t.group_id=o.group_id and t.release_reason='closed' and t.released_at=l.closed_at and t.invalidated_at is null and t.occupied_at<=o.updated_at
 where o.state='active' and l.closed_at is not null
 and not exists(select 1 from public.table_occupancy a where a.user_id=o.user_id and a.group_id=o.group_id and a.released_at is null)
 and (select count(*) from public.table_occupancy a where a.user_id=o.user_id and a.group_id=o.group_id and a.release_reason='closed' and a.released_at=l.closed_at and a.invalidated_at is null and a.occupied_at<=o.updated_at)=1
 and (t.event_id is null or (exists(select 1 from public.events e where e.id=t.event_id and e.user_id=o.user_id and e.table_group_id=o.group_id and e.type='reserva' and e.completed and not e.auto_completed and e.deleted_at is null) and not exists(select 1 from public.table_occupancy a where a.user_id=o.user_id and a.event_id=t.event_id and a.released_at is null)))
 order by o.user_id,o.id
 loop
 perform qp_tables_b5_private.lock_owner(r.user_id);
 if exists(select 1 from public.qp_orders o where o.id=r.order_id and o.user_id=r.user_id and o.state='active' and o.revision=r.revision and o.group_id=r.group_id) and not exists(select 1 from public.table_occupancy a where a.user_id=r.user_id and a.released_at is null and (a.group_id=r.group_id or a.event_id=r.event_id)) then
 insert into public.table_occupancy(user_id,group_id,event_id,occupied_at,event_snapshot,group_snapshot,occupied_by)
 values(r.user_id,r.group_id,r.event_id,r.occupied_at,r.event_snapshot,r.group_snapshot,r.occupied_by);
 insert into public.table_history(user_id,layout_id,device_id,action,new_data) values(r.user_id,r.layout_id,r.occupied_by,'ped033_reconcile',jsonb_build_object('order_id',r.order_id,'previous_occupancy',r.old_occupancy));
 update public.table_layouts set revision=revision+1 where id=r.layout_id and user_id=r.user_id;
 end if;
 end loop;
end $repair$;
commit;
