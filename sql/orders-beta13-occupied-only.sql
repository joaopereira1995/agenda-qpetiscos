create or replace function qp_orders_private.edit_lock(p_group uuid,p_device uuid,p_token uuid,p_release boolean)
returns boolean language plpgsql security definer set search_path='' as $$
declare u uuid:=auth.uid();
begin
 if u is null or p_token is null or not exists(select 1 from public.devices where id=p_device and user_id=u and platform<>'system') then raise exception 'QP_DEVICE_NOT_AUTHORIZED' using errcode='42501'; end if;
 perform qp_tables_b5_private.lock_owner(u);
 if p_release then
  delete from qp_orders_private.edit_locks where user_id=u and group_id=p_group and device_id=p_device and token=p_token;
  return true;
 end if;
 if not exists(select 1 from public.table_groups g join public.table_layouts l on l.id=g.layout_id and l.user_id=g.user_id where g.id=p_group and g.user_id=u and g.retired_at is null and l.closed_at is null) then raise exception 'QP_LAYOUT_CONFLICT' using errcode='40001'; end if;
 if not exists(select 1 from public.table_occupancy where user_id=u and group_id=p_group and released_at is null and invalidated_at is null) then raise exception 'QP_ORDER_REQUIRES_OCCUPIED' using errcode='23514'; end if;
 insert into qp_orders_private.edit_locks(user_id,group_id,device_id,token,expires_at)
 values(u,p_group,p_device,p_token,clock_timestamp()+interval '2 minutes')
 on conflict(user_id,group_id) do update set device_id=excluded.device_id,token=excluded.token,expires_at=excluded.expires_at
 where qp_orders_private.edit_locks.expires_at<=clock_timestamp() or (qp_orders_private.edit_locks.device_id=p_device and qp_orders_private.edit_locks.token=p_token);
 return found;
end $$;

create or replace function qp_orders_private.submit_locked(p_group uuid,p_device uuid,p_expected bigint,p_request uuid,p_lines jsonb,p_notes text,p_token uuid)
returns jsonb language plpgsql security definer set search_path='' as $$
declare u uuid:=auth.uid(); g public.table_groups%rowtype; l public.table_layouts%rowtype; o public.qp_orders%rowtype; prior public.qp_order_revisions%rowtype; item jsonb; c public.qp_order_catalog%rowtype; qty integer; result_lines jsonb:='[]'; total bigint:=0; note text; occ uuid;
begin
 if u is null or not exists(select 1 from public.devices where id=p_device and user_id=u and platform<>'system') then raise exception 'QP_DEVICE_NOT_AUTHORIZED' using errcode='42501'; end if;
 if p_group is null or p_request is null or p_expected is null or p_expected<0 or jsonb_typeof(p_lines) is distinct from 'array' or length(coalesce(p_notes,''))>2000 then raise exception 'QP_ORDER_INVALID' using errcode='22023'; end if;
 if jsonb_array_length(p_lines)>200 or jsonb_array_length(p_lines)=0 then raise exception 'QP_ORDER_INVALID' using errcode='22023'; end if;
 perform qp_tables_b5_private.lock_owner(u);
 if not exists(select 1 from qp_orders_private.edit_locks where user_id=u and group_id=p_group and device_id=p_device and token=p_token and expires_at>clock_timestamp()) then raise exception 'QP_ORDER_LOCKED' using errcode='55P03'; end if;
 select * into prior from public.qp_order_revisions where user_id=u and request_id=p_request;
 if found then
  if prior.device_id<>p_device or not exists(select 1 from public.qp_orders where id=prior.order_id and user_id=u and group_id=p_group) then raise exception 'QP_REQUEST_CONFLICT' using errcode='22023'; end if;
  return jsonb_build_object('id',prior.order_id,'revision',prior.revision,'lines',prior.lines,'total_cents',prior.total_cents,'notes',prior.notes);
 end if;
 select * into g from public.table_groups where id=p_group and user_id=u and retired_at is null;
 if not found then raise exception 'QP_LAYOUT_CONFLICT' using errcode='40001'; end if;
 select * into l from public.table_layouts where id=g.layout_id and user_id=u for update;
 if not found or l.closed_at is not null then raise exception 'QP_SERVICE_CLOSED' using errcode='23514'; end if;
 select * into o from public.qp_orders where user_id=u and group_id=g.id and state='active' for update;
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
end $$;


-- Read-only directory, subject to existing account RLS.
create or replace function public.qp_order_directory(p_state text,p_date date,p_service text,p_query text,p_offset integer)
returns jsonb language sql stable security invoker set search_path='' as $$
 select coalesce(jsonb_agg(to_jsonb(x) order by x.updated_at desc,x.id),'[]'::jsonb) from (
 select o.id,o.group_id,o.state,o.lines,o.notes,o.total_cents,o.updated_at,g.table_number,l.service_date,l.service,
 (select t.id from public.table_occupancy t where t.user_id=o.user_id and t.group_id=o.group_id and t.released_at is null and t.invalidated_at is null limit 1) occupancy_id,
 (o.state='active' and l.closed_at is null and exists(select 1 from public.table_occupancy t where t.user_id=o.user_id and t.group_id=o.group_id and t.released_at is null and t.invalidated_at is null)) can_edit
 from public.qp_orders o join public.table_groups g on g.id=o.group_id and g.user_id=o.user_id join public.table_layouts l on l.id=g.layout_id and l.user_id=o.user_id
 where o.user_id=auth.uid() and o.state=p_state and (p_date is null or l.service_date=p_date) and (p_service is null or l.service=p_service)
 and (coalesce(trim(p_query),'')='' or position(lower(trim(p_query)) in lower('Mesa '||g.table_number::text||' '||o.lines::text))>0)
 order by o.updated_at desc,o.id limit 50 offset greatest(coalesce(p_offset,0),0)
 ) x
$$;
revoke all on function public.qp_order_directory(text,date,text,text,integer) from public,anon,authenticated;
grant execute on function public.qp_order_directory(text,date,text,text,integer) to authenticated;

CREATE OR REPLACE FUNCTION qp_tables_b5_private.widget_release_g2(p_date date, p_service text, p_group uuid, p_expected_revision bigint, p_expected_occupancy uuid, p_device uuid, p_profile text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE u uuid:=public.qp_perf_require_actor(p_device,p_profile); l public.table_layouts%ROWTYPE; a public.table_occupancy%ROWTYPE; t timestamptz;
BEGIN
 IF NOT EXISTS(SELECT 1 FROM public.devices WHERE id=p_device AND user_id=u AND platform<>'system') THEN RAISE EXCEPTION 'QP_DEVICE_NOT_AUTHORIZED' USING ERRCODE='42501'; END IF;
 IF p_date IS NULL OR p_service IS NULL OR p_service NOT IN ('lunch','dinner') OR p_group IS NULL OR p_expected_occupancy IS NULL OR p_expected_revision IS NULL THEN RAISE EXCEPTION 'QP_INVALID_RELEASE' USING ERRCODE='22023'; END IF;
 PERFORM qp_tables_b5_private.lock_owner(u); IF EXISTS(SELECT 1 FROM public.qp_orders WHERE user_id=u AND group_id=p_group AND state='active') OR EXISTS(SELECT 1 FROM qp_orders_private.edit_locks WHERE user_id=u AND group_id=p_group AND expires_at>clock_timestamp()) THEN RAISE EXCEPTION 'QP_ORDER_REVIEW_REQUIRED' USING ERRCODE='23514'; END IF; t:=qp_tables_b5_private.b6_now();
 SELECT * INTO l FROM public.table_layouts WHERE user_id=u AND service_date=p_date AND service=p_service FOR UPDATE;
 IF NOT FOUND OR l.closed_at IS NOT NULL OR l.revision<>p_expected_revision OR NOT qp_tables_b5_private.b6_eligible(p_date,p_service,t) THEN RAISE EXCEPTION 'QP_LAYOUT_CONFLICT' USING ERRCODE='40001'; END IF;
 SELECT o.* INTO a FROM public.table_occupancy o JOIN public.table_groups g ON g.id=o.group_id AND g.user_id=o.user_id WHERE o.user_id=u AND o.group_id=p_group AND g.layout_id=l.id AND o.id=p_expected_occupancy AND o.released_at IS NULL;
 IF NOT FOUND THEN RAISE EXCEPTION 'QP_LAYOUT_CONFLICT' USING ERRCODE='40001'; END IF;
 UPDATE public.table_occupancy SET released_at=greatest(t,occupied_at),release_reason='manual',released_by=p_device WHERE id=a.id AND user_id=u;
 UPDATE public.table_layouts SET revision=revision+1 WHERE id=l.id AND user_id=u;
 INSERT INTO public.table_history(user_id,layout_id,device_id,action,old_data,new_data) VALUES(u,l.id,p_device,'release',jsonb_build_object('occupancy_id',a.id,'event_id',a.event_id),jsonb_build_object('group_id',p_group,'profile',p_profile));
 RETURN public.qp_b6_read(p_date,p_service);
END $function$
;

-- Existing snapshot shape plus TEST order metadata for preserving direct widget release.
create or replace function public.qp_order_widget_read(p_date date,p_service text)
returns jsonb language sql security invoker set search_path='' as $$
 select public.qp_b6_read(p_date,p_service)||jsonb_build_object('active_order_groups',
 coalesce((select jsonb_agg(o.group_id) from public.qp_orders o join public.table_groups g on g.id=o.group_id and g.user_id=o.user_id join public.table_layouts l on l.id=g.layout_id and l.user_id=o.user_id where o.user_id=auth.uid() and o.state='active' and l.service_date=p_date and l.service=p_service),'[]'::jsonb))
$$;
revoke all on function public.qp_order_widget_read(date,text) from public,anon,authenticated;
grant execute on function public.qp_order_widget_read(date,text) to authenticated;
