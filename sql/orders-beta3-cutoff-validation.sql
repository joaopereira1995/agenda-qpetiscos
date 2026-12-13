-- Clock substitution is restricted to this rolled-back test transaction.
-- Run after the operations and PED-033 test blocks in the same transaction.
do $cutoff$
declare p record; n int; d uuid; hold uuid; k jsonb; uid uuid; tok uuid:=gen_random_uuid();
begin
 select o.id,o.user_id,o.group_id,o.revision,l.id layout_id,l.service_date,l.service into strict p from public.qp_orders o join public.table_groups g on g.id=o.group_id and g.user_id=o.user_id join public.table_layouts l on l.id=g.layout_id and l.user_id=g.user_id where o.state='active' and exists(select 1 from public.qp_order_revisions r where r.order_id=o.id and r.operation='reopen' and r.created_at=transaction_timestamp()) limit 1;
 uid:=p.user_id;
 select id into strict hold from public.table_occupancy where user_id=uid and group_id=p.group_id and released_at is null;
 select id into strict d from public.devices where user_id=uid and platform<>'system' limit 1;
 perform set_config('request.jwt.claim.sub','',true);perform set_config('request.jwt.claims','{}',true);
 execute format('create or replace function qp_tables_b5_private.b6_now() returns timestamptz language sql set search_path='''' as %L','select '||quote_literal((qp_tables_b5_private.b6_cutoff(p.service_date,p.service)+interval '1 minute')::text)||'::timestamptz');
 n:=qp_tables_b5_private.b6_close_due(uid);
 if n<1 or not exists(select 1 from public.table_layouts where id=p.layout_id and closed_at is not null) or not exists(select 1 from public.table_occupancy where id=hold and released_at is null) or not exists(select 1 from public.qp_orders where id=p.id and state='active') then raise exception 'QA cutoff protection';end if;
 perform set_config('request.jwt.claim.sub',uid::text,true);perform set_config('request.jwt.claims',jsonb_build_object('sub',uid,'role','authenticated')::text,true);
 k:=public.qp_order_edit_lock_v3(p.group_id,d,tok,'joao',false,false);if k->>'acquired'<>'true' then raise exception 'QA after cutoff edit lock';end if;
 perform public.qp_order_edit_lock_v3(p.group_id,d,tok,'joao',true,true);
 perform public.qp_order_close(p.service_date,p.service,p.group_id,(select revision from public.table_layouts where id=p.layout_id),hold,d,p.revision,gen_random_uuid());
 if exists(select 1 from public.qp_orders where id=p.id and state='active') or exists(select 1 from public.table_occupancy where id=hold and released_at is null) then raise exception 'QA cutoff manual closure';end if;
end $cutoff$;
