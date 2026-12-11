-- Build 970 candidate; apply only after fresh TEST safeguard. No historical attribution fabricated.
begin;
alter table qp_orders_private.edit_locks add column profile text check(profile in ('pc','joao','miguel','dores','carlos'));
alter table public.qp_order_revisions add column author_profile text check(author_profile in ('pc','joao','miguel','dores','carlos'));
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
 insert into qp_orders_private.edit_locks(user_id,group_id,device_id,token,expires_at)
 values(u,p_group,p_device,p_token,clock_timestamp()+interval '2 minutes')
 on conflict(user_id,group_id) do update set device_id=excluded.device_id,token=excluded.token,expires_at=excluded.expires_at,profile=case when qp_orders_private.edit_locks.device_id=p_device and qp_orders_private.edit_locks.token=p_token then qp_orders_private.edit_locks.profile else null end
 where qp_orders_private.edit_locks.expires_at<=clock_timestamp() or (qp_orders_private.edit_locks.device_id=p_device and qp_orders_private.edit_locks.token=p_token);
 return found;
end $$;

create function qp_orders_private.edit_lock_v2(p_group uuid,p_device uuid,p_token uuid,p_profile text,p_release boolean)
returns jsonb language plpgsql security definer set search_path='' as $$
declare u uuid:=public.qp_perf_require_actor(p_device,p_profile); ok boolean; holder text;
begin
 perform qp_tables_b5_private.lock_owner(u);
 if not p_release and not exists(select 1 from public.table_groups g join public.table_layouts l on l.id=g.layout_id and l.user_id=g.user_id join public.table_occupancy t on t.group_id=g.id and t.user_id=g.user_id where g.user_id=u and g.id=p_group and g.retired_at is null and l.closed_at is null and t.released_at is null and t.invalidated_at is null) then raise exception 'QP_ORDER_REQUIRES_OCCUPIED' using errcode='23514'; end if;
 ok:=qp_orders_private.edit_lock(p_group,p_device,p_token,p_release);
 if ok and not p_release then update qp_orders_private.edit_locks set profile=p_profile where user_id=u and group_id=p_group and device_id=p_device and token=p_token;
 elsif not ok then select profile into holder from qp_orders_private.edit_locks where user_id=u and group_id=p_group and expires_at>clock_timestamp(); end if;
 return jsonb_build_object('acquired',ok,'profile',holder);
end $$;
revoke all on function qp_orders_private.edit_lock_v2(uuid,uuid,uuid,text,boolean) from public,anon,authenticated;
grant execute on function qp_orders_private.edit_lock_v2(uuid,uuid,uuid,text,boolean) to authenticated;
create function public.qp_order_edit_lock_v2(p_group uuid,p_device uuid,p_token uuid,p_profile text,p_release boolean)
returns jsonb language sql security invoker set search_path='' as $$select qp_orders_private.edit_lock_v2(p_group,p_device,p_token,p_profile,p_release)$$;
revoke all on function public.qp_order_edit_lock_v2(uuid,uuid,uuid,text,boolean) from public,anon,authenticated;
grant execute on function public.qp_order_edit_lock_v2(uuid,uuid,uuid,text,boolean) to authenticated;
create function qp_orders_private.submit_profile(p_group uuid,p_device uuid,p_expected bigint,p_request uuid,p_lines jsonb,p_notes text,p_token uuid,p_profile text)
returns jsonb language plpgsql security definer set search_path='' as $$
declare u uuid:=public.qp_perf_require_actor(p_device,p_profile); v jsonb; prior boolean;
begin
 perform qp_tables_b5_private.lock_owner(u);
 if not exists(select 1 from qp_orders_private.edit_locks where user_id=u and group_id=p_group and device_id=p_device and token=p_token and profile=p_profile and expires_at>clock_timestamp()) then raise exception 'QP_ORDER_LOCKED' using errcode='55P03'; end if;
 select exists(select 1 from public.qp_order_revisions where user_id=u and request_id=p_request) into prior;
 v:=qp_orders_private.submit_locked(p_group,p_device,p_expected,p_request,p_lines,p_notes,p_token);
 if not prior then update public.qp_order_revisions set author_profile=p_profile where user_id=u and request_id=p_request and device_id=p_device and operation='submit'; end if;
 return v;
end $$;
revoke all on function qp_orders_private.submit_profile(uuid,uuid,bigint,uuid,jsonb,text,uuid,text) from public,anon,authenticated;
grant execute on function qp_orders_private.submit_profile(uuid,uuid,bigint,uuid,jsonb,text,uuid,text) to authenticated;
create function public.qp_order_submit_v2(p_group uuid,p_device uuid,p_expected bigint,p_request uuid,p_lines jsonb,p_notes text,p_token uuid,p_profile text)
returns jsonb language sql security invoker set search_path='' as $$select qp_orders_private.submit_profile(p_group,p_device,p_expected,p_request,p_lines,p_notes,p_token,p_profile)$$;
revoke all on function public.qp_order_submit_v2(uuid,uuid,bigint,uuid,jsonb,text,uuid,text) from public,anon,authenticated;
grant execute on function public.qp_order_submit_v2(uuid,uuid,bigint,uuid,jsonb,text,uuid,text) to authenticated;
create or replace function public.qp_order_directory(p_state text,p_date date,p_service text,p_query text,p_offset integer)
returns jsonb language sql stable security invoker set search_path='' as $$
 select coalesce(jsonb_agg(to_jsonb(x) order by x.updated_at desc,x.id),'[]'::jsonb) from (
 select o.id,o.group_id,o.state,o.lines,o.notes,o.total_cents,o.updated_at,(select r.author_profile from public.qp_order_revisions r where r.user_id=o.user_id and r.order_id=o.id and r.operation='submit' order by r.revision desc limit 1) author_profile,g.table_number,l.service_date,l.service,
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


commit;
