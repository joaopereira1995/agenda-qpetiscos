-- Run after schema installation, or between migration BEGIN and ROLLBACK.
-- All fixture changes are rolled back. Requires TEST database only.
begin;
do $qa$
declare u uuid; d1 uuid; d2 uuid; g record; a uuid:=gen_random_uuid(); req uuid:=gen_random_uuid(); o uuid; r jsonb; k jsonb; stamp text;
begin
 select user_id into u from public.devices where platform<>'system' group by user_id having count(*)>=2 limit 1;
 select id into d1 from public.devices where user_id=u and platform<>'system' order by id limit 1;
 select id into d2 from public.devices where user_id=u and platform<>'system' and id<>d1 order by id limit 1;
 select x.id,x.table_number,l.service_date,l.service,l.revision into strict g from public.table_groups x join public.table_layouts l on x.layout_id=l.id and x.user_id=l.user_id where x.user_id=u and x.retired_at is null and l.closed_at is null and qp_tables_b5_private.b6_eligible(l.service_date,l.service,qp_tables_b5_private.b6_now()) and not exists(select 1 from public.events e where e.user_id=u and e.type='reserva' and e.event_date=l.service_date and qp_tables_b5_private.service_for(e.event_time)=l.service and not e.completed and e.deleted_at is null and (e.table_group_id=x.id or (e.table_group_id is null and e.table_number=x.table_number))) and not exists(select 1 from public.table_occupancy t where t.user_id=u and t.group_id=x.id and t.released_at is null) and not exists(select 1 from public.qp_orders o where o.user_id=u and o.group_id=x.id and o.state='active') limit 1;
 perform set_config('request.jwt.claim.sub',u::text,true);
 perform set_config('request.jwt.claims',jsonb_build_object('sub',u,'role','authenticated')::text,true);
 perform public.qp_g2_occupy(g.service_date,g.service,g.id,g.table_number,g.revision,d1);
 r:=public.qp_order_edit_lock_v2(g.id,d1,a,'joao',false); if r->>'acquired'<>'true' then raise exception 'lock'; end if;
 r:=public.qp_order_submit_v2(g.id,d1,0,req,'[{"id":"1-1-1","quantity":1,"notes":"SEM ALHO"},{"id":"12-1-1","quantity":2,"notes":""}]'::jsonb,'Observação geral',a,'joao');o:=(r->>'id')::uuid;
 select j into strict k from jsonb_array_elements(public.qp_kitchen_read(d2,'miguel')) j where j->>'id'=o::text;
 if jsonb_array_length(k->'lines')<>2 or k->>'author_profile'<>'joao' or k->>'seen_revision'<>'0' or k->>'notes'<>'Observação geral' or exists(select 1 from jsonb_array_elements(k->'lines') x where x?'cents') then raise exception 'kitchen reception'; end if;
 stamp:=k->>'arrived_at';
 perform public.qp_kitchen_action(d2,'miguel',o,1,'seen');
 select j into strict k from jsonb_array_elements(public.qp_kitchen_read(d1,'joao')) j where j->>'id'=o::text;
 if k->>'seen_revision'<>'1' or jsonb_array_length(k->'previous_lines')<>2 then raise exception 'shared seen'; end if;
 perform public.qp_kitchen_action(d2,'miguel',o,1,'hide');
 select j into strict k from jsonb_array_elements(public.qp_kitchen_read(d1,'joao')) j where j->>'id'=o::text;
 if k->>'hidden_revision'<>'1' then raise exception 'hide'; end if;
 perform public.qp_kitchen_action(d1,'joao',o,1,'recover');
 perform public.qp_kitchen_action(d2,'miguel',o,1,'hide');
 r:=public.qp_order_submit_v2(g.id,d1,1,gen_random_uuid(),'[{"id":"12-1-1","quantity":3,"notes":""}]'::jsonb,'',a,'joao');
 select j into strict k from jsonb_array_elements(public.qp_kitchen_read(d2,'miguel')) j where j->>'id'=o::text;
 if k->>'revision'<>'2' or k->>'hidden_revision'<>'1' or k->>'arrived_at'<>stamp or jsonb_array_length(k->'previous_lines')<>2 then raise exception 'update resurfaces'; end if;
 begin perform public.qp_kitchen_action(d2,'miguel',o,1,'hide');raise exception 'stale hide accepted';exception when serialization_failure then null;end;
 begin perform public.qp_kitchen_read(gen_random_uuid(),'miguel');raise exception 'invalid device accepted';exception when insufficient_privilege then null;end;
 if has_function_privilege('anon','public.qp_kitchen_read(uuid,text)','EXECUTE') or has_function_privilege('anon','public.qp_kitchen_action(uuid,text,uuid,bigint,text)','EXECUTE') then raise exception 'anon';end if;
 perform public.qp_order_edit_lock_v2(g.id,d1,a,'joao',true);
 perform public.qp_order_close(g.service_date,g.service,g.id,(select revision from public.table_layouts where user_id=u and service_date=g.service_date and service=g.service),(select id from public.table_occupancy where user_id=u and group_id=g.id and released_at is null and invalidated_at is null),d1,2,gen_random_uuid());
 if exists(select 1 from jsonb_array_elements(public.qp_kitchen_read(d2,'miguel')) j where j->>'id'=o::text) then raise exception 'closed order still visible';end if;
end $qa$;
rollback;
