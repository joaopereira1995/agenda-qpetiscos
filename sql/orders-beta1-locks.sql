create table qp_orders_private.edit_locks(
 user_id uuid not null, group_id uuid not null, device_id uuid not null, token uuid not null, expires_at timestamptz not null,
 primary key(user_id,group_id), foreign key(group_id,user_id) references public.table_groups(id,user_id),
 foreign key(device_id,user_id) references public.devices(id,user_id)
);
alter table qp_orders_private.edit_locks enable row level security;
revoke all on qp_orders_private.edit_locks from public,anon,authenticated;
create function qp_orders_private.edit_lock(p_group uuid,p_device uuid,p_token uuid,p_release boolean)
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
 insert into qp_orders_private.edit_locks(user_id,group_id,device_id,token,expires_at)
 values(u,p_group,p_device,p_token,clock_timestamp()+interval '2 minutes')
 on conflict(user_id,group_id) do update set device_id=excluded.device_id,token=excluded.token,expires_at=excluded.expires_at
 where qp_orders_private.edit_locks.expires_at<=clock_timestamp() or (qp_orders_private.edit_locks.device_id=p_device and qp_orders_private.edit_locks.token=p_token);
 return found;
end $$;
revoke all on function qp_orders_private.edit_lock(uuid,uuid,uuid,boolean) from public,anon,authenticated;
grant execute on function qp_orders_private.edit_lock(uuid,uuid,uuid,boolean) to authenticated;
create function public.qp_order_edit_lock(p_group uuid,p_device uuid,p_token uuid,p_release boolean)
returns boolean language sql security invoker set search_path='' as $$select qp_orders_private.edit_lock(p_group,p_device,p_token,p_release)$$;
revoke all on function public.qp_order_edit_lock(uuid,uuid,uuid,boolean) from public,anon,authenticated;
grant execute on function public.qp_order_edit_lock(uuid,uuid,uuid,boolean) to authenticated;
create function qp_orders_private.submit_locked(p_group uuid,p_device uuid,p_expected bigint,p_request uuid,p_lines jsonb,p_notes text,p_token uuid)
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
 if occ is null then perform public.qp_g2_occupy(l.service_date,l.service,g.id,g.table_number,l.revision,p_device); end if;
 if o.id is null then
  insert into public.qp_orders(user_id,group_id,revision,lines,total_cents,notes) values(u,g.id,1,result_lines,total,coalesce(p_notes,'')) returning * into o;
 else
  update public.qp_orders set revision=revision+1,lines=result_lines,total_cents=total,notes=coalesce(p_notes,''),updated_at=now() where id=o.id returning * into o;
 end if;
 insert into public.qp_order_revisions(user_id,order_id,revision,request_id,device_id,lines,total_cents,notes) values(u,o.id,o.revision,p_request,p_device,o.lines,o.total_cents,o.notes);
 return jsonb_build_object('id',o.id,'revision',o.revision,'lines',o.lines,'total_cents',o.total_cents,'notes',o.notes);
end $$;

revoke all on function qp_orders_private.submit_locked(uuid,uuid,bigint,uuid,jsonb,text,uuid) from public,anon,authenticated;
grant execute on function qp_orders_private.submit_locked(uuid,uuid,bigint,uuid,jsonb,text,uuid) to authenticated;
revoke all on function public.qp_order_submit(uuid,uuid,bigint,uuid,jsonb,text) from public,anon,authenticated;
revoke all on function qp_orders_private.submit(uuid,uuid,bigint,uuid,jsonb,text) from public,anon,authenticated;
create function public.qp_order_submit(p_group uuid,p_device uuid,p_expected bigint,p_request uuid,p_lines jsonb,p_notes text,p_token uuid)
returns jsonb language sql security invoker set search_path='' as $$select qp_orders_private.submit_locked(p_group,p_device,p_expected,p_request,p_lines,p_notes,p_token)$$;
revoke all on function public.qp_order_submit(uuid,uuid,bigint,uuid,jsonb,text,uuid) from public,anon,authenticated;
grant execute on function public.qp_order_submit(uuid,uuid,bigint,uuid,jsonb,text,uuid) to authenticated;
