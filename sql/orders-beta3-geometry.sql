-- AVA-004..009 candidate. Depends on orders-beta3-operations.sql.
-- Reuse the original G2 validator; all changes run under the existing owner lock.
begin;
alter table public.qp_orders drop constraint qp_orders_state_check;
alter table public.qp_orders add constraint qp_orders_state_check check(state in ('active','closed','merged'));
alter table public.qp_order_revisions drop constraint qp_order_revisions_operation_check;
alter table public.qp_order_revisions add constraint qp_order_revisions_operation_check check(operation in ('submit','close','transfer','reopen','join','split','merged','renumber'));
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
 stamp timestamptz; n int; result jsonb; affected_events uuid[]; old_numbers jsonb; kitchen_seen jsonb; kitchen_peaks jsonb; kitchen_notes text; sig jsonb; prior qp_orders_private.geometry_operations%rowtype; new_occ uuid; dest_number int;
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
 -- Preserve every arrived reservation through the active occupancy and its secondary links.
 select coalesce(array_agg(distinct event_id),'{}'::uuid[]) into affected_events from (
 select t.event_id from public.table_occupancy t where t.user_id=u and t.group_id=any(old_groups) and t.released_at is null and t.event_id is not null
 union select r.event_id from qp_orders_private.occupancy_reservations r join public.table_occupancy t on t.id=r.occupancy_id and t.user_id=r.user_id where t.user_id=u and t.group_id=any(old_groups) and t.released_at is null
 )q;
 if exists(select 1 from unnest(affected_events) as z(event_id) where not exists(select 1 from public.events e where e.id=z.event_id and e.user_id=u and e.table_group_id=any(old_groups) and e.completed and not e.auto_completed and e.deleted_at is null and e.type='reserva')) then raise exception 'QP_RESERVATION_CHANGED' using errcode='40001';end if;
 -- Snapshot unrelated table numbers so the kitchen receives renumber notifications.
 select coalesce(jsonb_object_agg(id::text,table_number),'{}') into old_numbers from public.table_groups where user_id=u and layout_id=l.id and retired_at is null;
 if exists(select 1 from public.qp_orders oo join public.table_groups gg on gg.id=oo.group_id and gg.user_id=u where oo.user_id=u and oo.state='active' and gg.layout_id=l.id and not gg.id=any(old_groups) and exists(select 1 from jsonb_to_recordset(p_members) as z(group_id uuid,number int) where z.group_id=gg.id and z.number<>gg.table_number) and (exists(select 1 from qp_orders_private.edit_locks e where e.user_id=u and e.group_id=gg.id and e.expires_at>clock_timestamp()) or exists(select 1 from qp_orders_private.draft_claims dc where dc.user_id=u and dc.group_id=gg.id))) then raise exception 'QP_DRAFT_PROTECTED' using errcode='23514';end if;
 if exists(select 1 from public.qp_orders o where o.user_id=u and o.group_id=any(old_groups) and o.state='active' and not exists(select 1 from public.table_occupancy t where t.user_id=u and t.group_id=o.group_id and t.released_at is null and t.invalidated_at is null)) then raise exception 'QP_ORDER_REQUIRES_OCCUPIED' using errcode='23514';end if;
 select * into strict chosen from public.table_occupancy where user_id=u and group_id=any(old_groups) and released_at is null and invalidated_at is null order by (event_id is not null) desc,occupied_at,id limit 1;
 if chosen.event_id is not null and not exists(select 1 from public.events e where e.id=chosen.event_id and e.user_id=u and e.table_group_id=chosen.group_id and e.completed and not e.auto_completed and e.deleted_at is null) then raise exception 'QP_RESERVATION_CHANGED' using errcode='40001';end if;
 select * into strict keep from public.qp_orders where user_id=u and group_id=any(old_groups) and state='active' order by created_at,id limit 1;
 select coalesce(jsonb_agg(item order by oo.created_at,oo.id,idx),'[]') into combined_lines from public.qp_orders oo cross join lateral jsonb_array_elements(oo.lines) with ordinality as i(item,idx) where oo.user_id=u and oo.group_id=any(old_groups) and oo.state='active';
 select sum(total_cents),coalesce(string_agg(nullif(notes,''),E'\n' order by created_at,id),'') into total,combined_notes from public.qp_orders where user_id=u and group_id=any(old_groups) and state='active';
 if jsonb_array_length(combined_lines)>200 or length(combined_notes)>2000 then raise exception 'QP_ORDER_LIMIT' using errcode='22023';end if;
 -- Preserve the combined kitchen baseline from the last acknowledged revision of each order.
 select coalesce(jsonb_agg(item),'[]') into kitchen_seen from public.qp_orders oo left join qp_orders_private.kitchen_state ks on ks.user_id=u and ks.order_id=oo.id cross join lateral (select r.lines from public.qp_order_revisions r where r.user_id=u and r.order_id=oo.id and r.revision<=coalesce(ks.seen_revision,0) and r.operation<>'close' order by r.revision desc limit 1) r cross join lateral jsonb_array_elements(r.lines) item where oo.user_id=u and oo.group_id=any(old_groups) and oo.state='active';
 select coalesce(string_agg(nullif(r.notes,''),E'\n' order by oo.created_at,oo.id),'') into kitchen_notes from public.qp_orders oo left join qp_orders_private.kitchen_state ks on ks.user_id=u and ks.order_id=oo.id cross join lateral (select rr.notes from public.qp_order_revisions rr where rr.user_id=u and rr.order_id=oo.id and rr.revision<=coalesce(ks.seen_revision,0) and rr.operation<>'close' order by rr.revision desc limit 1) r where oo.user_id=u and oo.group_id=any(old_groups) and oo.state='active';
 -- For each source order retain maximum per-article quantity across its unseen snapshots; combine those peaks across source orders.
 with snapshots as (select r.order_id,r.revision,r.lines from public.qp_order_revisions r join public.qp_orders oo on oo.id=r.order_id and oo.user_id=u left join qp_orders_private.kitchen_state ks on ks.user_id=u and ks.order_id=oo.id where r.user_id=u and oo.state='active' and oo.group_id=any(old_groups) and r.revision>=coalesce(ks.seen_revision,0) and r.operation not in ('close','merged')),
 per_revision as (select order_id,revision,item-'quantity' article,sum((item->>'quantity')::int) quantity from snapshots cross join lateral jsonb_array_elements(lines) item group by order_id,revision,item-'quantity'),
 per_order as (select order_id,article,max(quantity) quantity from per_revision group by order_id,article),
 peaks as (select article,sum(quantity) quantity from per_order group by article)
 select coalesce(jsonb_agg(article||jsonb_build_object('quantity',quantity)),'[]') into kitchen_peaks from peaks;
 stamp:=qp_tables_b5_private.b6_now();
 for a in select * from public.table_occupancy where user_id=u and group_id=any(old_groups) and released_at is null for update loop
  update public.table_occupancy set released_at=greatest(stamp,occupied_at),release_reason='manual',released_by=p_device where id=a.id and user_id=u;
 end loop;
 -- Original validator still protects every other reserved/occupied group and all physical geometry.
 result:=qp_tables_b5_private.save_layout(p_date,p_service,p_device,p_expected,p_members,p_action);
 select table_number into strict dest_number from public.table_groups where id=p_destination and user_id=u and layout_id=l.id and retired_at is null;
 update public.events set table_group_id=p_destination,table_number=dest_number,updated_by=p_device,updated_by_profile=p_profile,profile_action_id=p_request where id=any(affected_events) and user_id=u;
 insert into public.table_occupancy(user_id,group_id,event_id,occupied_at,event_snapshot,group_snapshot,occupied_by)
 values(u,p_destination,chosen.event_id,chosen.occupied_at,chosen.event_snapshot,
 jsonb_build_object('id',p_destination,'number',dest_number,'layout_id',l.id,'members',(select jsonb_agg(jsonb_build_object('unit_id',m.unit_id,'x',m.x,'y',m.y,'rotation',m.rotation) order by m.unit_id) from public.table_group_members m where m.user_id=u and m.group_id=p_destination)),p_device) returning id into new_occ;
 insert into qp_orders_private.occupancy_reservations(user_id,occupancy_id,event_id) select u,new_occ,event_id from unnest(affected_events) z(event_id);
 for ord in select * from public.qp_orders where user_id=u and group_id=any(old_groups) and state='active' and id<>keep.id for update loop
  update public.qp_orders set state='merged',revision=revision+1,updated_at=now() where id=ord.id and user_id=u returning * into ord;
  insert into public.qp_order_revisions(user_id,order_id,revision,request_id,device_id,author_profile,lines,total_cents,notes,operation,operation_data)
  values(u,ord.id,ord.revision,gen_random_uuid(),p_device,p_profile,ord.lines,ord.total_cents,ord.notes,'merged',jsonb_build_object('destination_order',keep.id,'operation_request',p_request,'source_group',ord.group_id,'from',jsonb_build_object('group_id',ord.group_id,'number',old_numbers->ord.group_id::text),'to',jsonb_build_object('group_id',p_destination,'number',dest_number)));
 end loop;
 update public.qp_orders set group_id=p_destination,revision=revision+1,lines=combined_lines,total_cents=total,notes=combined_notes,updated_at=now() where id=keep.id and user_id=u returning * into keep;
 insert into public.qp_order_revisions(user_id,order_id,revision,request_id,device_id,author_profile,lines,total_cents,notes,operation,operation_data)
 values(u,keep.id,keep.revision,p_request,p_device,p_profile,keep.lines,keep.total_cents,keep.notes,p_action,jsonb_build_object('source_orders',old_orders,'source_groups',old_groups,'from_numbers',old_numbers,'from',jsonb_build_object('group_id',keep.group_id,'number',old_numbers->p_sources[1]::text),'reservation_ids',affected_events,'kitchen_seen',kitchen_seen,'kitchen_peaks',kitchen_peaks,'kitchen_notes',kitchen_notes,'to',jsonb_build_object('group_id',p_destination,'number',dest_number),'occupancy_id',new_occ));
 for x in select oo.id,oo.group_id,gg.table_number from public.qp_orders oo join public.table_groups gg on gg.id=oo.group_id and gg.user_id=u where oo.user_id=u and oo.state='active' and oo.id<>keep.id and gg.layout_id=l.id and old_numbers?gg.id::text and (old_numbers->>gg.id::text)::int<>gg.table_number loop
 update public.qp_orders set revision=revision+1,updated_at=now() where id=x.id and user_id=u returning * into ord;
 insert into public.qp_order_revisions(user_id,order_id,revision,request_id,device_id,author_profile,lines,total_cents,notes,operation,operation_data) values(u,ord.id,ord.revision,gen_random_uuid(),p_device,p_profile,ord.lines,ord.total_cents,ord.notes,'renumber',jsonb_build_object('operation_request',p_request,'from',jsonb_build_object('group_id',x.group_id,'number',old_numbers->x.group_id::text),'to',jsonb_build_object('group_id',x.group_id,'number',x.table_number)));
 end loop;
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
