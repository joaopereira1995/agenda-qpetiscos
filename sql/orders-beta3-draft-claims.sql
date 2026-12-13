-- Candidate: server-side edit claims persist until the originating device confirms a clean local draft.
begin;
create table qp_orders_private.draft_claims(
 user_id uuid not null,group_id uuid not null,device_id uuid not null,token uuid not null,updated_at timestamptz not null default clock_timestamp(),primary key(user_id,group_id,device_id)
);
alter table qp_orders_private.draft_claims enable row level security;
revoke all on qp_orders_private.draft_claims from public,anon,authenticated;
create function qp_orders_private.edit_lock_v3(p_group uuid,p_device uuid,p_token uuid,p_profile text,p_release boolean,p_clean boolean)
returns jsonb language plpgsql security definer set search_path='' as $$
declare u uuid:=public.qp_perf_require_actor(p_device,p_profile); r jsonb; cleared integer; l public.table_layouts%rowtype; a public.table_occupancy%rowtype; t timestamptz;
begin
 perform qp_tables_b5_private.lock_owner(u);
 r:=qp_orders_private.edit_lock_v2(p_group,p_device,p_token,p_profile,p_release);
 if not p_release and r->>'acquired'='true' then
 insert into qp_orders_private.draft_claims(user_id,group_id,device_id,token) values(u,p_group,p_device,p_token)
 on conflict(user_id,group_id,device_id) do update set token=excluded.token,updated_at=clock_timestamp();
 elsif p_release and p_clean is true then
 delete from qp_orders_private.draft_claims where user_id=u and group_id=p_group and device_id=p_device and token=p_token;
 get diagnostics cleared=row_count;
 if cleared=1 and not exists(select 1 from qp_orders_private.draft_claims where user_id=u and group_id=p_group) and not exists(select 1 from public.qp_orders where user_id=u and group_id=p_group and state='active') then
  select lay.* into l from public.table_layouts lay join public.table_groups g on g.layout_id=lay.id and g.user_id=lay.user_id where lay.user_id=u and g.id=p_group and g.retired_at is null for update of lay;
  t:=qp_tables_b5_private.b6_now();
  if found and (l.closed_at is not null or t>=qp_tables_b5_private.b6_cutoff(l.service_date,l.service)) then
   select * into a from public.table_occupancy where user_id=u and group_id=p_group and released_at is null and invalidated_at is null for update;
   if found then
    update public.table_occupancy set released_at=greatest(t,occupied_at),release_reason='closed',released_by=p_device where id=a.id and user_id=u;
    update public.table_layouts set revision=revision+1 where id=l.id and user_id=u;
    insert into public.table_history(user_id,layout_id,device_id,action,old_data,new_data) values(u,l.id,p_device,'release',jsonb_build_object('occupancy_id',a.id,'event_id',a.event_id),jsonb_build_object('group_id',p_group,'after_cutoff',true,'draft_resolved',true));
   end if;
  end if;
 end if;
 end if;
 return r;
end $$;
revoke all on function qp_orders_private.edit_lock_v3(uuid,uuid,uuid,text,boolean,boolean) from public,anon,authenticated;
grant execute on function qp_orders_private.edit_lock_v3(uuid,uuid,uuid,text,boolean,boolean) to authenticated;
create function public.qp_order_edit_lock_v3(p_group uuid,p_device uuid,p_token uuid,p_profile text,p_release boolean,p_clean boolean)
returns jsonb language sql security invoker set search_path='' as $$select qp_orders_private.edit_lock_v3(p_group,p_device,p_token,p_profile,p_release,p_clean)$$;
revoke all on function public.qp_order_edit_lock_v3(uuid,uuid,uuid,text,boolean,boolean) from public,anon,authenticated;
grant execute on function public.qp_order_edit_lock_v3(uuid,uuid,uuid,text,boolean,boolean) to authenticated;
-- Legacy TEST clients also register a claim; only v3 can confirm that the local draft is clean.
create or replace function public.qp_order_edit_lock_v2(p_group uuid,p_device uuid,p_token uuid,p_profile text,p_release boolean) returns jsonb language sql security invoker set search_path='' as $$select qp_orders_private.edit_lock_v3(p_group,p_device,p_token,p_profile,p_release,false)$$;
commit;
