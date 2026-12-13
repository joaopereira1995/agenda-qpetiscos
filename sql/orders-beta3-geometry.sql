-- AVA-004..009 candidate. Depends on orders-beta3-operations.sql.
-- Reuse the original G2 validator; all changes run under the existing owner lock.
begin;
alter table public.qp_orders drop constraint qp_orders_state_check;
alter table public.qp_orders add constraint qp_orders_state_check check(state in ('active','closed','merged'));
alter table public.qp_order_revisions drop constraint qp_order_revisions_operation_check;
alter table public.qp_order_revisions add constraint qp_order_revisions_operation_check check(operation in ('submit','close','transfer','reopen','join','split','merged'));
create table qp_orders_private.geometry_operations(
 user_id uuid not null,request_id uuid not null,signature jsonb not null,result jsonb not null,created_at timestamptz not null default now(),primary key(user_id,request_id)
);
alter table qp_orders_private.geometry_operations enable row level security;
revoke all on qp_orders_private.geometry_operations from public,anon,authenticated;
create function qp_orders_private.advanced_geometry(p_date date,p_service text,p_device uuid,p_profile text,p_expected bigint,p_members jsonb,p_action text,p_sources uuid[],p_destination uuid,p_orders jsonb,p_request uuid)
returns jsonb language plpgsql security definer set search_path='' as $$
declare u uuid:=public.qp_perf_require_actor(p_device,p_profile); l public.table_layouts%rowtype;
 old_groups uuid[]; units text[]; dests uuid[]; changed uuid[]; x record; a public.table_occupancy%rowtype; chosen public.table_occupancy%rowtype;
 keep public.qp_orders%rowtype; ord public.qp_orders%rowtype; old_orders jsonb; combined_lines jsonb; combined_notes text; total bigint;
 stamp timestamptz; n int; result jsonb; sig jsonb; prior qp_orders_private.geometry_operations%rowtype; new_occ uuid; dest_number int;
begin
 if p_action is null or p_action not in ('join','split') or p_expected is null or p_request is null or p_destination is null or jsonb_typeof(p_members) is distinct from 'array' or jsonb_array_length(p_members)<>9 or octet_length(p_members::text)>16384 or jsonb_typeof(p_orders) is distinct from 'object' or p_sources is null or cardinality(p_sources)<>(case when p_action='join' then 2 else 1 end) or array_position(p_sources,null::uuid) is not null then raise exception 'QP_ADVANCED_INVALID' using errcode='22023';end if;
 sig:=jsonb_build_object('date',p_date,'service',p_service,'device',p_device,'profile',p_profile,'expected',p_expected,'members',p_members,'action',p_action,'sources',p_sources,'destination',p_destination,'orders',p_orders);
 perform qp_tables_b5_private.lock_owner(u);
 select * into prior from qp_orders_private.geometry_operations where user_id=u and request_id=p_request;
 if found then if prior.signature is distinct from sig then raise exception 'QP_REQUEST_CONFLICT' using errcode='22023';end if;return prior.result;end if;
 select * into l from public.table_layouts where user_id=u and service_date=p_date and service=p_service for update;
 if not found or l.revision<>p_expected or l.closed_at is not null or l.geometry_version<>2 or not qp_tables_b5_private.b6_eligible(p_date,p_service,qp_tables_b5_private.b6_now()) then raise exception 'QP_LAYOUT_CONFLICT' using errcode='40001';end if;
 select array_agg(id order by id) into old_groups from public.table_groups where user_id=u and layout_id=l.id and retired_at is null and id=any(p_sources);
 if coalesce(cardinality(old_groups),0)<>cardinality(p_sources) then raise exception 'QP_LAYOUT_CONFLICT' using errcode='40001';end if;
 select array_agg(unit_id order by unit_id) into units from public.table_group_members where user_id=u and layout_id=l.id and group_id=any(old_groups);
 select array_agg(distinct z.group_id) into dests from jsonb_to_recordset(p_members) as z(group_id uuid,number int,unit_id text,x int,y int,rotation int) where z.unit_id=any(units);
 if not p_destination=any(dests) or (p_action='join' and cardinality(dests)<>1) or (p_action='split' and cardinality(dests)<2) then raise exception 'QP_INVALID_GEOMETRY' using errcode='23514';end if;
 -- Affected components may not absorb unrelated groups, and unrelated components must stay exactly as they were (number may change).
 if exists(select 1 from jsonb_to_recordset(p_members) as z(group_id uuid,number int,unit_id text,x int,y int,rotation int) where z.group_id=any(dests) and not z.unit_id=any(units)) or exists(select 1 from public.table_group_members m where m.user_id=u and m.layout_id=l.id and not m.group_id=any(old_groups) and not exists(select 1 from jsonb_to_recordset(p_members) as z(group_id uuid,number int,unit_id text,x int,y int,rotation int) where z.unit_id=m.unit_id and z.group_id=m.group_id and z.x=m.x and z.y=m.y and z.rotation=m.rotation)) then raise exception 'QP_INVALID_GEOMETRY' using errcode='23514';end if;
 if exists(select 1 from public.events e where e.user_id=u and e.type='reserva' and e.event_date=p_date and qp_tables_b5_private.service_for(e.event_time)=p_service and not e.completed and e.deleted_at is null and (e.table_group_id=any(old_groups) or (e.table_group_id is null and exists(select 1 from public.table_groups g where g.id=any(old_groups) and g.table_number=e.table_number)))) then raise exception 'QP_RESERVED_GROUP_PROTECTED' using errcode='23514';end if;
 if exists(select 1 from qp_orders_private.draft_claims where user_id=u and group_id=any(old_groups)) then raise exception 'QP_DRAFT_PROTECTED' using errcode='23514';end if;
 if exists(select 1 from qp_orders_private.edit_locks where user_id=u and group_id=any(old_groups) and expires_at>clock_timestamp()) then raise exception 'QP_ORDER_LOCKED' using errcode='55P03';end if;
 select coalesce(jsonb_object_agg(o.id::text,o.revision),'{}') into old_orders from public.qp_orders o where o.user_id=u and o.group_id=any(old_groups) and o.state='active';
 if old_orders='{}' or old_orders is distinct from p_orders then raise exception 'QP_ORDER_CONFLICT' using errcode='40001';end if;
 -- A single live reservation can follow the combined order. Multiple reservation occupancies need a separate explicit reconciliation.
 select count(*) into n from public.table_occupancy t where t.user_id=u and t.group_id=any(old_groups) and t.released_at is null and t.event_id is not null;
 if n>1 then raise exception 'QP_MULTIPLE_RESERVATIONS_PROTECTED' using errcode='23514';end if;
 if exists(select 1 from public.qp_orders o where o.user_id=u and o.group_id=any(old_groups) and o.state='active' and not exists(select 1 from public.table_occupancy t where t.user_id=u and t.group_id=o.group_id and t.released_at is null and t.invalidated_at is null)) then raise exception 'QP_ORDER_REQUIRES_OCCUPIED' using errcode='23514';end if;
 select * into strict chosen from public.table_occupancy where user_id=u and group_id=any(old_groups) and released_at is null and invalidated_at is null order by (event_id is not null) desc,occupied_at,id limit 1;
 if chosen.event_id is not null and not exists(select 1 from public.events e where e.id=chosen.event_id and e.user_id=u and e.table_group_id=chosen.group_id and e.completed and not e.auto_completed and e.deleted_at is null) then raise exception 'QP_RESERVATION_CHANGED' using errcode='40001';end if;
 select * into strict keep from public.qp_orders where user_id=u and group_id=any(old_groups) and state='active' order by created_at,id limit 1;
 select coalesce(jsonb_agg(item order by oo.created_at,oo.id,idx),'[]') into combined_lines from public.qp_orders oo cross join lateral jsonb_array_elements(oo.lines) with ordinality as i(item,idx) where oo.user_id=u and oo.group_id=any(old_groups) and oo.state='active';
 select sum(total_cents),coalesce(string_agg(nullif(notes,''),E'\n' order by created_at,id),'') into total,combined_notes from public.qp_orders where user_id=u and group_id=any(old_groups) and state='active';
 stamp:=qp_tables_b5_private.b6_now();
 for a in select * from public.table_occupancy where user_id=u and group_id=any(old_groups) and released_at is null for update loop
  update public.table_occupancy set released_at=greatest(stamp,occupied_at),release_reason='manual',released_by=p_device where id=a.id and user_id=u;
 end loop;
 -- Original validator still protects every other reserved/occupied group and all physical geometry.
 result:=qp_tables_b5_private.save_layout(p_date,p_service,p_device,p_expected,p_members,p_action);
 select table_number into strict dest_number from public.table_groups where id=p_destination and user_id=u and layout_id=l.id and retired_at is null;
 if chosen.event_id is not null then update public.events set table_group_id=p_destination,table_number=dest_number,updated_by=p_device,updated_by_profile=p_profile,profile_action_id=p_request where id=chosen.event_id and user_id=u;end if;
 insert into public.table_occupancy(user_id,group_id,event_id,occupied_at,event_snapshot,group_snapshot,occupied_by)
 values(u,p_destination,chosen.event_id,chosen.occupied_at,chosen.event_snapshot,
 jsonb_build_object('id',p_destination,'number',dest_number,'layout_id',l.id,'members',(select jsonb_agg(jsonb_build_object('unit_id',m.unit_id,'x',m.x,'y',m.y,'rotation',m.rotation) order by m.unit_id) from public.table_group_members m where m.user_id=u and m.group_id=p_destination)),p_device) returning id into new_occ;
 for ord in select * from public.qp_orders where user_id=u and group_id=any(old_groups) and state='active' and id<>keep.id for update loop
  update public.qp_orders set state='merged',revision=revision+1,updated_at=now() where id=ord.id and user_id=u returning * into ord;
  insert into public.qp_order_revisions(user_id,order_id,revision,request_id,device_id,author_profile,lines,total_cents,notes,operation,operation_data)
  values(u,ord.id,ord.revision,gen_random_uuid(),p_device,p_profile,ord.lines,ord.total_cents,ord.notes,'merged',jsonb_build_object('destination_order',keep.id,'operation_request',p_request,'source_group',ord.group_id));
 end loop;
 update public.qp_orders set group_id=p_destination,revision=revision+1,lines=combined_lines,total_cents=total,notes=combined_notes,updated_at=now() where id=keep.id and user_id=u returning * into keep;
 insert into public.qp_order_revisions(user_id,order_id,revision,request_id,device_id,author_profile,lines,total_cents,notes,operation,operation_data)
 values(u,keep.id,keep.revision,p_request,p_device,p_profile,keep.lines,keep.total_cents,keep.notes,p_action,jsonb_build_object('source_orders',old_orders,'source_groups',old_groups,'to',jsonb_build_object('group_id',p_destination,'number',dest_number),'occupancy_id',new_occ));
 result:=jsonb_build_object('id',keep.id,'revision',keep.revision,'group_id',p_destination,'occupancy_id',new_occ,'layout_revision',p_expected+1,'total_cents',keep.total_cents);
 insert into qp_orders_private.geometry_operations(user_id,request_id,signature,result) values(u,p_request,sig,result);
 return result;
end $$;
revoke all on function qp_orders_private.advanced_geometry(date,text,uuid,text,bigint,jsonb,text,uuid[],uuid,jsonb,uuid) from public,anon,authenticated;
grant execute on function qp_orders_private.advanced_geometry(date,text,uuid,text,bigint,jsonb,text,uuid[],uuid,jsonb,uuid) to authenticated;
create function public.qp_order_advanced_geometry(p_date date,p_service text,p_device uuid,p_profile text,p_expected bigint,p_members jsonb,p_action text,p_sources uuid[],p_destination uuid,p_orders jsonb,p_request uuid)
returns jsonb language sql security invoker set search_path='' as $$select qp_orders_private.advanced_geometry(p_date,p_service,p_device,p_profile,p_expected,p_members,p_action,p_sources,p_destination,p_orders,p_request)$$;
revoke all on function public.qp_order_advanced_geometry(date,text,uuid,text,bigint,jsonb,text,uuid[],uuid,jsonb,uuid) from public,anon,authenticated;
grant execute on function public.qp_order_advanced_geometry(date,text,uuid,text,bigint,jsonb,text,uuid[],uuid,jsonb,uuid) to authenticated;
commit;
