-- AVA-002/012 candidate, not installed. Requires fresh TEST backup and rollback trial.
-- Same open service only; geometry and PED-033 reconciliation are separate gates.
begin;
alter table public.qp_order_revisions drop constraint qp_order_revisions_operation_check;
alter table public.qp_order_revisions add constraint qp_order_revisions_operation_check check(operation in ('submit','close','transfer','reopen'));
alter table public.qp_order_revisions add column operation_data jsonb not null default '{}'::jsonb check(jsonb_typeof(operation_data)='object');

create function qp_orders_private.advanced_move(p_action text,p_order uuid,p_target uuid,p_layout_revision bigint,p_order_revision bigint,p_occupancy uuid,p_device uuid,p_profile text,p_request uuid)
returns jsonb language plpgsql security definer set search_path='' as $$
declare u uuid:=public.qp_perf_require_actor(p_device,p_profile);
 o public.qp_orders%rowtype; src public.table_groups%rowtype; dst public.table_groups%rowtype;
 l public.table_layouts%rowtype; old_occ public.table_occupancy%rowtype; prior public.qp_order_revisions%rowtype;
 t timestamptz; new_occ uuid; associated_events uuid[]; meta jsonb; signature jsonb; result jsonb;
begin
 if p_action is null or p_action not in ('transfer','reopen') or p_order is null or p_target is null or p_layout_revision is null or p_order_revision is null or p_request is null or (p_action='transfer' and p_occupancy is null) or (p_action='reopen' and p_occupancy is not null) then
  raise exception 'QP_ADVANCED_INVALID' using errcode='22023';
 end if;
 signature:=jsonb_build_object('action',p_action,'order',p_order,'target',p_target,'layout_revision',p_layout_revision,'order_revision',p_order_revision,'occupancy',p_occupancy,'device',p_device,'profile',p_profile);
 perform qp_tables_b5_private.lock_owner(u);
 select * into prior from public.qp_order_revisions where user_id=u and request_id=p_request;
 if found then
  if prior.operation<>p_action or prior.operation_data->'signature' is distinct from signature then raise exception 'QP_REQUEST_CONFLICT' using errcode='22023';end if;
  return prior.operation_data->'result';
 end if;
 select * into o from public.qp_orders where id=p_order and user_id=u for update;
 if not found or o.revision<>p_order_revision or o.state<>(case when p_action='transfer' then 'active' else 'closed' end) then raise exception 'QP_ORDER_CONFLICT' using errcode='40001';end if;
 select * into src from public.table_groups where id=o.group_id and user_id=u and retired_at is null;
 if not found then raise exception 'QP_LAYOUT_CONFLICT' using errcode='40001';end if;
 select * into dst from public.table_groups where id=p_target and user_id=u and layout_id=src.layout_id and retired_at is null;
 if not found or (p_action='transfer' and src.id=dst.id) or (p_action='reopen' and src.id<>dst.id) then raise exception 'QP_LAYOUT_CONFLICT' using errcode='40001';end if;
 select * into l from public.table_layouts where id=src.layout_id and user_id=u for update;
 t:=qp_tables_b5_private.b6_now();
 if not found or l.revision<>p_layout_revision or l.closed_at is not null or l.geometry_version<>2 or not qp_tables_b5_private.b6_eligible(l.service_date,l.service,t) then raise exception 'QP_SERVICE_CLOSED_OR_CHANGED' using errcode='40001';end if;
 if exists(select 1 from qp_orders_private.draft_claims where user_id=u and group_id in(src.id,dst.id)) then raise exception 'QP_DRAFT_PROTECTED' using errcode='23514';end if;
 if exists(select 1 from qp_orders_private.edit_locks where user_id=u and group_id in(src.id,dst.id) and expires_at>clock_timestamp()) then raise exception 'QP_ORDER_LOCKED' using errcode='55P03';end if;
 if exists(select 1 from public.qp_orders where user_id=u and group_id=dst.id and state='active') or exists(select 1 from public.table_occupancy where user_id=u and group_id=dst.id and released_at is null) or exists(select 1 from public.events where user_id=u and type='reserva' and event_date=l.service_date and qp_tables_b5_private.service_for(event_time)=l.service and not completed and deleted_at is null and (table_group_id=dst.id or (table_group_id is null and table_number=dst.table_number))) then raise exception 'QP_RESERVED_GROUP_PROTECTED' using errcode='23514';end if;
 if p_action='transfer' then
  select * into old_occ from public.table_occupancy where id=p_occupancy and user_id=u and group_id=src.id and released_at is null and invalidated_at is null for update;
  if not found then raise exception 'QP_LAYOUT_CONFLICT' using errcode='40001';end if;
  -- Preserve the reservation identity. Release first so the existing event triggers can validate the reassignment.
  if old_occ.event_id is not null and not exists(select 1 from public.events where id=old_occ.event_id and user_id=u and table_group_id=src.id and type='reserva' and completed and not auto_completed and deleted_at is null and event_date=l.service_date and qp_tables_b5_private.service_for(event_time)=l.service) then raise exception 'QP_RESERVATION_CHANGED' using errcode='40001';end if;
  update public.table_occupancy set released_at=greatest(t,occupied_at),release_reason='manual',released_by=p_device where id=old_occ.id and user_id=u;
  if old_occ.event_id is not null then
   update public.events set table_group_id=dst.id,table_number=dst.table_number,updated_by=p_device,updated_by_profile=p_profile,profile_action_id=p_request where id=old_occ.event_id and user_id=u;
  end if;
 else
  -- Reopen only an explicitly closed order on its original, still-free table.
  if not exists(select 1 from public.qp_order_revisions where order_id=o.id and user_id=u and revision=o.revision and operation='close') then raise exception 'QP_ORDER_NOT_REOPENABLE' using errcode='23514';end if;
  select t0.* into strict old_occ from public.qp_order_revisions r join public.table_history h on h.user_id=r.user_id and h.layout_id=l.id and h.action='release' and h.created_at=r.created_at and h.device_id=r.device_id and h.new_data->>'group_id'=src.id::text join public.table_occupancy t0 on t0.id=(h.old_data->>'occupancy_id')::uuid and t0.user_id=u and t0.group_id=src.id and t0.release_reason='manual' and t0.released_at is not null and t0.invalidated_at is null where r.user_id=u and r.order_id=o.id and r.revision=o.revision and r.operation='close';
  if old_occ.id is null then raise exception 'QP_OCCUPANCY_HISTORY_REQUIRED' using errcode='23514';end if;
  if old_occ.event_id is not null and (not exists(select 1 from public.events where id=old_occ.event_id and user_id=u and table_group_id=src.id and type='reserva' and completed and not auto_completed and deleted_at is null) or exists(select 1 from public.table_occupancy where user_id=u and event_id=old_occ.event_id and released_at is null)) then raise exception 'QP_RESERVATION_CHANGED' using errcode='40001';end if;
 end if;
 select coalesce(array_agg(distinct event_id),'{}'::uuid[]) into associated_events from (select old_occ.event_id where old_occ.event_id is not null union select r.event_id from qp_orders_private.occupancy_reservations r where r.user_id=u and r.occupancy_id=old_occ.id) q(event_id);
 if exists(select 1 from unnest(associated_events) z(event_id) where not exists(select 1 from public.events e where e.id=z.event_id and e.user_id=u and e.completed and not e.auto_completed and e.deleted_at is null and e.type='reserva' and e.table_group_id in(src.id,dst.id))) then raise exception 'QP_RESERVATION_CHANGED' using errcode='40001';end if;
 if p_action='transfer' then update public.events set table_group_id=dst.id,table_number=dst.table_number,updated_by=p_device,updated_by_profile=p_profile,profile_action_id=p_request where id=any(associated_events) and user_id=u and table_group_id is distinct from dst.id;end if;
 insert into public.table_occupancy(user_id,group_id,event_id,occupied_at,predecessor_id,event_snapshot,group_snapshot,occupied_by)
 values(u,dst.id,old_occ.event_id,case when p_action='transfer' then old_occ.occupied_at else t end,null,old_occ.event_snapshot,
 jsonb_build_object('id',dst.id,'number',dst.table_number,'layout_id',l.id,'members',(select jsonb_agg(jsonb_build_object('unit_id',m.unit_id,'x',m.x,'y',m.y,'rotation',m.rotation) order by m.unit_id) from public.table_group_members m where m.user_id=u and m.group_id=dst.id)),p_device) returning id into new_occ;
 insert into qp_orders_private.occupancy_reservations(user_id,occupancy_id,event_id) select u,new_occ,event_id from unnest(associated_events) z(event_id);
 update public.qp_orders set group_id=dst.id,state='active',revision=revision+1,updated_at=now() where id=o.id and user_id=u returning * into o;
 update public.table_layouts set revision=revision+1 where id=l.id and user_id=u returning * into l;
 result:=jsonb_build_object('id',o.id,'revision',o.revision,'group_id',dst.id,'occupancy_id',new_occ,'layout_revision',l.revision,'total_cents',o.total_cents);
 meta:=jsonb_build_object('signature',signature,'result',result,'from',jsonb_build_object('group_id',src.id,'number',src.table_number,'occupancy_id',old_occ.id),'to',jsonb_build_object('group_id',dst.id,'number',dst.table_number,'occupancy_id',new_occ),'service_date',l.service_date,'service',l.service);
 insert into public.qp_order_revisions(user_id,order_id,revision,request_id,device_id,author_profile,lines,total_cents,notes,operation,operation_data)
 values(u,o.id,o.revision,p_request,p_device,p_profile,o.lines,o.total_cents,o.notes,p_action,meta);
 return result;
end $$;
revoke all on function qp_orders_private.advanced_move(text,uuid,uuid,bigint,bigint,uuid,uuid,text,uuid) from public,anon,authenticated;
grant execute on function qp_orders_private.advanced_move(text,uuid,uuid,bigint,bigint,uuid,uuid,text,uuid) to authenticated;
create function public.qp_order_advanced_move(p_action text,p_order uuid,p_target uuid,p_layout_revision bigint,p_order_revision bigint,p_occupancy uuid,p_device uuid,p_profile text,p_request uuid)
returns jsonb language sql security invoker set search_path='' as $$select qp_orders_private.advanced_move(p_action,p_order,p_target,p_layout_revision,p_order_revision,p_occupancy,p_device,p_profile,p_request)$$;
revoke all on function public.qp_order_advanced_move(text,uuid,uuid,bigint,bigint,uuid,uuid,text,uuid) from public,anon,authenticated;
grant execute on function public.qp_order_advanced_move(text,uuid,uuid,bigint,bigint,uuid,uuid,text,uuid) to authenticated;
commit;
