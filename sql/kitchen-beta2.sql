-- Build 971, additive shared kitchen state, TEST first. No physical printing.
begin;
create table qp_orders_private.kitchen_state(
 user_id uuid not null,order_id uuid not null,seen_revision bigint not null default 0 check(seen_revision>=0),hidden_revision bigint not null default 0 check(hidden_revision>=0),
 updated_at timestamptz not null default clock_timestamp(), primary key(user_id,order_id),
 foreign key(order_id,user_id) references public.qp_orders(id,user_id)
);
alter table qp_orders_private.kitchen_state enable row level security;
revoke all on qp_orders_private.kitchen_state from public,anon,authenticated;
create function qp_orders_private.kitchen_read(p_device uuid,p_profile text)
returns jsonb language plpgsql stable security definer set search_path='' as $$
declare u uuid:=public.qp_perf_require_actor(p_device,p_profile);
begin
 return coalesce((select jsonb_agg(to_jsonb(x) order by x.arrived_at,x.id) from (
 select o.id,o.revision,o.created_at arrived_at,o.updated_at,g.table_number,l.service_date,l.service,o.notes,
 coalesce(k.seen_revision,0) seen_revision,coalesce(k.hidden_revision,0) hidden_revision,
 coalesce((select jsonb_agg(jsonb_build_object('id',a->>'id','name',a->>'name','variant',a->>'variant','quantity',a->'quantity','notes',a->>'notes') order by ord) from jsonb_array_elements(o.lines) with ordinality as i(a,ord)),'[]'::jsonb) lines,
 coalesce((select (select coalesce(jsonb_agg(jsonb_build_object('id',a->>'id','name',a->>'name','variant',a->>'variant','quantity',a->'quantity','notes',a->>'notes') order by ord),'[]'::jsonb) from jsonb_array_elements(r.lines) with ordinality as i(a,ord)) from public.qp_order_revisions r where r.user_id=u and r.order_id=o.id and r.operation='submit' and r.revision<=coalesce(k.seen_revision,0) order by r.revision desc limit 1),'[]'::jsonb) previous_lines,
 coalesce((select jsonb_agg((select coalesce(jsonb_agg(jsonb_build_object('id',a->>'id','name',a->>'name','variant',a->>'variant','quantity',a->'quantity','notes',a->>'notes') order by ord),'[]'::jsonb) from jsonb_array_elements(r.lines) with ordinality as i(a,ord)) order by r.revision) from public.qp_order_revisions r where r.user_id=u and r.order_id=o.id and r.operation='submit' and r.revision>coalesce(k.seen_revision,0) and r.revision<o.revision),'[]'::jsonb) unseen_snapshots,
 coalesce((select r.notes from public.qp_order_revisions r where r.user_id=u and r.order_id=o.id and r.operation='submit' and r.revision<=coalesce(k.seen_revision,0) order by r.revision desc limit 1),'') previous_notes,
 (select r.author_profile from public.qp_order_revisions r where r.user_id=u and r.order_id=o.id and r.operation='submit' order by r.revision desc limit 1) author_profile
 from public.qp_orders o join public.table_groups g on g.id=o.group_id and g.user_id=o.user_id join public.table_layouts l on l.id=g.layout_id and l.user_id=o.user_id
 left join qp_orders_private.kitchen_state k on k.user_id=o.user_id and k.order_id=o.id
 where o.user_id=u and o.state='active'
 )x),'[]'::jsonb);
end $$;
revoke all on function qp_orders_private.kitchen_read(uuid,text) from public,anon,authenticated;
grant execute on function qp_orders_private.kitchen_read(uuid,text) to authenticated;
create function public.qp_kitchen_read(p_device uuid,p_profile text) returns jsonb language sql stable security invoker set search_path='' as $$select qp_orders_private.kitchen_read(p_device,p_profile)$$;
revoke all on function public.qp_kitchen_read(uuid,text) from public,anon,authenticated;
grant execute on function public.qp_kitchen_read(uuid,text) to authenticated;
create function qp_orders_private.kitchen_action(p_device uuid,p_profile text,p_order uuid,p_revision bigint,p_action text)
returns boolean language plpgsql security definer set search_path='' as $$
declare u uuid:=public.qp_perf_require_actor(p_device,p_profile); actual bigint;
begin
 if p_action is null or p_action not in ('seen','hide','recover') or p_revision is null then raise exception 'QP_KITCHEN_INVALID' using errcode='22023';end if;
 perform qp_tables_b5_private.lock_owner(u);
 select revision into actual from public.qp_orders where id=p_order and user_id=u and state='active' for update;
 if actual is null or actual<>p_revision then raise exception 'QP_ORDER_CONFLICT' using errcode='40001';end if;
 insert into qp_orders_private.kitchen_state(user_id,order_id,seen_revision,hidden_revision)
 values(u,p_order,case when p_action='seen' then actual else 0 end,case when p_action='hide' then actual else 0 end)
 on conflict(user_id,order_id) do update set
 seen_revision=case when p_action='seen' then actual else qp_orders_private.kitchen_state.seen_revision end,
 hidden_revision=case when p_action='hide' then actual when p_action='recover' then 0 else qp_orders_private.kitchen_state.hidden_revision end,updated_at=clock_timestamp();
 return true;
end $$;
revoke all on function qp_orders_private.kitchen_action(uuid,text,uuid,bigint,text) from public,anon,authenticated;
grant execute on function qp_orders_private.kitchen_action(uuid,text,uuid,bigint,text) to authenticated;
create function public.qp_kitchen_action(p_device uuid,p_profile text,p_order uuid,p_revision bigint,p_action text) returns boolean language sql security invoker set search_path='' as $$select qp_orders_private.kitchen_action(p_device,p_profile,p_order,p_revision,p_action)$$;
revoke all on function public.qp_kitchen_action(uuid,text,uuid,bigint,text) from public,anon,authenticated;
grant execute on function public.qp_kitchen_action(uuid,text,uuid,bigint,text) to authenticated;
commit;
