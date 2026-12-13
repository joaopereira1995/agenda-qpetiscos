-- Rollback-only PED-033 trial on existing closed-service order, no durable changes.
begin;
do $qa$
declare ord public.qp_orders%rowtype;lay public.table_layouts%rowtype; a uuid;d uuid;tok uuid:=gen_random_uuid();v jsonb;items jsonb;rev bigint; u uuid;
begin
 if exists(select 1 from public.qp_orders p where p.state='active' and not exists(select 1 from public.table_occupancy t where t.user_id=p.user_id and t.group_id=p.group_id and t.released_at is null and t.invalidated_at is null)) then raise exception 'QA unreconciled legacy active order';end if;
 select p.* into strict ord from public.qp_orders p join public.table_groups g on g.id=p.group_id and g.user_id=p.user_id join public.table_layouts l on l.id=g.layout_id and l.user_id=g.user_id where p.state='active' and l.closed_at is not null limit 1;
 u:=ord.user_id;
 select l.* into strict lay from public.table_layouts l join public.table_groups g on g.layout_id=l.id and g.user_id=l.user_id where g.id=ord.group_id and g.user_id=u;
 select id into strict a from public.table_occupancy where user_id=u and group_id=ord.group_id and released_at is null and invalidated_at is null;
 select id into strict d from public.devices where user_id=u and platform<>'system' limit 1;
 perform set_config('request.jwt.claim.sub',u::text,true);
 perform set_config('request.jwt.claims',jsonb_build_object('sub',u,'role','authenticated')::text,true);
 select j into strict v from jsonb_array_elements(public.qp_order_directory('active',lay.service_date,lay.service,null,0)) j where j->>'id'=ord.id::text;
 if v->>'service_closed'<>'true' or v->>'can_edit'<>'true' then raise exception 'QA late directory';end if;
 v:=public.qp_order_edit_lock_v3(ord.group_id,d,tok,'joao',false,false);
 if v->>'acquired'<>'true' then raise exception 'QA late lease';end if;
 select jsonb_agg(jsonb_build_object('id',x->>'id','quantity',x->'quantity','notes',x->>'notes')) into items from jsonb_array_elements(ord.lines) x;
 v:=public.qp_order_submit_v2(ord.group_id,d,ord.revision,gen_random_uuid(),items,ord.notes,tok,'joao');
 if (v->>'revision')::bigint<>ord.revision+1 or (v->>'total_cents')::bigint<>ord.total_cents then raise exception 'QA late submit';end if;
 perform public.qp_order_edit_lock_v3(ord.group_id,d,tok,'joao',true,true);
 select revision into rev from public.table_layouts where id=lay.id;
 perform public.qp_order_close(lay.service_date,lay.service,ord.group_id,rev,a,d,ord.revision+1,gen_random_uuid());
 if exists(select 1 from public.qp_orders where id=ord.id and state='active') or exists(select 1 from public.table_occupancy where id=a and released_at is null) or not exists(select 1 from public.table_layouts where id=lay.id and closed_at=lay.closed_at) then raise exception 'QA late manual closure';end if;
end $qa$;
rollback;
