-- Candidate: server-side edit claims persist until the originating device confirms a clean local draft.
begin;
create table qp_orders_private.draft_claims(
 user_id uuid not null,group_id uuid not null,device_id uuid not null,token uuid not null,updated_at timestamptz not null default clock_timestamp(),primary key(user_id,group_id,device_id)
);
alter table qp_orders_private.draft_claims enable row level security;
revoke all on qp_orders_private.draft_claims from public,anon,authenticated;
create function qp_orders_private.edit_lock_v3(p_group uuid,p_device uuid,p_token uuid,p_profile text,p_release boolean,p_clean boolean)
returns jsonb language plpgsql security definer set search_path='' as $$
declare u uuid:=public.qp_perf_require_actor(p_device,p_profile); r jsonb;
begin
 perform qp_tables_b5_private.lock_owner(u);
 r:=qp_orders_private.edit_lock_v2(p_group,p_device,p_token,p_profile,p_release);
 if not p_release and r->>'acquired'='true' then
 insert into qp_orders_private.draft_claims(user_id,group_id,device_id,token) values(u,p_group,p_device,p_token)
 on conflict(user_id,group_id,device_id) do update set token=excluded.token,updated_at=clock_timestamp();
 elsif p_release and p_clean is true then
 delete from qp_orders_private.draft_claims where user_id=u and group_id=p_group and device_id=p_device and token=p_token;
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
