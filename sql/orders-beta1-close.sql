alter table public.qp_order_revisions add column operation text not null default 'submit' check(operation in ('submit','close'));
create function qp_orders_private.close_order(p_date date,p_service text,p_group uuid,p_expected_layout bigint,p_occupancy uuid,p_device uuid,p_expected_order bigint,p_request uuid)
returns jsonb language plpgsql security definer set search_path='' as $$
declare u uuid:=auth.uid(); o public.qp_orders%rowtype; prior public.qp_order_revisions%rowtype; response jsonb;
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
 response:=qp_tables_b5_private.b6_release(p_date,p_service,p_group,p_expected_layout,p_occupancy,p_device);
 update public.qp_orders set state='closed',revision=revision+1,updated_at=now() where id=o.id returning * into o;
 insert into public.qp_order_revisions(user_id,order_id,revision,request_id,device_id,lines,total_cents,notes,operation)
 values(u,o.id,o.revision,p_request,p_device,o.lines,o.total_cents,o.notes,'close');
 return response;
end $$;
revoke all on function qp_orders_private.close_order(date,text,uuid,bigint,uuid,uuid,bigint,uuid) from public,anon,authenticated;
grant execute on function qp_orders_private.close_order(date,text,uuid,bigint,uuid,uuid,bigint,uuid) to authenticated;
create function public.qp_order_close(p_date date,p_service text,p_group uuid,p_expected_layout bigint,p_occupancy uuid,p_device uuid,p_expected_order bigint,p_request uuid)
returns jsonb language sql security invoker set search_path='' as $$select qp_orders_private.close_order(p_date,p_service,p_group,p_expected_layout,p_occupancy,p_device,p_expected_order,p_request)$$;
revoke all on function public.qp_order_close(date,text,uuid,bigint,uuid,uuid,bigint,uuid) from public,anon,authenticated;
grant execute on function public.qp_order_close(date,text,uuid,bigint,uuid,uuid,bigint,uuid) to authenticated;
create function qp_orders_private.guard_release(p_date date,p_service text,p_group uuid,p_expected_revision bigint,p_expected_occupancy uuid,p_device uuid)
returns jsonb language plpgsql security definer set search_path='' as $$
declare u uuid:=auth.uid();
begin
 if u is null or not exists(select 1 from public.devices where id=p_device and user_id=u and platform<>'system') then raise exception 'QP_DEVICE_NOT_AUTHORIZED' using errcode='42501'; end if;
 perform qp_tables_b5_private.lock_owner(u);
 if exists(select 1 from public.qp_orders where user_id=u and group_id=p_group and state='active') or exists(select 1 from qp_orders_private.edit_locks where user_id=u and group_id=p_group and expires_at>clock_timestamp()) then raise exception 'QP_ORDER_REVIEW_REQUIRED' using errcode='23514'; end if;
 return qp_tables_b5_private.b6_release(p_date,p_service,p_group,p_expected_revision,p_expected_occupancy,p_device);
end $$;
revoke all on function qp_orders_private.guard_release(date,text,uuid,bigint,uuid,uuid) from public,anon,authenticated;
grant execute on function qp_orders_private.guard_release(date,text,uuid,bigint,uuid,uuid) to authenticated;
create or replace function public.qp_b6_release(p_date date,p_service text,p_group uuid,p_expected_revision bigint,p_expected_occupancy uuid,p_device uuid)
returns jsonb language sql security invoker set search_path='' as $$select qp_orders_private.guard_release(p_date,p_service,p_group,p_expected_revision,p_expected_occupancy,p_device)$$;
